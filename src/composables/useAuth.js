import { computed, ref } from 'vue'
import * as api from '@/lib/api'

const session = ref(null)
const ready = ref(false)
const isAdmin = ref(false)
let initPromise = null
let authSub = null

export function useAuth() {
  const isAuthenticated = computed(() => Boolean(session.value))
  const user = computed(() => session.value?.user ?? null)

  async function loadAdmin() {
    try {
      isAdmin.value = session.value ? await api.isAdmin() : false
    } catch (err) {
      console.error('[auth] admin check', err)
      isAdmin.value = false
    }
    return isAdmin.value
  }

  async function init() {
    if (ready.value) return session.value
    if (!initPromise) {
      initPromise = (async () => {
        try {
          session.value = await api.getSession()
          if (!authSub) {
            authSub = api.onAuthStateChange((next) => {
              session.value = next
              loadAdmin()
            })
          }
          await loadAdmin()
        } catch (err) {
          console.error('[auth] init', err)
          session.value = null
          isAdmin.value = false
        } finally {
          ready.value = true
        }
        return session.value
      })()
    }
    return initPromise
  }

  async function login(email, password) {
    session.value = await api.signIn(email, password)
    const admin = await loadAdmin()
    ready.value = true
    return { session: session.value, isAdmin: admin }
  }

  async function register(fullName, email, password) {
    const result = await api.signUp(fullName, email, password)
    // Si la confirmation par e-mail est activée, il n'y a pas encore de session.
    if (result?.session) {
      session.value = result.session
      ready.value = true
      await loadAdmin()
    }
    return result
  }

  async function logout() {
    await api.signOut()
    session.value = null
    isAdmin.value = false
  }

  return { session, user, ready, isAuthenticated, isAdmin, init, loadAdmin, login, register, logout }
}
