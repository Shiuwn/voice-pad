<script setup lang="ts">
import languages from '../../../languages.json'
definePageMeta({
 validate: route => !route.params.locale || (route.params.locale !== 'zh' && Object.hasOwn(languages, String(route.params.locale)))
})
</script>
<template><SitePage :tutorial="false"/></template>
