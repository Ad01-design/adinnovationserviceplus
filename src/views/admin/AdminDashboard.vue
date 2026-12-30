<script setup>
import { computed, onMounted, ref } from 'vue'
import { getRealisationsAll, getTeamAll, listMessages, listQuotes, listUsers } from '@/lib/api'
import { useServices } from '@/composables/useServices'
import { messageStatusKeys, quoteStatusKeys, useI18n } from '@/i18n'
import { formatDate, statusTone } from '@/lib/utils'

const { services, loadAll } = useServices()
const { t, statusLabel } = useI18n()

const messages = ref([])
const quotes = ref([])
const users = ref([])
const teamCount = ref(0)
const realisationCount = ref(0)
const loading = ref(true)
const usersLoadError = ref('')
const loadErrors = ref([])

const activeServices = computed(() => services.value.filter((s) => s.active !== false).length)
const newMessages = computed(() => messages.value.filter((m) => m.status === 'nouveau'))
const pendingQuotes = computed(() =>
  quotes.value.filter((q) => q.status === 'nouveau' || q.status === 'en_cours'),
)
const adminUsersCount = computed(() => users.value.filter((u) => u.is_admin || u.role === 'admin').length)
const simpleUsersCount = computed(() => users.value.length - adminUsersCount.value)

/* Chaque carte renvoie vers la section concernée. */
const stats = computed(() => [
  {
    to: { name: 'admin-utilisateurs' },
    icon: '👤',
    label: t('admin.statUsers'),
    value: usersLoadError.value ? '—' : users.value.length,
  },
  {
    to: { name: 'admin-devis' },
    icon: '🧾',
    label: t('admin.statPendingQuotes'),
    value: pendingQuotes.value.length,
  },
  {
    to: { name: 'admin-messages' },
    icon: '✉️',
    label: t('admin.statOpenMessages'),
    value: newMessages.value.length,
  },
  {
    to: { name: 'admin-services' },
    icon: '🧰',
    label: t('admin.statServices'),
    value: activeServices.value,
  },
  {
    to: { name: 'admin-devis' },
    icon: '📨',
    label: t('admin.statTotalQuotes'),
    value: quotes.value.length,
  },
  {
    to: { name: 'admin-equipe' },
    icon: '👥',
    label: t('admin.navTeam'),
    value: teamCount.value,
  },
  {
    to: { name: 'admin-realisations' },
    icon: '🏆',
    label: t('admin.navRealisations'),
    value: realisationCount.value,
  },
])

/* Répartition par statut, avec une barre de progression. */
function breakdown(rows, keys, kind) {
  const total = rows.length || 1
  return keys.map((key) => {
    const count = rows.filter((row) => row.status === key).length
    return {
      key,
      label: statusLabel(kind, key),
      tone: statusTone(key),
      count,
      percent: Math.round((count / total) * 100),
    }
  })
}

const messageBreakdown = computed(() => breakdown(messages.value, messageStatusKeys, 'message'))
const quoteBreakdown = computed(() => breakdown(quotes.value, quoteStatusKeys, 'quote'))
const userBreakdown = computed(() => {
  const total = users.value.length || 1
  return [
    {
      key: 'admin',
      label: t('admin.roleAdmin'),
      tone: 'gold',
      count: adminUsersCount.value,
      percent: Math.round((adminUsersCount.value / total) * 100),
    },
    {
      key: 'user',
      label: t('admin.roleUser'),
      tone: 'muted',
      count: simpleUsersCount.value,
      percent: Math.round((simpleUsersCount.value / total) * 100),
    },
  ]
})

function userInitials(u) {
  const source = (u.full_name || u.email || '?').trim()
  const parts = source.split(/\s+/).filter(Boolean)
  if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase()
  return source.slice(0, 2).toUpperCase()
}

