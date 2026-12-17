<script setup>
const keys = [
  {x:146,y:170,scale:.60,angle:-17,type:'command'},
  {x:487,y:360,scale:.70,angle:16,type:'enter'},
  {x:315,y:223,scale:1.12,angle:9,type:'mic'}
]
</script>
<template>
<svg viewBox="0 0 640 490" aria-hidden="true">
 <defs>
  <linearGradient id="sky" x2=".25" y2="1"><stop stop-color="#5886ff"/><stop offset="1" stop-color="#373ed0"/></linearGradient>
  <linearGradient id="ivory" x2=".4" y2="1"><stop stop-color="white"/><stop offset="1" stop-color="#e3e9f6"/></linearGradient>
  <linearGradient v-for="(colors,i) in [['#b6c1d8','#f5f8ff','#c4cce0','#8996b2','#a9b4ce'],['#1b2ca6','#799fff','#3155d9','#182687','#2f46bc']]" :id="'wall'+i" :key="i">
   <stop v-for="(c,n) in colors" :key="n" :offset="[0,.12,.62,.9,1][n]" :stop-color="c"/>
  </linearGradient>
  <filter id="blur" x="-60%" y="-100%" width="220%" height="350%"><feGaussianBlur stdDeviation="13"/></filter>
  <pattern id="dots" width="19" height="19" patternUnits="userSpaceOnUse"><circle cx="2" cy="2" r="1" fill="#9eacce"/></pattern>
  <linearGradient id="edge">
   <stop stop-color="black"/><stop offset=".1" stop-color="white"/>
   <stop offset=".9" stop-color="white"/><stop offset="1" stop-color="black"/>
  </linearGradient>
  <mask id="wave"><rect width="640" height="490" fill="url(#edge)"/></mask>
  <radialGradient id="fade"><stop offset=".45" stop-color="white"/><stop offset="1"/></radialGradient>
  <mask id="mask"><rect width="640" height="490" fill="url(#fade)"/></mask>
 </defs>
 <rect width="640" height="490" fill="url(#dots)" mask="url(#mask)"/>
 <g mask="url(#wave)" fill="none" stroke="#3868eb" stroke-width="1.2">
  <path v-for="i in 19" :key="i" :opacity=".25+i/38" :d="`M0 ${304+i} C110 ${303-i*6} 103 ${478-i*5} 238 ${240+i*4} S430 ${-65+i*13} 490 ${136+i*5} S568 ${241-i*5} 640 ${163+i}`"/>
 </g>
 <g v-for="k in keys" :key="k.type" :transform="`translate(${k.x} ${k.y}) scale(${k.scale})`">
  <g :transform="`rotate(${k.angle}) skewX(-11) scale(1 .84)`">
   <rect x="-92" y="-21" width="228" height="191" rx="40" filter="url(#blur)" opacity=".32" fill="#182c62"/>
   <path d="M-105 -72 Q-104 -103 -72 -103 H72 Q104 -103 105 -72 L137 88 Q144 136 98 136 H-74 Q-115 136 -112 96Z" :fill="k.type==='mic'?'url(#wall1)':'url(#wall0)'" stroke="#1724411a"/>
   <rect x="-105" y="-105" width="210" height="210" rx="36" :fill="k.type==='mic'?'url(#sky)':'url(#ivory)'" stroke="#ffffffa0" stroke-width="3"/>
   <rect x="-94" y="-94" width="188" height="188" rx="30" fill="none" stroke="#18316210" stroke-width="2"/>
   <g stroke="#171e30" fill="none" stroke-linecap="round" stroke-linejoin="round" stroke-width="10">
    <g v-if="k.type==='mic'" stroke="white"><rect x="-20" y="-55" width="40" height="76" rx="20" fill="#ffffff" stroke="none"/><path d="M-36 -2v5a36 36 0 0 0 72 0v-5M0 40v17m-18 0h36" stroke-width="8"/></g>
    <path v-else-if="k.type==='command'" d="M-26 -26h52v52h-52zM-26 -26h-16a16 16 0 1 1 16-16zM26 -26v-16a16 16 0 1 1 16 16zM26 26h16a16 16 0 1 1-16 16zM-26 26v16a16 16 0 1 1-16-16z"/>
    <path v-else d="M56 -38v52H-52m29 -29-29 29 29 29"/>
   </g>
  </g>
 </g>
</svg>
</template>
