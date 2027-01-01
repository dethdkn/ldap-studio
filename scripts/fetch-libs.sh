#!/usr/bin/env bash
set -euo pipefail

# Downloads the C core's libraries into core/vendor, using Homebrew's
# builds for the oldest macOS the app supports. The ones `brew install`
# puts in /opt/homebrew are built for the macOS of this Mac, so an app that
# ships them isn't safe to run on anything older.

cd "$(dirname "$0")/.."

# Keep in step with MACOSX_DEPLOYMENT_TARGET in the Xcode project.
BOTTLE="arm64_sequoia"

FORMULAE=(openldap openssl@4 libxcrypt libssh2 ca-certificates)
DYLIBS=(libldap.2 liblber.2 libssl.4 libcrypto.4 libcrypt.2 libssh2.1)

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/kegs" "$TMP/vendor/lib" "$TMP/vendor/include"

for formula in "${FORMULAE[@]}"; do
    curl -fsSL "https://formulae.brew.sh/api/formula/$formula.json" -o "$TMP/formula.json"
    # ca-certificates has a single bottle for every system, under "all".
    read -r version url sha256 < <(jq -r --arg tag "$BOTTLE" \
        '.versions.stable as $v | .bottle.stable.files | (.[$tag] // .all // empty) | "\($v) \(.url) \(.sha256)"' \
        "$TMP/formula.json") || {
        echo "error: Homebrew has no $BOTTLE build of $formula" >&2
        exit 1
    }
    echo "==> $formula $version"
    # Homebrew's registry takes this fixed token for anonymous downloads.
    curl -fsSL -H "Authorization: Bearer QQ==" "$url" -o "$TMP/bottle.tar.gz"
    echo "$sha256  $TMP/bottle.tar.gz" | shasum -a 256 -c - >/dev/null
    tar -xzf "$TMP/bottle.tar.gz" -C "$TMP/kegs"
done

cp -R "$TMP"/kegs/*/*/include/ "$TMP/vendor/include/"
cp "$TMP"/kegs/ca-certificates/*/share/ca-certificates/cacert.pem "$TMP/vendor/cacert.pem"

for name in "${DYLIBS[@]}"; do
    lib="$TMP/vendor/lib/$name.dylib"
    cp -L "$TMP"/kegs/*/*/lib/"$name.dylib" "$lib"
    chmod u+w "$lib"
    # Bottles carry @@HOMEBREW_…@@ placeholders where brew would write its
    # own paths; the app loads everything from its Frameworks folder.
    install_name_tool -id "@rpath/$name.dylib" "$lib" 2>/dev/null
    otool -L "$lib" | awk '/@@HOMEBREW/ {print $1}' | while read -r dep; do
        install_name_tool -change "$dep" "@rpath/$(basename "$dep")" "$lib" 2>/dev/null
    done
    codesign --force --sign - "$lib" 2>/dev/null
    ln -s "$name.dylib" "$TMP/vendor/lib/${name%.*}.dylib" # what -l looks for
done

rm -rf core/vendor
mv "$TMP/vendor" core/vendor
echo "Done — core/vendor"
