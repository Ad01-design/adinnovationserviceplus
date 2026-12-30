<script setup>
import { onMounted, reactive, ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuth } from '@/composables/useAuth'
import { useToast } from '@/composables/useToast'
import { useI18n } from '@/i18n'

const router = useRouter()
const { register, init, isAuthenticated, isAdmin } = useAuth()
const { success, error, info } = useToast()
const { t } = useI18n()

const form = reactive({ fullName: '', email: '', password: '' })
const loading = ref(false)
const showPassword = ref(false)
const status = ref('') // '' | 'created' | 'confirm' | 'error'
const message = ref('')

function fail(text) {
  status.value = 'error'
  message.value = text
  error(text)
}

async function submit() {
  status.value = ''
  message.value = ''

  if (!form.fullName.trim()) {
    fail(t('signup.errFullName'))
    return
  }
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(form.email.trim())) {
    fail(t('signup.errEmail'))
    return
  }
  if (form.password.length < 6) {
    fail(t('signup.errPassword'))
    return
  }

  loading.value = true
  try {
    const result = await register(form.fullName.trim(), form.email.trim(), form.password)

    if (result?.user && result?.session) {
      status.value = 'created'
      message.value = t('signup.created')
      success(message.value)
    } else if (result?.user) {
      status.value = 'confirm'
      message.value = t('signup.createdConfirm')
      info(message.value)
    } else {
      fail(t('signup.notCreated', { error: t('signup.noUser') }))
    }
  } catch (err) {
    fail(t('signup.notCreated', { error: err.message }))
  } finally {
    loading.value = false
  }
}

onMounted(async () => {
  await init()
  if (isAuthenticated.value) router.replace(isAdmin.value ? '/admin' : '/')
})
</script>

<template>
  <div class="auth">
    <div class="auth__card">
      <RouterLink to="/" class="auth__close" :aria-label="t('common.close')">
        <svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true">
          <path
            d="M6.5 6.5 17.5 17.5M17.5 6.5 6.5 17.5"
            fill="none"
            stroke="currentColor"
            stroke-width="2.6"
            stroke-linecap="round"
          />
        </svg>
      </RouterLink>

      <h1 class="auth__title">{{ t('signup.title') }}</h1>
      <p class="auth__sub">{{ t('signup.subtitle') }}</p>

      <div v-if="status === 'created' || status === 'confirm'" class="stack" role="status">
        <div
          class="alert"
          :class="status === 'created' ? 'alert--success' : 'alert--info'"
        >
          {{ message }}
        </div>
        <div class="row center-row">
          <RouterLink v-if="isAdmin" to="/admin" class="btn btn--primary btn--sm">
            {{ t('admin.navDashboard') }}
          </RouterLink>
          <RouterLink to="/" class="btn btn--dark btn--sm">{{ t('common.viewSite') }}</RouterLink>
          <RouterLink v-if="status === 'confirm'" to="/connexion" class="btn btn--outline btn--sm">
            {{ t('login.submit') }}
          </RouterLink>
        </div>
      </div>

      <form v-else class="form" novalidate @submit.prevent="submit">
        <div v-if="status === 'error'" class="alert alert--error" role="alert">
          {{ message }}
        </div>

        <div class="field">
          <label class="sr-only" for="s-name">{{ t('signup.fullName') }}</label>
          <input
            id="s-name"
            v-model="form.fullName"
            class="input auth__input auth__input--plain"
            type="text"
            autocomplete="name"
            :placeholder="t('signup.fullName')"
          />
        </div>

        <div class="field">
          <label class="sr-only" for="s-email">{{ t('login.email') }}</label>
          <input
            id="s-email"
            v-model="form.email"
            class="input auth__input"
            type="email"
            inputmode="email"
            autocomplete="email"
            autocapitalize="none"
            autocorrect="off"
            spellcheck="false"
            :placeholder="t('login.email')"
          />
        </div>

        <div class="field">
          <label class="sr-only" for="s-password">{{ t('login.password') }}</label>
          <div class="auth__password">
            <input
              id="s-password"
              v-model="form.password"
              class="input auth__input"
              :type="showPassword ? 'text' : 'password'"
              autocomplete="new-password"
              autocapitalize="none"
              autocorrect="off"
              spellcheck="false"
              :placeholder="t('login.password')"
            />
            <button
              type="button"
              class="auth__eye"
              :aria-label="t('login.password')"
              :aria-pressed="showPassword"
              @click="showPassword = !showPassword"
            >
              <svg v-if="showPassword" viewBox="0 0 24 24" width="20" height="20" aria-hidden="true">
                <g
                  fill="none"
                  stroke="currentColor"
                  stroke-width="2"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                >
                  <path d="M2.6 12S6.2 5.6 12 5.6 21.4 12 21.4 12 17.8 18.4 12 18.4 2.6 12Z" />
                  <circle cx="12" cy="12" r="3.2" />
                </g>
              </svg>
              <svg v-else viewBox="0 0 24 24" width="20" height="20" aria-hidden="true">
                <g
                  fill="none"
                  stroke="currentColor"
                  stroke-width="2"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                >
                  <path
                    d="M10.2 5.9A11.2 11.2 0 0 1 12 5.6c5.8 0 9.4 6.4 9.4 6.4a17.4 17.4 0 0 1-3.3 4"
                  />
                  <path d="M6.6 7.3A17.4 17.4 0 0 0 2.6 12s3.6 6.4 9.4 6.4a11.2 11.2 0 0 0 3.5-.6" />
                  <path d="m9.9 9.9a3.2 3.2 0 0 0 4.4 4.4" />
                </g>
              </svg>
            </button>
          </div>
        </div>

        <button class="btn btn--block auth__submit" type="submit" :disabled="loading">
          <span v-if="loading" class="spinner" aria-hidden="true" />
          {{ loading ? t('signup.submitting') : t('signup.submit') }}
        </button>
      </form>

      <p class="auth__alt">
        <span>{{ t('signup.hasAccount') }}</span>
        <RouterLink to="/connexion">{{ t('login.submit') }}</RouterLink>
      </p>
    </div>
  </div>
</template>
