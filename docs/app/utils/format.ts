function formatSize(bytes: number): string {
  return `${(bytes / 1_000_000).toFixed(1)} MB`
}

function formatDate(date: string, locale: string): string {
  // A fixed time zone: the server runs in UTC and would print another day than the browser.
  return new Intl.DateTimeFormat(locale, {
    dateStyle: 'medium',
    timeZone: 'America/Sao_Paulo',
  }).format(new Date(date))
}

function formatCount(count: number, locale: string): string {
  return new Intl.NumberFormat(locale, { notation: 'compact' }).format(count)
}

export { formatCount, formatDate, formatSize }
