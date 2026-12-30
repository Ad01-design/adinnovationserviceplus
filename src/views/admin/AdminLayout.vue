<script setup>
import { computed, onMounted, ref, watch } from 'vue'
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
  success(t('nav.signedOut'))
  router.replace({ name: 'connexion' })
}

onMounted(() => init())
</script>

<template>
  <div class="admin">
    <aside class="admin__side" :class="{ 'is-open': menuOpen }">
      <div class="admin__side-head">
        <RouterLink to="/" class="admin__brand">
          <img class="brand-logo" :src="logoUrl" alt="AD INNOVATION SERVICES PLUS" width="342" height="100" />
        </RouterLink>
        <button
          class="admin__menu-toggle"
          type="button"
          :aria-expanded="menuOpen"
          :aria-label="t('admin.navMenu')"
          @click="menuOpen = !menuOpen"
        >
          {{ menuOpen ? '✕' : '☰' }}
        </button>
      </div>

      <div class="admin__side-body">
        <nav class="admin__nav">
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
      <RouterView />
    </div>
  </div>
</template>
