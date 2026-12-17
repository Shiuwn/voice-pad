import assert from 'node:assert/strict'
import { existsSync, readFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { runInNewContext } from 'node:vm'

const root = '.output/public'
const read = path => readFileSync(root + path, 'utf8')
const hashes = new Map()
function hash(path) {
  if (!hashes.has(path)) hashes.set(path, createHash('sha256').update(readFileSync(path)).digest('hex'))
  return hashes.get(path)
}
const languages = JSON.parse(readFileSync('languages.json','utf8'))
const strings = code => JSON.parse(readFileSync('app/locales/' + code + '.json','utf8'))
const fields = Object.keys(strings('en')).sort()
const titles = new Set()
const descriptions = new Set()

// Exercise the pre-rendered entry script without starting a browser.
function checkLanguageRouting(html, home, tutorial) {
  const script = html.match(/<script [^>]*data-locales="([^"]+)"[^>]*>([\s\S]*?)<\/script>/)
  if (home !== '/') {
    assert.equal(script, null, 'Explicit locale URLs must stay on the requested page')
    return
  }
  assert.ok(script)
  const path = (tutorial ? '/guide/' : '/') + '?src=test#shortcuts'
  for (const [preferred, saved, expected] of [
    [['zh-Hant'], null, 'zh'],
    [['it-IT', 'pt-BR'], null, 'pt'],
    [['it-IT'], null, 'en'],
    [['ja-JP'], 'zh', 'zh'],
    [['ja-JP'], 'es', 'es'],
    [['fr-CA'], 'invalid', 'fr'],
    [['de-DE'], 'blocked', 'de']
  ]) {
    const location = {
      href:'https://example.org' + path,
      replace(href) { this.href = href }
    }
    runInNewContext(script[2], {
      URL, location,
      document:{ currentScript:{ dataset:{locales:script[1]} } },
      navigator:{languages:preferred},
      localStorage:{ getItem() {
        if (saved==='blocked') throw new Error('Private mode')
        return saved
      } }
    })
    assert.equal(location.href, 'https://example.org' + (expected==='zh' ? '' : '/' + expected) + path)
  }
}
const sitemap = read('/robots.txt').match(/^Sitemap: (.+)\/sitemap.xml$/m)
const preview = process.env.VERCEL_ENV === 'preview'
const host = process.env.VERCEL_PROJECT_PRODUCTION_URL
const site = process.env.SITE_URL || (host ? 'https://' + host : '')
const origin = site ? new URL(site).origin : sitemap?.[1]
assert.equal(sitemap?.[1], preview ? undefined : origin)
assert.equal(existsSync(root + '/sitemap.xml'), Boolean(origin && !preview))
for (const [locale,[,lang]] of Object.entries(languages)) {
 const content = strings(locale)
 assert.deepEqual(Object.keys(content).sort(),fields,locale)
 for (const value of Object.values(content)) assert.ok(value.trim().length)
 const home = locale === 'zh' ? '/' : '/' + locale + '/'
 for (const tutorial of [false,true]) {
  const route = home + (tutorial ? 'guide/' : '')
  const html = read(route + 'index.html')
  checkLanguageRouting(html,home,tutorial)
  assert.ok(html.includes(content.followBrowser))
  const nav = html.match(/<nav\b[^>]*>([\s\S]*?)<\/nav>/)[1]
  assert.ok(nav.includes('href="'+home+'guide/"') && nav.includes('href="'+home+'#faq"'), route)
  assert.ok(!nav.includes('#android'), route+' screenshot navigation link')
  const repo = process.env.GITHUB_REPO_URL || 'https://github.com/Shiuwn/voice-pad'
  for (const section of ['header', 'footer']) {
    const links = html.split('<' + section + '>')[1].split('</' + section + '>')[0]
    assert.ok(links.includes('href="' + repo + '"'), section + ' GitHub link')
  }
  assert.ok(html.includes('Large V3 Turbo Q5_0'))
  if (tutorial) {
    for (const anchor of ['install','pair','dictate','shortcuts','whisper','vocabulary','troubleshooting']) {
      assert.ok(html.includes('id="'+anchor+'"') && html.includes('href="#'+anchor+'"'), route+' '+anchor)
    }
    for (const sample of ['Shift+Enter','text:', 'F7','Ctrl+C', '39681', 'ggml-base.bin']) assert.ok(html.includes(sample), route+' '+sample)
  } else {
    assert.match(html, /<title>[^<]*vibe coding/i)
    assert.ok(html.includes('href="'+home+'guide/#shortcuts"'))
  }
  for (const code of Object.keys(languages)) {
    const path = (code==='zh'?'/':'/'+code+'/') + (tutorial?'guide/':'')
    assert.ok(html.includes('href="'+path+'"'), route+' language '+path)
  }
  assert.equal(html.includes('noindex'), preview)
  assert.ok(html.includes('lang="' + lang + '"'))
  titles.add(html.match(/<title>([^<]+)<\/title>/)[1])
  descriptions.add(html.match(/<meta name="description" content="([^"]+)">/)[1])
  assert.match(html, /<meta name="description" content="[^"]+">/)
  assert.equal((html.match(/<h1\b/g) || []).length, 1)
  const data = JSON.parse(html.match(/<script type="application\/ld\+json">([^<]+)</)[1])
  assert.equal(data['@type'], tutorial ? 'TechArticle' : 'SoftwareApplication')
  assert.equal(html.includes('rel="canonical"'), Boolean(origin))
  if (origin) {
    assert.ok(html.includes('rel="canonical" href="' + origin + route + '"'))
    if (!preview) assert.ok(read('/sitemap.xml').includes('<loc>' + origin + route + '</loc>'))
    const alternates = html.match(/<link rel="alternate"[^>]+>/g) || []
    assert.equal(alternates.length,Object.keys(languages).length+1)
    for (const code of [...Object.values(languages).map(([,tag])=>tag),'x-default']) {
      assert.ok(alternates.some(link=>link.includes('hreflang="'+code+'"') && link.includes(tutorial?'/guide/"':'/"')))
    }
  }
  for (let i = 1; i <= 3; i++) {
    const path = '/android/' + locale + '-' + i + '.png'
    assert.ok(html.includes('src="' + path + '"') && existsSync(root + path))
  }
  if (tutorial) continue
  for (const [file, external] of [
    ['VibeKeyMobile.apk', process.env.ANDROID_DOWNLOAD_URL],
    ['VibeKeyMobile.exe', process.env.WINDOWS_DOWNLOAD_URL],
    ['VibeKeyMobile-Mac.zip', process.env.MAC_DOWNLOAD_URL]
  ]) {
    const source = '../dist/' + file
    const path = '/downloads/' + file
    if (external) {
      const href = new URL(external).href.replaceAll('&', '&amp;')
      assert.ok(html.includes('href="' + href + '"'), file)
      assert.ok(!existsSync(root + path))
      continue
    }
    assert.equal(html.includes('href="' + path + '"'), existsSync(source), file)
    if (existsSync(source)) assert.equal(hash(root + path), hash(source), file)
  }
 }
 console.log(lang, 'home + guide OK')
}
assert.equal(titles.size,18)
assert.equal(descriptions.size,18)