async function fetchAll() {
  loading.value = true
  usersLoadError.value = ''
  loadErrors.value = []

  const safe = (promise, label, onErr) =>
    promise.catch((err) => {
      const msg = err?.message || String(err)
      if (onErr) onErr(msg)
      else loadErrors.value.push(`${label}: ${msg}`)
      return []
    })

  try {
    const [messageRows, quoteRows, teamRows, realisationRows, userRows] = await Promise.all([
      safe(listMessages(), 'messages'),
      safe(listQuotes(), 'quotes'),
      safe(getTeamAll(), 'team'),
      safe(getRealisationsAll(), 'realisations'),
      safe(listUsers(), 'users', (msg) => {
        usersLoadError.value = msg
      }),
      loadAll().catch(() => null),
    ])
    messages.value = messageRows
    quotes.value = quoteRows
    teamCount.value = teamRows.length
    realisationCount.value = realisationRows.length
    users.value = userRows
  } catch (err) {
    loadErrors.value.push(err?.message || String(err))
  } finally {
    loading.value = false
  }
}

onMounted(fetchAll)
</script>

<template>
  <div>
    <div class="admin__topbar">
      <div>
        <h1 class="admin__title">{{ t('admin.dashboardTitle') }}</h1>
        <p class="admin__sub">{{ t('admin.dashboardSub') }}</p>
      </div>
      <button class="btn btn--outline btn--sm" type="button" :disabled="loading" @click="fetchAll">
        {{ t('common.refresh') }}
      </button>
    </div>

    <div v-if="loadErrors.length" class="alert alert--error mb" role="alert">
      {{ t('admin.loadError', { error: loadErrors.join(' · ') }) }}
    </div>

    <div class="stats stats--dashboard">
      <RouterLink v-for="stat in stats" :key="stat.label" :to="stat.to" class="stat stat--link">
        <span class="stat__icon" aria-hidden="true">{{ stat.icon }}</span>
        <span class="stat__value">{{ loading ? '…' : stat.value }}</span>
        <span class="stat__label">{{ stat.label }}</span>
      </RouterLink>
    </div>

    <div class="admin-columns admin-columns--equal">
      <div class="panel">
        <div class="panel__head">
          <h3>{{ t('admin.recentUsers') }}</h3>
          <RouterLink :to="{ name: 'admin-utilisateurs' }" class="small">
            {{ t('admin.seeAll') }}
          </RouterLink>
        </div>

        <div v-if="loading" class="empty">{{ t('common.loading') }}</div>
        <div v-else-if="usersLoadError" class="panel__body">
          <p class="small muted">{{ t('admin.usersSchemaHint') }}</p>
        </div>
        <div v-else-if="!users.length" class="empty">{{ t('admin.emptyUsers') }}</div>
        <ul v-else class="admin-list">
          <li v-for="u in users.slice(0, 5)" :key="u.id">
            <div class="user-cell">
              <span
                class="user-avatar"
                :class="u.is_admin || u.role === 'admin' ? 'user-avatar--admin' : 'user-avatar--user'"
                aria-hidden="true"
              >
                {{ userInitials(u) }}
              </span>
              <div>
                <strong>{{ u.full_name?.trim() || t('admin.unnamedUser') }}</strong>
                <span class="small muted">{{ u.email || '—' }}</span>
              </div>
            </div>
            <div class="row">
              <span
                class="badge"
                :class="u.is_admin || u.role === 'admin' ? 'badge--gold' : 'badge--muted'"
              >
                {{ u.is_admin || u.role === 'admin' ? t('admin.roleAdmin') : t('admin.roleUser') }}
              </span>
              <span class="small muted">{{ formatDate(u.created_at, false) }}</span>
            </div>
          </li>
        </ul>
      </div>

      <div class="panel">
        <div class="panel__head">
          <h3>{{ t('admin.userBreakdown') }}</h3>
          <RouterLink :to="{ name: 'admin-utilisateurs' }" class="small">
            {{ t('admin.seeAll') }}
          </RouterLink>
        </div>

        <div class="panel__body">
          <div v-if="loading" class="empty">{{ t('common.loading') }}</div>
          <div v-else-if="usersLoadError" class="small muted">{{ t('admin.usersSchemaHint') }}</div>
          <div v-else-if="!users.length" class="empty">{{ t('admin.emptyUsers') }}</div>
          <ul v-else class="breakdown">
            <li v-for="row in userBreakdown" :key="row.key">
              <div class="breakdown__head">
                <span class="badge" :class="`badge--${row.tone}`">{{ row.label }}</span>
                <strong>{{ row.count }}</strong>
              </div>
              <div class="breakdown__bar">
                <span
                  class="breakdown__fill"
                  :class="`breakdown__fill--${row.tone}`"
                  :style="{ width: `${row.percent}%` }"
                />
              </div>
            </li>
          </ul>
        </div>
      </div>
    </div>

    <div class="admin-columns admin-columns--equal">
      <div class="panel">
        <div class="panel__head">
          <h3>{{ t('admin.recentQuotes') }}</h3>
          <RouterLink :to="{ name: 'admin-devis' }" class="small">
            {{ t('admin.dashboardCta') }}
          </RouterLink>
        </div>

        <div v-if="loading" class="empty">{{ t('common.loading') }}</div>
        <div v-else-if="!quotes.length" class="empty">{{ t('admin.emptyQuotes') }}</div>
        <ul v-else class="admin-list">
          <li v-for="quote in quotes.slice(0, 5)" :key="quote.id">
            <div>
              <strong>{{ quote.name }}</strong>
              <span class="small muted">{{ quote.service }}</span>
            </div>
            <div class="row">
              <span class="badge" :class="`badge--${statusTone(quote.status)}`">
                {{ statusLabel('quote', quote.status) }}
              </span>
              <span class="small muted">{{ formatDate(quote.created_at, false) }}</span>
            </div>
          </li>
        </ul>
      </div>

      <div class="panel">
        <div class="panel__head">
          <h3>{{ t('admin.recentMessages') }}</h3>
          <RouterLink :to="{ name: 'admin-messages' }" class="small">
            {{ t('admin.seeAll') }}
          </RouterLink>
        </div>

        <div v-if="loading" class="empty">{{ t('common.loading') }}</div>
        <div v-else-if="!messages.length" class="empty">{{ t('admin.emptyMessages') }}</div>
        <ul v-else class="admin-list">
          <li v-for="message in messages.slice(0, 5)" :key="message.id">
            <div>
              <strong>{{ message.name }}</strong>
              <span class="small muted">{{ message.subject || message.phone || message.email }}</span>
            </div>
            <div class="row">
              <span class="badge" :class="`badge--${statusTone(message.status)}`">
                {{ statusLabel('message', message.status) }}
              </span>
              <span class="small muted">{{ formatDate(message.created_at, false) }}</span>
            </div>
          </li>
        </ul>
      </div>
    </div>

    <div class="admin-columns admin-columns--compact">
      <div class="panel">
        <div class="panel__head">
          <h3>{{ t('admin.messageBreakdown') }}</h3>
          <RouterLink :to="{ name: 'admin-messages' }" class="small">
            {{ t('admin.seeAll') }}
          </RouterLink>
        </div>

        <div class="panel__body">
          <div v-if="loading" class="empty">{{ t('common.loading') }}</div>
          <div v-else-if="!messages.length" class="empty">{{ t('admin.emptyMessages') }}</div>
          <ul v-else class="breakdown">
            <li v-for="row in messageBreakdown" :key="row.key">
              <div class="breakdown__head">
                <span class="badge" :class="`badge--${row.tone}`">{{ row.label }}</span>
                <strong>{{ row.count }}</strong>
              </div>
              <div class="breakdown__bar">
                <span
                  class="breakdown__fill"
                  :class="`breakdown__fill--${row.tone}`"
                  :style="{ width: `${row.percent}%` }"
                />
              </div>
            </li>
          </ul>
        </div>
      </div>

      <div class="panel">
        <div class="panel__head">
          <h3>{{ t('admin.quoteBreakdown') }}</h3>
          <RouterLink :to="{ name: 'admin-devis' }" class="small">
            {{ t('admin.seeAll') }}
          </RouterLink>
        </div>

        <div class="panel__body">
          <div v-if="loading" class="empty">{{ t('common.loading') }}</div>
          <div v-else-if="!quotes.length" class="empty">{{ t('admin.emptyQuotes') }}</div>
          <ul v-else class="breakdown">
            <li v-for="row in quoteBreakdown" :key="row.key">
              <div class="breakdown__head">
                <span class="badge" :class="`badge--${row.tone}`">{{ row.label }}</span>
                <strong>{{ row.count }}</strong>
              </div>
              <div class="breakdown__bar">
                <span
                  class="breakdown__fill"
                  :class="`breakdown__fill--${row.tone}`"
                  :style="{ width: `${row.percent}%` }"
                />
              </div>
            </li>
          </ul>
        </div>
      </div>
    </div>
  </div>
</template>
