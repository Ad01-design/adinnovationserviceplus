<script setup>
import { onMounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useAuth } from '@/composables/useAuth'
import { useSettings } from '@/composables/useSettings'
import { useToast } from '@/composables/useToast'
import { useI18n } from '@/i18n'

const route = useRoute()
const router = useRouter()
const { login, init, isAuthenticated, isAdmin } = useAuth()
const { settings, load } = useSettings()
const { success, error, info } = useToast()
const { t } = useI18n()

const form = reactive({ email: '', password: '' })
const loading = ref(false)
const showPassword = ref(false)

const redirectTarget = () => {
  const q = route.query.redirect
  return typeof q === 'string' && q.startsWith('/') ? q : '/admin'
}

async function submit() {
  if (!form.email.trim() || !form.password) {
    error(t('login.requiresAuth'))
    return
  }
  loading.value = true
  try {
    const result = await login(form.email.trim(), form.password)
    if (result.isAdmin) {
      success(t('login.ok'))
      router.replace(redirectTarget())
    } else if (route.query.redirect) {
      info(t('login.notAdmin'))
      router.replace('/')
    } else {
      success(t('login.ok'))
      router.replace('/')
    }
  } catch (err) {
    const msg = err?.message || ''
    if (/invalid login credentials/i.test(msg)) {
      error(t('login.badCredentials'))
    } else if (/email not confirmed/i.test(msg)) {
      error(t('login.emailNotConfirmed'))
    } else {
      error(msg)
    }
  } finally {
    loading.value = false
  }
}

onMounted(async () => {
  load()
  await init()
  if (isAuthenticated.value && isAdmin.value) {
    router.replace(redirectTarget())
  }
})
</script>

<template>
  <div class="auth">
    <div class="auth__card">
      <RouterLink to="/" class="auth__close" :aria-label="t('login.back')">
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

      <h1 class="auth__title">{{ t('login.title') }}</h1>

      <form class="form" novalidate @submit.prevent="submit">
        <div class="field">
          <label class="sr-only" for="l-email">{{ t('login.email') }}</label>
          <input
            id="l-email"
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
          <label class="sr-only" for="l-password">{{ t('login.password') }}</label>
          <div class="auth__password">
            <input
              id="l-password"
              v-model="form.password"
              class="input auth__input"
              :type="showPassword ? 'text' : 'password'"
              autocomplete="current-password"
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
                  <path d="M2.6 12S6.2 5.6 12 5.6 21.4 12 21.4 12 17.8 18.4 12 18.4 2.6 12 2.6 12Z" />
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
                  <path d="M9.9 9.9a3.2 3.2 0 0 0 4.4 4.4" />
                  <path d="m3.6 3.6 16.8 16.8" />
                </g>
              </svg>
            </button>
          </div>
        </div>

        <button class="btn btn--block auth__submit" type="submit" :disabled="loading">
          <span v-if="loading" class="spinner" aria-hidden="true" />
          {{ loading ? t('login.submitting') : t('login.submit') }}
        </button>
      </form>

      <a class="auth__forgot" :href="`mailto:${settings.email}`">{{ t('login.forgot') }}</a>

      <p class="auth__alt">
        <span>{{ t('login.noAccount') }}</span>
        <RouterLink to="/inscription">{{ t('login.signUp') }}</RouterLink>
      </p>
    </div>
  </div>
</template>
