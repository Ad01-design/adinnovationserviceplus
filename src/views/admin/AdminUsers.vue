<script setup>
import { computed, onMounted, ref } from 'vue'
import ModalDialog from '@/components/ModalDialog.vue'
import { listUsers, setUserAdmin } from '@/lib/api'
import { useAuth } from '@/composables/useAuth'
import { useToast } from '@/composables/useToast'
import { useI18n } from '@/i18n'
import { formatDate } from '@/lib/utils'

const { user: currentUser } = useAuth()
const { success, error } = useToast()
const { t } = useI18n()

const users = ref([])
const loading = ref(true)
const loadError = ref('')
const filter = ref('all') // 'all' | 'admin' | 'user'
const search = ref('')
const selected = ref(null)
const updatingId = ref(null)

const adminCount = computed(() => users.value.filter((u) => u.is_admin || u.role === 'admin').length)
const simpleUserCount = computed(() => users.value.length - adminCount.value)

const filtered = computed(() => {
  const term = search.value.trim().toLowerCase()
  return users.value.filter((u) => {
    const isAdminUser = Boolean(u.is_admin || u.role === 'admin')
    if (filter.value === 'admin' && !isAdminUser) return false
    if (filter.value === 'user' && isAdminUser) return false
    if (!term) return true
    return `${u.full_name || ''} ${u.email || ''}`.toLowerCase().includes(term)
  })
})

function isSelf(u) {
  return Boolean(currentUser.value?.id && u.id === currentUser.value.id)
}

function isAdminUser(u) {
  return Boolean(u.is_admin || u.role === 'admin')
}

function initials(u) {
  const source = (u.full_name || u.email || '?').trim()
  const parts = source.split(/\s+/).filter(Boolean)
  if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase()
  return source.slice(0, 2).toUpperCase()
}

function displayName(u) {
  return u.full_name?.trim() || t('admin.unnamedUser')
}

async function load() {
  loading.value = true
  loadError.value = ''
  try {
    users.value = await listUsers()
  } catch (err) {
    loadError.value = err.message || 'Error'
    users.value = []
  } finally {
    loading.value = false
  }
}

async function toggleAdmin(u) {
  const currentlyAdmin = isAdminUser(u)
  const makeAdmin = !currentlyAdmin

  if (isSelf(u) && !makeAdmin) {
    error(t('admin.cannotSelfDemote'))
    return
  }

  const label = u.full_name?.trim() || u.email
  const confirmMsg = makeAdmin
    ? t('admin.confirmMakeAdmin', { name: label })
    : t('admin.confirmRemoveAdmin', { name: label })

  if (!window.confirm(confirmMsg)) return

  updatingId.value = u.id
  try {
    await setUserAdmin(u.id, makeAdmin)
    const idx = users.value.findIndex((row) => row.id === u.id)
    if (idx !== -1) {
      users.value[idx] = {
        ...users.value[idx],
        is_admin: makeAdmin,
        role: makeAdmin ? 'admin' : 'user',
      }
      if (selected.value?.id === u.id) selected.value = users.value[idx]
    }
    success(t('admin.toastRoleUpdated'))
  } catch (err) {
    error(err.message)
  } finally {
    updatingId.value = null
  }
}

onMounted(load)
</script>

