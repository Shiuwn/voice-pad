import languages from './languages.json'
import { existsSync, copyFileSync, mkdirSync, writeFileSync, rmSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
const routes = Object.keys(languages).flatMap(code => {
  const base = code === 'zh' ? '/' : '/' + code + '/'
  return [base, base + 'guide/']
})
const productionHost = process.env.VERCEL_PROJECT_PRODUCTION_URL
const site = process.env.SITE_URL || (productionHost ? 'https://' + productionHost : '')
const preview = process.env.VERCEL_ENV === 'preview'
function publicUrl(value: string, key: string) {
  const url = new URL(value)
  if (url.protocol !== 'https:' || url.username || url.password) {
    throw new Error(key + ' must be a public HTTPS URL')
  }
  return url
}
const repository = process.env.GITHUB_REPO_URL || 'https://github.com/Shiuwn/voice-pad'
if (!/^https:\/\/github\.com\/[\w-]+\/[\w.-]+\/?$/.test(repository)) {
  throw new Error('GITHUB_REPO_URL must be an HTTPS GitHub repository URL')
}
const origin = site ? publicUrl(site, 'SITE_URL').origin : ''
const dir = fileURLToPath(new URL('./public/downloads/', import.meta.url))
mkdirSync(dir, { recursive: true })
const files = ['VibeKeyMobile.apk', 'VibeKeyMobile-Mac.zip', 'VibeKeyMobile.exe']
const variables = ['ANDROID_DOWNLOAD_URL', 'MAC_DOWNLOAD_URL', 'WINDOWS_DOWNLOAD_URL']
const downloads = files.map((name, index) => {
  const key = variables[index]
  const external = process.env[key]
  if (external) {
    rmSync(dir+name,{force:true})
    return publicUrl(external, key).href
  }
  const src = fileURLToPath(new URL('../dist/'+name,import.meta.url))
  if (existsSync(src)) {
    copyFileSync(src,dir+name)
    return '/downloads/'+name
  }
  rmSync(dir+name,{force:true})
  return ''
})
if (origin && !preview) {
  const urls = routes.map(p => '<url><loc>'+origin+p+'</loc></url>').join('')
  writeFileSync(dir+'../sitemap.xml','<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'+urls+'</urlset>')
} else rmSync(dir+'../sitemap.xml',{force:true})
writeFileSync(dir+'../robots.txt','User-agent: *\nAllow: /\n'+(origin && !preview?'Sitemap: '+origin+'/sitemap.xml\n':''))
export default defineNuxtConfig({
  compatibilityDate: '2025-07-15',
  modules: ['@vercel/analytics'],
  devtools: {enabled:false},
  experimental: { payloadExtraction: false },
  runtimeConfig: { public: { origin, downloads, repository } },
  nitro: { prerender: { routes } },
  app: {
    head: {
      link: [{rel:'icon', href:'/logo.svg'}],
      meta: preview ? [{name:'robots', content:'noindex, nofollow'}] : []
    }
  }
})
