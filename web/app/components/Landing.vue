<script setup lang="ts">
import { ArrowDownToLine, Mic, Laptop, Smartphone, Monitor, ChevronDown, X, Expand, AudioLines, Keyboard, Wifi, ArrowRight, ChevronLeft, ChevronRight, RefreshCw, Terminal, Copy, Check, Info } from 'lucide-vue-next'
const { c, code, guide } = defineProps<{ c:typeof import('../locales/en.json'), code:string, guide:string }>()
const { downloads } = useRuntimeConfig().public
const shot=(i:number)=>'/android/'+code+'-'+(i+1)+'.png'
const download = c.download
const screens=[
 [c.screen1,c.screenBody1],
 [c.screen2,c.screenBody2],
 [c.screen3,c.screenBody3]
]
const steps=[
 [Wifi,c.pair,c.pairBody],
 [Mic,c.speak,c.speakBody],
 [Keyboard,c.review,c.reviewBody]
] as const
const systems=[
 [Smartphone,'Android',c.android,'APK'],
 [Laptop,'macOS',c.mac,'ZIP'],
 [Monitor,'Windows',c.windows,'EXE']
] as const
const faq=[
 [c.trayQuestion,c.trayAnswer],
 [c.permissionQuestion,c.permissionAnswer],
 [c.reviseQuestion,c.reviseAnswer],
 [c.compatibilityQuestion,c.compatibilityAnswer],
 [c.audioQuestion,c.audioAnswer],
 [c.vocabQuestion,c.vocabAnswer],
 [c.modelsQuestion,c.modelsAnswer]
]
const prompts = [
 c.prompt1,
 c.prompt2,
 c.prompt3
]
const example = ref(0)
const copyState = ref('')
function nextExample() {
  copyState.value = ''
  example.value = (example.value + 1) % prompts.length
}
async function copyPrompt() {
  const id = example.value
  try {
    await navigator.clipboard.writeText(prompts[id]!)
    if(id === example.value) copyState.value = 'ok'
  } catch {
    if(id === example.value) copyState.value = 'error'
  }
}
const selected=ref(0)
function moveShot(direction:number) {
  selected.value = (selected.value + direction + screens.length) % screens.length
}
const modal=ref<HTMLDialogElement>()
function openShot(i:number){selected.value=i;modal.value?.showModal()}
</script>
<template>
<main id="main">
 <div class="hero-bg"><div class="wrap hero">
  <div>
   <div class="kicker"><AudioLines aria-hidden="true" :size="21"/> {{c.kicker}}</div>
   <h1>{{c.line1}}<br><em>{{c.line2}}</em></h1>
   <p>{{c.intro}}</p>
   <div class="row ctas"><a href="#download" class="btn"><ArrowDownToLine aria-hidden="true" :size="20"/>{{download}}</a><a :href="guide" class="btn plain">{{c.guide}}<ArrowRight aria-hidden="true" :size="18"/></a></div>
   <small><Smartphone aria-hidden="true" :size="16"/> Android / iPhone <ArrowRight aria-hidden="true" :size="16"/> <Monitor aria-hidden="true" :size="16"/> macOS / Windows</small>
  </div>
  <div class="demo">
   <Keys class="art"/>
   <div class="console">
    <div class="row">
     <span><Terminal aria-hidden="true" :size="18"/>{{c.sample}}</span>
     <button @click="nextExample"><RefreshCw aria-hidden="true" :size="15"/>{{c.nextExample}}</button>
    </div>
    <div class="prompt">
     <p aria-live="polite">{{prompts[example]}}</p>
     <button @click="copyPrompt" :aria-label="c.copy" :title="c.copy"><Check aria-hidden="true" v-if="copyState==='ok'" :size="20"/><Copy aria-hidden="true" v-else :size="19"/></button>
    </div>
    <div role="status" :class="{sr:copyState!=='error'}">{{copyState==='error'?c.manualCopy:copyState==='ok'?c.copied:''}}</div>
   </div>
  </div>
 </div>
 </div>
 <section id="guide" class="wrap">
  <div class="kicker">01 &nbsp; / &nbsp; {{c.guide}}</div>
  <h2>{{c.workflow}}</h2>
  <div class="grid"><article v-for="([icon,name,desc],i) in steps" :key="i"><div class="step"><component :is="icon" class="icon" aria-hidden="true"/><span>0{{i+1}}</span></div><h3>{{name}}</h3><p>{{desc}}</p></article></div>
 </section>
 <section id="android">
  <div class="wrap">
   <div class="kicker">02 &nbsp; / &nbsp; ANDROID</div>
   <h2>{{c.screenshots}}</h2>
   <p>{{c.caption}}</p>
   <div class="grid shots">
    <article v-for="([name,desc],i) in screens" :key="i">
     <button @click="openShot(i)" :aria-label="c.enlarge+' '+name"><img width="824" height="1804" loading="lazy" :src="shot(i)" :alt="'Android · '+name"><Expand aria-hidden="true" :size="18"/></button>
     <h3>{{name}}</h3><p>{{desc}}</p>
     <a class="read" :href="guide+'#'+['dictate','shortcuts','whisper'][i]">{{i===1?c.edit:c.guide}} <ArrowRight aria-hidden="true" :size="17"/></a>
    </article>
   </div>
  </div>
 </section>
 <section id="download">
  <div class="wrap"><div class="kicker">03 &nbsp; / &nbsp; {{c.download}}</div>
  <h2>{{c.downloadTitle}}</h2>
  <p>{{c.install}}</p>
  <div class="grid"><article v-for="([icon,name,desc,ext],i) in systems" :key="i"><component :is="icon" :size="31" aria-hidden="true"/><h3>{{name}}</h3><p>{{desc}}</p><a v-if="downloads[i]" class="btn" :href="downloads[i]" download><ArrowDownToLine aria-hidden="true" :size="18"/>{{c.get}} {{ext}}</a><span v-else>{{c.unavailable}}</span></article></div>
  <p class="tray"><Info aria-hidden="true" :size="18"/>{{c.tray}}</p>
  </div>
 </section>
 <section class="wrap" id="faq">
  <h2>{{c.questions}}</h2>
  <details v-for="([q,a],i) in faq" :key="i"><summary>{{q}}<ChevronDown aria-hidden="true"/></summary><p>{{a}}</p></details>
 </section>
</main>
<dialog ref="modal" @click.self="modal?.close()" @keydown.left.prevent="moveShot(-1)" @keydown.right.prevent="moveShot(1)" :aria-label="c.gallery">
 <img :src="shot(selected)" :alt="screens[selected]?.[0]">
 <div class="toolbar">
  <button @click="moveShot(-1)" :aria-label="c.previous"><ChevronLeft aria-hidden="true"/></button>
  <span aria-live="polite">{{selected+1}} / {{screens.length}}</span>
  <button @click="moveShot(1)" :aria-label="c.next"><ChevronRight aria-hidden="true"/></button>
  <button autofocus @click="modal?.close()" :aria-label="c.close"><X aria-hidden="true"/></button>
 </div>
</dialog>
</template>
