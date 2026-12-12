/* The page is written in English. A file in `languages` replaces its text, with the English as the key. */
const LANGUAGES = { en: 'English', es: 'Español', 'pt-BR': 'Português', tr: 'Türkçe', ru: 'Русский', fa: 'فارسی', ar: 'العربية', hi: 'हिन्दी', 'zh-Hans': '简体中文', ja: '日本語' }

const Language = (() => {
  const root = document.documentElement
  const DIGITS = { fa: '۰۱۲۳۴۵۶۷۸۹', ar: '٠١٢٣٤٥٦٧٨٩' }
  // "es-MX" finds "es", and "pt" finds "pt-BR". Traditional Chinese is another script, so it finds nothing.
  const base = tag => tag.toLowerCase().split('-')[0]
  const match = tag => tag && !/^zh-(hant|tw|hk|mo)/i.test(tag) && Object.keys(LANGUAGES).find(code => base(code) === base(tag))
  const saved = () => { try { return localStorage.getItem('language') } catch { return null } }

  const asked = match(new URLSearchParams(location.search).get('lang'))
  let code = asked || match(saved()) || navigator.languages.map(match).find(Boolean) || 'en'
  let text = {}

  function use(next) { code = next; root.lang = code; root.dir = code === 'fa' || code === 'ar' ? 'rtl' : 'ltr' }
  use(code)
  // Set here and not in the page, or every language would first claim to be the English one.
  const canonical = document.createElement('link')
  canonical.rel = 'canonical'
  canonical.href = 'https://notch-out.vercel.app/' + (asked && asked !== 'en' ? '?lang=' + asked : '')
  document.head.append(canonical)

  const t = (english, values = {}) => Object.entries(values).reduce((s, [name, value]) => s.replace(`{${name}}`, value), text[english] ?? english)
  const digits = value => String(value).replace(/\d/g, d => DIGITS[code]?.[d] ?? d)

  const plain = html => html.replace(/&nbsp;| /g, ' ').trim()
  function translatePage() {
    for (const e of document.querySelectorAll('title, body *')) {
      const links = e.innerHTML.match(/<a [^>]*>/g) || []
      const translated = text[plain(e.innerHTML).replace(/<a [^>]*>/g, '<a>')]
      if (translated) e.innerHTML = translated.replace(/<a>/g, () => links.shift())
    }
    for (const [selector, name] of [['[aria-label]', 'aria-label'], ['meta[name=description]', 'content']]) {
      for (const e of document.querySelectorAll(selector)) e.setAttribute(name, t(e.getAttribute(name)))
    }
  }

  function fillMenu() {
    const menu = document.getElementById('language')
    for (const [value, name] of Object.entries(LANGUAGES)) { const o = new Option(name, value, value === code, value === code); o.lang = value; menu.append(o) }
    menu.parentElement.hidden = false
    menu.addEventListener('change', () => {
      try { localStorage.setItem('language', menu.value) } catch { /* The address still says it. */ }
      const url = new URL(location); url.searchParams.set('lang', menu.value)
      history.replaceState(null, '', url); location.reload()
    })
  }

  const parsed = new Promise(done => document.readyState === 'loading' ? document.addEventListener('readystatechange', done, { once: true }) : done())
  async function load() {
    if (code !== 'en') {
      root.classList.add('translating')
      try {
        const wait = AbortSignal.timeout(5000)
        const file = await fetch(`languages/${code}.json`, { signal: wait })
        if (!file.ok) throw new Error(file.status)
        text = await file.json()
        // The headline is split into words, so its font has to be there first.
        if (root.dir === 'rtl') await Promise.race([document.fonts.load('600 1em Vazirmatn', 'چشم'), new Promise(done => setTimeout(done, 2500))]).catch(() => {})
      } catch { use('en') }
    }
    await parsed
    if (code !== 'en') translatePage()
    fillMenu()
    root.classList.remove('translating')
  }
  return { ready: load(), t, digits, get code() { return code } }
})()
