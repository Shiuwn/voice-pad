// Inlined in the head of unprefixed pages so a locale change can start
// before the page is painted. Only build-time language codes become paths.
(() => {
  const { locales, preference } = document.currentScript.dataset
  const supported = locales.split(',')
  const url = new URL(location.href)
  if (url.searchParams.get('lang') === 'zh') return

  let code
  try {
    code = localStorage.getItem(preference)
  } catch {
    // Private browsing can block storage without blocking language detection.
  }
  if (!supported.includes(code)) {
    const preferences = navigator.languages?.length ? navigator.languages : [navigator.language]
    code = preferences
      .map(tag => tag.toLowerCase().split(/[-_]/)[0])
      .find(lang => supported.includes(lang)) || 'en'
  }
  if (code !== 'zh') {
    url.pathname = '/' + code + url.pathname
    location.replace(url.href)
  }
})()
