<script setup>
defineProps({
  name: { type: String, default: 'tool' },
  size: { type: [Number, String], default: 24 },
})
</script>

<template>
  <svg
    class="svc-icon"
    :width="size"
    :height="size"
    viewBox="0 0 24 24"
    fill="none"
    stroke="currentColor"
    stroke-width="2"
    stroke-linecap="round"
    stroke-linejoin="round"
    aria-hidden="true"
  >
    <!-- electrical / lightning -->
    <template v-if="name === 'electrical'">
      <path d="M13 2 3 14h9l-1 8 10-12h-9l1-8z" />
    </template>

    <!-- plumbing / droplet + pipe -->
    <template v-else-if="name === 'plumbing'">
      <path d="M12 2.7 17.7 8.4a8 8 0 1 1-11.3 0Z" />
      <path d="M9.5 14.5a3 3 0 0 0 3 2.5" />
    </template>

    <!-- tiling / grid -->
    <template v-else-if="name === 'tiling'">
      <rect x="3" y="3" width="7" height="7" rx="1.5" />
      <rect x="14" y="3" width="7" height="7" rx="1.5" />
      <rect x="3" y="14" width="7" height="7" rx="1.5" />
      <rect x="14" y="14" width="7" height="7" rx="1.5" />
    </template>

    <!-- solar / sun panel -->
    <template v-else-if="name === 'solar'">
      <circle cx="12" cy="12" r="4" />
      <path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41" />
    </template>

    <!-- cctv / security camera -->
    <template v-else-if="name === 'cctv'">
      <path d="m16.75 12 3.63-1.45a.5.5 0 0 1 .62.48v3.94a.5.5 0 0 1-.62.48L16.75 14" />
      <rect x="3" y="7" width="13.75" height="10" rx="2.5" />
      <circle cx="9.8" cy="12" r="2.2" />
    </template>

    <!-- fallback wrench -->
    <template v-else>
      <path d="M14.7 6.3a1 1 0 0 0 0 1.4l1.6 1.6a1 1 0 0 0 1.4 0l3.77-3.77a6 6 0 0 1-7.94 7.94l-6.91 6.91a2.12 2.12 0 0 1-3-3l6.91-6.91a6 6 0 0 1 7.94-7.94l-3.76 3.76z" />
    </template>
  </svg>
</template>
