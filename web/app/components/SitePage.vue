<script setup lang="ts">
import { ArrowDownToLine, Github, Globe2, ChevronDown, Check, RefreshCw } from 'lucide-vue-next'
import languages from '../../languages.json'
import languageEntry from '../language-entry.js?raw'

const preference = 'vibe-key.language'

const { tutorial } = defineProps<{ tutorial: boolean }>()
const { origin, repository } = useRuntimeConfig().public
const code = (useRoute().params.locale || 'zh') as keyof typeof languages
const [lang, tag, og] = languages[code]
const base = code === 'zh' ? '/' : '/' + code + '/'
const guide = base + 'guide/'
const pathFor = (key:string) => (key==='zh' ? '/' : '/'+key+'/') + (tutorial?'guide/':'')
const canonical = origin + pathFor(code)
const c: typeof import('../locales/en.json') = (await import(`../locales/${code}.json`)).default
const title = tutorial ? (c.guideTitle.includes('Vibe Key Mobile') ? c.guideTitle : c.guideTitle + ' | Vibe Key Mobile') : c.title
const description = tutorial ? c.guideDescription : c.description
const tags = Object.values(languages).map(([,tag]) => tag)
const image = origin + '/android/' + code + '-1.png'
useSeoMeta({
 title,description,ogTitle:title,ogDescription:description,ogType:tutorial?'article':'website',
 ogLocale:og,ogImage:origin?image:undefined,ogUrl:origin?canonical:undefined
})
const structuredData = tutorial ? {
 '@type':'TechArticle', headline:c.guideTitle, inLanguage:tag,
 ...(origin ? {url:canonical, image,mainEntityOfPage:canonical}:{}),
 about:{'@type':'SoftwareApplication',name:'Vibe Key Mobile'}
} : {
 '@type':'SoftwareApplication',name:'Vibe Key Mobile',alternateName:'声键',
 operatingSystem:['Android','iOS','macOS','Windows'],applicationCategory:'DeveloperApplication',inLanguage:tags
}
useHead({
 htmlAttrs:{lang:tag},
 link:origin?[
  {rel:'canonical',href:canonical},
  ...Object.entries(languages).map(([key,[,hreflang]])=>({rel:'alternate',hreflang,href:origin+pathFor(key)})),
  {rel:'alternate',hreflang:'x-default',href:origin+pathFor('zh')}
 ]:[],
 script:[
  ...(code==='zh' ? [{
   key:'language-entry', 'data-locales':Object.keys(languages).join(','), 'data-preference':preference,
   innerHTML:languageEntry, tagPriority:'critical' as const
  }] : []),
  {type:'application/ld+json',innerHTML:JSON.stringify({'@context':'https://schema.org',description,...structuredData})}
 ]
})

const picker=ref<HTMLDetailsElement>()
function selectLanguage(key?:keyof typeof languages) {
 const target = new URL(location.href)
 target.pathname = pathFor(key ?? 'zh')
 target.searchParams.delete('lang')
 try {
  if (key) localStorage.setItem(preference,key)
  else localStorage.removeItem(preference)
 } catch {
  if (key==='zh') target.searchParams.set('lang','zh')
 }
 closePicker()
 // Returning to the unprefixed URL re-evaluates browser preferences.
 if (!key && target.href===location.href) location.reload()
 else if (target.href!==location.href) location.assign(target.href)
}
function closePicker(){
 if (!picker.value?.open) return
 picker.value.open=false
 picker.value.querySelector('summary')?.focus()
}
function leave(e:FocusEvent) {
 if (picker.value && !picker.value.contains(e.relatedTarget as Node | null)) picker.value.open=false
}
function outside(e:PointerEvent){
 if (picker.value && !picker.value.contains(e.target as Node)) picker.value.open=false
}
onMounted(()=>document.addEventListener('pointerdown',outside))
onBeforeUnmount(()=>document.removeEventListener('pointerdown',outside))
</script>
<template>
<a class="skip" href="#main">{{c.skip}}</a>
<header><div class="wrap row">
 <a :href="base" class="brand"><img src="/logo.svg" width="36" height="36" alt="">Vibe Key Mobile</a>
 <nav :aria-label="c.main"><a :href="guide">{{c.guide}}</a><a :href="base+'#faq'">{{c.faq}}</a></nav>
 <div class="row actions">
  <a class="github" :href="repository" target="_blank" rel="noopener noreferrer" :aria-label="c.githubLabel" title="GitHub"><Github aria-hidden="true" :size="20"/><span>GitHub</span></a>
  <details ref="picker" class="picker" @keydown.esc="closePicker" @focusout="leave">
   <summary :aria-label="c.language+' · '+lang"><Globe2 aria-hidden="true" :size="18"/><span>{{lang}}</span><ChevronDown aria-hidden="true" :size="14"/></summary>
   <div class="choices">
    <a v-for="([name,language],key) in languages" :key="key" :href="pathFor(key)" @click.exact.prevent="selectLanguage(key)" :lang="language" :hreflang="language" :aria-current="code===key?'page':undefined">{{name}}<Check v-if="code===key" aria-hidden="true" :size="16"/></a>
    <button type="button" @click="selectLanguage()"><RefreshCw aria-hidden="true" :size="15"/>{{c.followBrowser}}</button>
   </div>
  </details>
  <a class="btn dark" :href="base+'#download'">{{c.download}}<ArrowDownToLine aria-hidden="true" :size="17"/></a></div>
</div></header>
<Guide v-if="tutorial" :c="c" :base="base" :code="code"/>
<Landing v-else :c="c" :guide="guide" :code="code"/>
<footer><div class="wrap row"><a class="brand" :href="base"><img src="/logo.svg" width="30" height="30" alt="">Vibe Key Mobile</a>
 <a class="github" :href="repository" target="_blank" rel="noopener noreferrer"><Github aria-hidden="true" :size="18"/>{{c.github}}</a>
 <a href="#main">{{c.back}} ↑</a></div></footer>
</template>
<style src="../site.css"></style>
