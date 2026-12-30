/**
 * Installation (PWA) + état de connexion.
 *
 * - Enregistre le service worker après le chargement, pour ne pas concurrencer
 *   les ressources critiques sur une connexion lente.
 * - Capture l'événement d'installation d'Android/Chrome pour proposer l'entrée
 *   « Télécharger » du menu de navigation.
 * - Sur iOS Safari cet événement n'existe pas : on affiche la marche à suivre.
 */
import { computed, ref } from 'vue'

export const online = ref(typeof navigator === 'undefined' ? true : navigator.onLine)
export const canInstall = ref(false)
export const installed = ref(false)

/**
 * Aperçu du menu d'installation pour le design : `?installCard=chrome`
 * (menu avec bouton d'installation) ou `?installCard=ios` (variante iOS).
 * Sans ces paramètres, l'option ne s'active que là où le navigateur l'autorise.
 */
export const previewIos = ref(false)

let deferredPrompt = null

export function initPwa() {
  if (typeof window === 'undefined') return

  const update = () => {
    online.value = navigator.onLine
  }
  window.addEventListener('online', update)
  window.addEventListener('offline', update)

  const mode = new URLSearchParams(window.location.search).get('installCard')
  if (mode === 'chrome') canInstall.value = true
  if (mode === 'ios') previewIos.value = true

  const standalone =
    window.matchMedia?.('(display-mode: standalone)').matches || window.navigator.standalone === true
  installed.value = Boolean(standalone)

  window.addEventListener('appinstalled', () => {
    installed.value = true
    canInstall.value = false
    deferredPrompt = null
  })

  window.addEventListener('beforeinstallprompt', (event) => {
    event.preventDefault()
    deferredPrompt = event
    canInstall.value = true
  })

  if (import.meta.env.PROD && 'serviceWorker' in navigator) {
    let refreshing = false
    const hadController = Boolean(navigator.serviceWorker.controller)

    navigator.serviceWorker.addEventListener('controllerchange', () => {
      // Reload once when a new deployment takes over (never on first visit).
      if (!hadController || refreshing) return
      refreshing = true
      window.location.reload()
    })

    window.addEventListener('load', () => {
      navigator.serviceWorker
        .register('/sw.js', { updateViaCache: 'none' })
        .then((registration) => {
          // If a new SW is already waiting, activate it right away.
          if (registration.waiting) {
            registration.waiting.postMessage('SKIP_WAITING')
          }

          registration.addEventListener('updatefound', () => {
            const installing = registration.installing
            if (!installing) return
            installing.addEventListener('statechange', () => {
              if (installing.state === 'installed' && navigator.serviceWorker.controller) {
                installing.postMessage('SKIP_WAITING')
              }
            })
          })

          // Re-check for new deployments whenever the user returns to the app.
          document.addEventListener('visibilitychange', () => {
            if (document.visibilityState === 'visible') {
              registration.update().catch(() => {})
            }
          })

          // Periodic check for long-running open tabs (every 30 minutes).
          setInterval(() => {
            registration.update().catch(() => {})
          }, 30 * 60 * 1000)
        })
        .catch(() => {
          /* navigateur non compatible : on ignore */
        })
    })
  }
}

export const isIosSafari = computed(() => {
  if (typeof navigator === 'undefined') return false
  if (previewIos.value) return !installed.value
  return (
    /iphone|ipad|ipod/i.test(navigator.userAgent) &&
    !window.MSStream &&
    !installed.value
  )
})

export async function promptInstall() {
  if (!deferredPrompt) return false
  const event = deferredPrompt
  deferredPrompt = null
  canInstall.value = false
  event.prompt()
  const { outcome } = await event.userChoice
  return outcome === 'accepted'
}