<template>
  <div>
    <div class="admin__topbar">
      <div>
        <h1 class="admin__title">{{ t('admin.usersTitle') }}</h1>
        <p class="admin__sub">
          {{
            t('admin.usersSub', {
              total: users.length,
              admins: adminCount,
              users: simpleUserCount,
            })
          }}
        </p>
      </div>
      <div class="row">
        <input
          v-model="search"
          class="input admin-search"
          type="search"
          :placeholder="t('admin.usersSearch')"
        />
        <button class="btn btn--outline btn--sm" type="button" :disabled="loading" @click="load">
          {{ t('common.refresh') }}
        </button>
      </div>
    </div>

    <div v-if="loadError" class="panel">
      <div class="panel__body stack">
        <div class="alert alert--error" role="alert">
          {{ t('admin.loadError', { error: loadError }) }}
        </div>
        <p class="small muted">{{ t('admin.usersSchemaHint') }}</p>
      </div>
    </div>

    <template v-else>
      <div class="stats stats--compact">
        <div class="stat">
          <span class="stat__icon" aria-hidden="true">👥</span>
          <span class="stat__value">{{ loading ? '…' : users.length }}</span>
          <span class="stat__label">{{ t('admin.statUsers') }}</span>
        </div>
        <div class="stat">
          <span class="stat__icon" aria-hidden="true">🛡️</span>
          <span class="stat__value">{{ loading ? '…' : adminCount }}</span>
          <span class="stat__label">{{ t('admin.statAdmins') }}</span>
        </div>
        <div class="stat">
          <span class="stat__icon" aria-hidden="true">👤</span>
          <span class="stat__value">{{ loading ? '…' : simpleUserCount }}</span>
          <span class="stat__label">{{ t('admin.statSimpleUsers') }}</span>
        </div>
      </div>

      <div class="filter-bar">
        <button
          class="chip"
          :class="{ 'is-active': filter === 'all' }"
          type="button"
          @click="filter = 'all'"
        >
          {{ t('common.all') }} ({{ users.length }})
        </button>
        <button
          class="chip"
          :class="{ 'is-active': filter === 'admin' }"
          type="button"
          @click="filter = 'admin'"
        >
          {{ t('admin.roleAdmin') }} ({{ adminCount }})
        </button>
        <button
          class="chip"
          :class="{ 'is-active': filter === 'user' }"
          type="button"
          @click="filter = 'user'"
        >
          {{ t('admin.roleUser') }} ({{ simpleUserCount }})
        </button>
      </div>

      <div class="panel">
        <div v-if="loading" class="empty">{{ t('admin.usersLoading') }}</div>
        <div v-else-if="!filtered.length" class="empty">{{ t('admin.usersEmptyFilter') }}</div>

        <div v-else class="table-wrap">
          <table class="data">
            <thead>
              <tr>
                <th>{{ t('admin.thUser') }}</th>
                <th>{{ t('admin.thRoleStatus') }}</th>
                <th>{{ t('admin.thEmailStatus') }}</th>
                <th>{{ t('admin.thJoined') }}</th>
                <th>{{ t('admin.thLastSignIn') }}</th>
                <th>{{ t('admin.thActions') }}</th>
              </tr>
            </thead>
            <tbody>
              <tr v-for="u in filtered" :key="u.id">
                <td>
                  <div class="user-cell">
                    <span
                      class="user-avatar"
                      :class="isAdminUser(u) ? 'user-avatar--admin' : 'user-avatar--user'"
                      aria-hidden="true"
                    >
                      {{ initials(u) }}
                    </span>
                    <div>
                      <strong class="user-cell__name">
                        {{ displayName(u) }}
                        <span v-if="isSelf(u)" class="badge badge--info">{{ t('admin.youBadge') }}</span>
                      </strong>
                      <div class="small muted">{{ u.email || '—' }}</div>
                    </div>
                  </div>
                </td>
                <td>
                  <span
                    class="badge"
                    :class="isAdminUser(u) ? 'badge--gold' : 'badge--muted'"
                  >
                    {{ isAdminUser(u) ? t('admin.roleAdmin') : t('admin.roleUser') }}
                  </span>
                </td>
                <td>
                  <span
                    class="badge"
                    :class="u.email_confirmed_at ? 'badge--success' : 'badge--warning'"
                  >
                    {{ u.email_confirmed_at ? t('admin.emailConfirmed') : t('admin.emailPending') }}
                  </span>
                </td>
                <td class="small">{{ formatDate(u.created_at, false) }}</td>
                <td class="small">
                  {{ u.last_sign_in_at ? formatDate(u.last_sign_in_at) : t('admin.neverSignedIn') }}
                </td>
                <td>
                  <div class="cell-actions">
                    <button class="icon-btn" type="button" @click="selected = u">
                      {{ t('common.details') }}
                    </button>
                    <button
                      v-if="!isSelf(u)"
                      class="icon-btn"
                      :class="{ 'icon-btn--danger': isAdminUser(u) }"
                      type="button"
                      :disabled="updatingId === u.id"
                      @click="toggleAdmin(u)"
                    >
                      {{
                        updatingId === u.id
                          ? '…'
                          : isAdminUser(u)
                            ? t('admin.removeAdmin')
                            : t('admin.makeAdmin')
                      }}
                    </button>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
    </template>

    <ModalDialog
      :open="Boolean(selected)"
      :title="selected ? t('admin.userModalTitle', { name: displayName(selected) }) : ''"
      @close="selected = null"
    >
      <div v-if="selected" class="stack">
        <div class="user-cell">
          <span
            class="user-avatar user-avatar--lg"
            :class="isAdminUser(selected) ? 'user-avatar--admin' : 'user-avatar--user'"
            aria-hidden="true"
          >
            {{ initials(selected) }}
          </span>
          <div>
            <strong>{{ displayName(selected) }}</strong>
            <div class="small muted">{{ selected.email || '—' }}</div>
          </div>
        </div>

        <div class="row">
          <span
            class="badge"
            :class="isAdminUser(selected) ? 'badge--gold' : 'badge--muted'"
          >
            {{ isAdminUser(selected) ? t('admin.roleAdmin') : t('admin.roleUser') }}
          </span>
          <span
            class="badge"
            :class="selected.email_confirmed_at ? 'badge--success' : 'badge--warning'"
          >
            {{ selected.email_confirmed_at ? t('admin.emailConfirmed') : t('admin.emailPending') }}
          </span>
          <span v-if="isSelf(selected)" class="badge badge--info">{{ t('admin.youBadge') }}</span>
        </div>

        <p><strong>{{ t('admin.labelEmail') }}</strong> {{ selected.email || '—' }}</p>
        <p><strong>{{ t('admin.labelJoined') }}</strong> {{ formatDate(selected.created_at) }}</p>
        <p>
          <strong>{{ t('admin.labelLastSignIn') }}</strong>
          {{ selected.last_sign_in_at ? formatDate(selected.last_sign_in_at) : t('admin.neverSignedIn') }}
        </p>
        <p>
          <strong>{{ t('admin.labelEmailVerified') }}</strong>
          {{ selected.email_confirmed_at ? formatDate(selected.email_confirmed_at) : t('admin.emailPending') }}
        </p>
        <p class="small muted">
          <strong>{{ t('admin.labelUserId') }}</strong> <code>{{ selected.id }}</code>
        </p>
      </div>

      <template #footer>
        <a
          v-if="selected?.email"
          class="btn btn--outline btn--sm"
          :href="`mailto:${selected.email}`"
        >
          {{ t('admin.replyEmail') }}
        </a>
        <button
          v-if="selected && !isSelf(selected)"
          class="btn btn--sm"
          :class="isAdminUser(selected) ? 'btn--danger' : 'btn--primary'"
          type="button"
          :disabled="updatingId === selected.id"
          @click="toggleAdmin(selected)"
        >
          {{ isAdminUser(selected) ? t('admin.removeAdmin') : t('admin.makeAdmin') }}
        </button>
        <button class="btn btn--outline btn--sm" type="button" @click="selected = null">
          {{ t('common.close') }}
        </button>
      </template>
    </ModalDialog>
  </div>
</template>
