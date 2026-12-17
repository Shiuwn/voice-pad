<script setup lang="ts">
import { ArrowDownToLine, ChevronRight, Keyboard, Copy, Check, BookOpen } from 'lucide-vue-next'
const {c,base,code}=defineProps<{c:typeof import('../locales/en.json'),base:string,code:string}>()
const sections=[
 {id:'install',title:c.setup,steps:[c.setup1,c.setup2,c.setup3]},
 {id:'pair',title:c.connect,steps:[c.connect1,c.connect2,c.connect3]},
 {id:'dictate',title:c.dictate,steps:[c.dictate1,c.dictate2,c.dictate3],shot:1,alt:c.screen1,sample:code==='zh'?c.prompt1:'Wait 300 milliseconds before searching. Cancel the request if the field is empty.'},
 {id:'shortcuts',title:c.edit,steps:[c.edit1,c.edit2,c.edit3],shot:2,alt:c.screen2,sample:'text:'+c.examplePhrase},
 {id:'whisper',title:c.models,steps:[c.models1,c.models2,c.models3]},
 {id:'vocabulary',title:c.vocabulary,steps:[c.vocabulary1,c.vocabulary2,c.vocabulary3],shot:3,alt:c.screen3,sample:'Nuxt\nTypeScript\nClaude Code'},
 {id:'troubleshooting',title:c.trouble,steps:[c.trouble1,c.trouble2,c.trouble3]}
]
const files=['ggml-base.bin','ggml-large-v3-turbo-q5_0.bin']
const copied=ref('')
async function copy(id:string, content:string) {
 try { await navigator.clipboard.writeText(content); copied.value=id }
 catch { copied.value='error-'+id }
}
</script>
<template>
 <main id="main" class="tutorial">
  <div class="hero-bg">
   <div class="wrap intro">
    <div class="kicker"><a :href="base">{{c.home}}</a><ChevronRight :size="15" aria-hidden="true"/>{{c.guide}}</div>
    <h1>{{c.guideTitle}}</h1>
    <p>{{c.guideDescription}}</p>
   </div>
  </div>
  <div class="wrap layout">
   <aside>
    <h2><BookOpen :size="19" aria-hidden="true"/>{{c.contents}}</h2>
    <ol><li v-for="section in sections" :key="section.id"><a :href="'#'+section.id">{{section.title}}</a></li></ol>
   </aside>
   <article>
    <section v-for="(section,i) in sections" :id="section.id" :key="section.id">
     <h2><span>0{{i+1}}</span>{{section.title}}</h2>
     <div :class="{illustrated:section.shot}">
      <div>
       <ol><li v-for="step in section.steps" :key="step">{{step}}</li></ol>
       <a v-if="i===0" class="btn" :href="base+'#download'"><ArrowDownToLine aria-hidden="true" :size="19"/>{{c.downloadTitle}}</a>
       <div v-if="section.sample" class="sample">
        <div v-if="section.id==='shortcuts'" class="sample-name"><Keyboard :size="18" aria-hidden="true"/>{{c.exampleKey}}</div>
        <div class="snippet">
         <code>{{section.sample}}</code>
         <button type="button" @click="copy(section.id,section.sample)" :aria-label="c.copy" :title="c.copy">
          <Check v-if="copied===section.id" :size="18"/><Copy v-else :size="18"/>
         </button>
        </div>
        <span aria-live="polite">{{copied==='error-'+section.id?c.manualCopy:copied===section.id?c.copied:''}}</span>
       </div>
       <div v-if="section.id==='troubleshooting'" class="weights">
        <a v-for="file in files" :key="file" class="read" :href="'https://huggingface.co/ggerganov/whisper.cpp/blob/main/'+file" target="_blank" rel="noopener noreferrer">{{file}} <ChevronRight :size="16" aria-hidden="true"/></a>
       </div>
      </div>
      <a v-if="section.shot" class="figure" :href="'/android/'+code+'-'+section.shot+'.png'" :aria-label="c.enlarge+' · '+section.alt">
       <img :src="'/android/'+code+'-'+section.shot+'.png'" width="824" height="1804" loading="lazy" :alt="'Android · '+section.alt">
      </a>
     </div>
    </section>
   </article>
  </div>
 </main>
</template>
<style scoped>
.intro{padding:28px 0 52px}
.intro h1{font-size:clamp(2.2rem,4vw,3.8rem);max-width:24em;text-wrap:balance;margin:12px 0 18px}
.intro p{max-width:52rem;font-size:1.1rem}
.kicker{letter-spacing:normal;font-family:inherit;font-size:1rem;font-weight:600}
.layout{display:grid;grid-template-columns:24% minmax(0,1fr);gap:6%;align-items:start;margin-block:44px 80px}
aside{position:sticky;top:20px;max-height:calc(100dvh - 40px);overflow:auto;border-left:2px solid var(--line);padding-left:18px}
aside h2{display:flex;align-items:center;gap:10px;margin:0 0 10px;font-size:1.09rem;color:var(--accent)}
aside a{padding:7px 0;line-height:1.45;font-size:.96rem}
aside ol{padding-left:1.55rem;color:var(--muted);list-style:decimal-leading-zero}
ol{margin:0;padding-left:1.35rem}
li::marker{font-weight:600;color:var(--accent)}
section{padding:36px 0 42px;border-bottom:1px solid var(--line);scroll-margin-top:20px}
section:first-child{padding-top:0}
section h2{display:flex;gap:14px;align-items:baseline;font-size:clamp(1.5rem,2vw,2rem);margin:0 0 22px;letter-spacing:-.025em}
section h2 span{color:var(--accent);font:600 1.2rem ui-monospace,monospace}
section:target h2{color:var(--accent)}
section li{line-height:1.78;margin-bottom:14px;padding-inline-start:6px;color:#364462}
.illustrated{display:grid;grid-template-columns:minmax(0,1fr) minmax(162px,27%);gap:28px;align-items:start}
.figure{justify-content:center;border-radius:22px;background:var(--soft);padding:16px}
.figure img{width:100%;height:auto;border:3px solid var(--ink);border-radius:16px}
.sample{margin-top:20px;color:var(--accent);font-size:.92rem}
.sample-name,.snippet,.snippet button{display:flex;align-items:center;gap:10px}
.sample-name{font-weight:600;margin-bottom:10px}
.snippet{background:var(--console);color:white;border-radius:14px;justify-content:space-between;padding:10px 8px 10px 18px}
.snippet code{font: .96rem/1.65 ui-monospace,monospace;white-space:pre-wrap;overflow-wrap:anywhere}
.snippet button{color:var(--sky);min-width:44px;min-height:44px;justify-content:center}
.snippet button:focus-visible{outline-color:#ffca76}
.weights{display:flex;gap:0 24px;flex-wrap:wrap}
@media(max-width:900px){
 .layout{grid-template-columns:minmax(0,1fr);gap:32px;margin-block:32px}
 aside{position:static;max-height:none}
 .intro{padding-block:16px 36px}
}
@media(max-width:600px){
 .illustrated{grid-template-columns:minmax(0,1fr)}
 .figure{max-width:250px;margin:auto}
}
</style>
