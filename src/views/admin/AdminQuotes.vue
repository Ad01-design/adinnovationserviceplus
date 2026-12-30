<script setup>
import { computed, onMounted, ref } from 'vue'
import ModalDialog from '@/components/ModalDialog.vue'
import { deleteQuote, listQuotes, setQuoteStatus } from '@/lib/api'
import { useToast } from '@/composables/useToast'
import { quoteStatusKeys, useI18n } from '@/i18n'
import { formatDate, statusTone, telLink, whatsappLink } from '@/lib/utils'

const { success, error } = useToast()
const { t, statusLabel } = useI18n()

const quotes = ref([])
const loading = ref(true)
const filter = ref('tous')
const search = ref('')
const selected = ref(null)

const filtered = computed(() => {
  const term = search.value.trim().toLowerCase()
  return quotes.value.filter((q) => {
    if (filter.value !== 'tous' && q.status !== filter.value) return false
    if (!term) return true
    return `${q.name || ''} ${q.phone || ''} ${q.email || ''} ${q.service || ''} ${q.city || ''}`
      .toLowerCase()
      .includes(term)
  })
})

const counts = computed(() => {
  const result = { tous: quotes.value.length }
  quoteStatusKeys.forEach((key) => {
    result[key] = quotes.value.filter((q) => q.status === key).length
  })
  return result
})

async function load() {
  loading.value = true
  try {
    quotes.value = await listQuotes()
  } catch (err) {
    error(err.message)
  } finally {
    loading.value = false
  }
}

async function changeStatus(quote, status) {
  try {
    const updated = await setQuoteStatus(quote.id, status)
    const index = quotes.value.findIndex((q) => q.id === quote.id)
    if (index !== -1) quotes.value[index] = updated || { ...quote, status }
    if (selected.value?.id === quote.id) selected.value = quotes.value[index]
    success(t('admin.toastStatus'))
  } catch (err) {
    error(err.message)
  }
}

async function remove(quote) {
  if (!window.confirm(t('admin.quoteConfirm', { name: quote.name }))) return
  try {
    await deleteQuote(quote.id)
    quotes.value = quotes.value.filter((q) => q.id !== quote.id)
    if (selected.value?.id === quote.id) selected.value = null
    success(t('admin.toastQuoteDeleted'))
  } catch (err) {
    error(err.message)
  }
}

function waLink(quote) {
  return whatsappLink(
    quote.phone,
    t('admin.quoteWaMessage', { name: quote.name, service: quote.service }),
  )
}

onMounted(load)
</script>

