<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import logoUrl from '@/assets/logo.jpg'
import { useAuth } from '@/composables/useAuth'
import { useToast } from '@/composables/useToast'
import { useI18n } from '@/i18n'

const route = useRoute()
const router = useRouter()
const { session, isAuthenticated, isAdmin, ready, logout, init } = useAuth()
const { success, info } = useToast()
const { t } = useI18n()

const menuOpen = ref(false)

const nav = computed(() => [
  { name: 'admin-tableau-de-bord', label: t('admin.navDashboard'), icon: '📊' },
  { name: 'admin-utilisateurs', label: t('admin.navUsers'), icon: '👤' },
  { name: 'admin-devis', label: t('admin.navQuotes'), icon: '🧾' },
  { name: 'admin-messages', label: t('admin.navMessages'), icon: '✉️' },
  { name: 'admin-services', label: t('admin.navServices'), icon: '🧰' },
  { name: 'admin-equipe', label: t('admin.navTeam'), icon: '👥' },
  { name: 'admin-realisations', label: t('admin.navRealisations'), icon: '🏆' },
  { name: 'admin-parametres', label: t('admin.navSettings'), icon: '⚙️' },
])

const currentTitle = computed(
  () => nav.value.find((item) => item.name === route.name)?.label || t('admin.dashboardTitle'),
)

function onKeydown(event) {
  if (event.key === 'Escape') menuOpen.value = false
}

watch(menuOpen, (isOpen) => {
  document.body.style.overflow = isOpen ? 'hidden' : ''
})

watch(
  () => route.fullPath,
  () => {
    menuOpen.value = false
  },
)

watch([ready, isAuthenticated, isAdmin], ([isReady, authed, admin]) => {
  if (!isReady) return
  if (!authed || !admin) {
    info(t(authed ? 'login.notAdmin' : 'login.requiresAuth'))
    router.replace({ name: 'connexion', query: { redirect: route.fullPath } })
  }
})

async function signOut() {
  await logout()
  menuOpen.value = false
  success(t('nav.signedOut'))
  router.replace({ name: 'connexion' })
}

onMounted(() => {
  init()
  window.addEventListener('keydown', onKeydown)
})

onBeforeUnmount(() => {
  window.removeEventListener('keydown', onKeydown)
  document.body.style.overflow = ''
})
</script>

<template>
  <div class="admin">
    <Transition name="drawer-fade">
      <div v-if="menuOpen" class="admin__backdrop" @click="menuOpen = false" />
    </Transition>

    <aside id="admin-side-menu" class="admin__side" :class="{ 'is-open': menuOpen }">
      <div class="admin__side-head">
        <RouterLink to="/" class="admin__brand">
          <img class="brand-logo" :src="logoUrl" alt="AD INNOVATION SERVICES PLUS" width="342" height="100" />
        </RouterLink>
        <button
          class="admin__side-close"
          type="button"
          :aria-label="t('nav.closeMenu')"
          @click="menuOpen = false"
        >
          ✕
        </button>
      </div>

      <div class="admin__side-body">
        <nav class="admin__nav" :aria-label="t('admin.navMenu')">
          <RouterLink v-for="item in nav" :key="item.name" :to="{ name: item.name }">
            <span aria-hidden="true">{{ item.icon }}</span>
            {{ item.label }}
          </RouterLink>
        </nav>

        <div class="admin__side-foot">
          <div class="admin__user-box">
            <span class="badge badge--gold">{{ t('admin.roleAdmin') }}</span>
            <span class="admin__user">{{ session?.user?.email || t('admin.session') }}</span>
          </div>
          <RouterLink to="/" class="icon-btn">{{ t('common.viewSite') }}</RouterLink>
          <button class="btn btn--sm btn--light" type="button" @click="signOut">
            {{ t('common.logout') }}
          </button>
        </div>
      </div>
    </aside>

    <div class="admin__main">
      <div class="admin__mobile-bar">
        <button
          class="admin__menu-toggle"
          type="button"
          :aria-expanded="menuOpen"
          aria-controls="admin-side-menu"
          :aria-label="t('admin.navMenu')"
          @click="menuOpen = true"
        >
          ☰
        </button>
        <span class="admin__mobile-title">{{ currentTitle }}</span>
        <RouterLink to="/" class="admin__mobile-home" :aria-label="t('common.viewSite')">
          <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6" />
            <polyline points="15 3 21 3 21 9" />
            <line x1="10" y1="14" x2="21" y2="3" />
          </svg>
        </RouterLink>
      </div>

      <RouterView />
    </div>
  </div>
</template>
