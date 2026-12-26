<script setup>
import ServiceIcon from '@/components/ServiceIcon.vue'

defineProps({
  service: { type: Object, required: true },
})
</script>

<template>
  <article class="card card--interactive service-card">
    <div class="service-card__top">
      <div class="service-card__icon" aria-hidden="true">
        <ServiceIcon v-if="service.iconName" :name="service.iconName" :size="24" />
        <template v-else>{{ service.icon }}</template>
      </div>
      <span class="badge badge--gold">{{ service.category }}</span>
    </div>
    <h3 class="service-card__title">{{ service.title }}</h3>
    <p class="service-card__text">{{ service.description }}</p>
    <div class="service-card__foot">
      <RouterLink :to="{ name: 'accueil', hash: '#contact' }" class="service-card__link">
        <span>En savoir plus</span>
        <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
          <path d="M5 12h14M13 6l6 6-6 6" />
        </svg>
      </RouterLink>
    </div>
  </article>
</template>