<template>
  <div>
    <div class="admin__topbar">
      <div>
        <h1 class="admin__title">{{ t('admin.quotesTitle') }}</h1>
        <p class="admin__sub">{{ t('admin.quotesSub', { count: quotes.length }) }}</p>
      </div>
      <div class="row">
        <input
          v-model="search"
          class="input admin-search"
          type="search"
          :placeholder="t('common.search')"
        />
        <button class="btn btn--outline btn--sm" type="button" :disabled="loading" @click="load">
          {{ t('common.refresh') }}
        </button>
      </div>
    </div>

    <div class="filter-bar">
      <button
        class="chip"
        :class="{ 'is-active': filter === 'tous' }"
        type="button"
        @click="filter = 'tous'"
      >
        {{ t('common.all') }} ({{ counts.tous }})
      </button>
      <button
        v-for="key in quoteStatusKeys"
        :key="key"
        class="chip"
        :class="{ 'is-active': filter === key }"
        type="button"
        @click="filter = key"
      >
        {{ statusLabel('quote', key) }} ({{ counts[key] }})
      </button>
    </div>

    <div class="panel">
      <div v-if="loading" class="empty">{{ t('admin.quotesLoading') }}</div>
      <div v-else-if="!filtered.length" class="empty">{{ t('admin.quotesEmptyFilter') }}</div>

      <div v-else class="table-wrap">
        <table class="data">
          <thead>
            <tr>
              <th>{{ t('admin.thReceived') }}</th>
              <th>{{ t('admin.thClient') }}</th>
              <th>{{ t('admin.thContact') }}</th>
              <th>{{ t('admin.thService') }}</th>
              <th>{{ t('admin.thStatus') }}</th>
              <th>{{ t('admin.thActions') }}</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="quote in filtered" :key="quote.id">
              <td class="small">{{ formatDate(quote.created_at) }}</td>
              <td>
                <strong>{{ quote.name }}</strong>
                <div v-if="quote.city" class="small muted">{{ quote.city }}</div>
              </td>
              <td class="small">
                <div v-if="quote.phone">
                  <a :href="telLink(quote.phone)">{{ quote.phone }}</a>
                </div>
                <div v-if="quote.email" class="muted">{{ quote.email }}</div>
              </td>
              <td>
                <span class="badge">{{ quote.service }}</span>
                <div v-if="quote.budget" class="small muted">{{ quote.budget }}</div>
              </td>
              <td>
                <select
                  class="select"
                  :value="quote.status"
                  @change="changeStatus(quote, $event.target.value)"
                >
                  <option v-for="key in quoteStatusKeys" :key="key" :value="key">
                    {{ statusLabel('quote', key) }}
                  </option>
                </select>
              </td>
              <td>
                <div class="cell-actions">
                  <button class="icon-btn" type="button" @click="selected = quote">
                    {{ t('common.details') }}
                  </button>
                  <a v-if="quote.phone" class="icon-btn" :href="waLink(quote)" target="_blank" rel="noopener">
                    WhatsApp
                  </a>
                  <button class="icon-btn icon-btn--danger" type="button" @click="remove(quote)">
                    {{ t('common.delete') }}
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <ModalDialog
      :open="Boolean(selected)"
      :title="selected ? t('admin.quoteModalTitle', { name: selected.name }) : ''"
      @close="selected = null"
    >
      <div v-if="selected" class="stack">
        <div class="row">
          <span class="badge" :class="`badge--${statusTone(selected.status)}`">
            {{ statusLabel('quote', selected.status) }}
          </span>
          <span class="small muted">{{ formatDate(selected.created_at) }}</span>
        </div>
        <p><strong>{{ t('admin.labelService') }}</strong> {{ selected.service }}</p>
        <p>
          <strong>{{ t('admin.labelPhone') }}</strong>
          <a v-if="selected.phone" :href="telLink(selected.phone)">{{ selected.phone }}</a>
          <span v-else>—</span>
        </p>
        <p>
          <strong>{{ t('admin.labelEmail') }}</strong>
          <a v-if="selected.email" :href="`mailto:${selected.email}`">{{ selected.email }}</a>
          <span v-else>—</span>
        </p>
        <p><strong>{{ t('admin.labelCity') }}</strong> {{ selected.city || '—' }}</p>
        <p><strong>{{ t('admin.labelBudget') }}</strong> {{ selected.budget || '—' }}</p>
        <p>
          <strong>{{ t('admin.labelDeadline') }}</strong>
          {{ selected.deadline ? formatDate(selected.deadline, false) : '—' }}
        </p>
        <div v-if="selected.details">
          <strong>{{ t('admin.labelProject') }}</strong>
          <p class="message-body">{{ selected.details }}</p>
        </div>
      </div>

      <template #footer>
        <a v-if="selected?.phone" class="btn btn--dark btn--sm" :href="waLink(selected)" target="_blank" rel="noopener">
          WhatsApp
        </a>
        <a v-if="selected?.email" class="btn btn--outline btn--sm" :href="`mailto:${selected.email}`">
          {{ t('admin.replyEmail') }}
        </a>
        <button class="btn btn--outline btn--sm" type="button" @click="selected = null">
          {{ t('common.close') }}
        </button>
      </template>
    </ModalDialog>
  </div>
</template>
