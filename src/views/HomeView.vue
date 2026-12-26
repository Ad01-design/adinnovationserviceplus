<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import ServiceCard from '@/components/ServiceCard.vue'
import ServiceIcon from '@/components/ServiceIcon.vue'
import SectionHeading from '@/components/SectionHeading.vue'
import ContactSection from '@/components/ContactSection.vue'
import { useServices } from '@/composables/useServices'
import { useSettings } from '@/composables/useSettings'
import { useI18n } from '@/i18n'
import { whatsappLink } from '@/lib/utils'
import heroBg1 from '@/assets/hero-1.jpg'
import heroBg2 from '@/assets/hero-2.jpg'
import heroBg3 from '@/assets/hero-3.jpg'
import heroBg4 from '@/assets/hero-4.jpg'

const { displayed: services, loading, load } = useServices()
const { settings, load: loadSettings } = useSettings()
const { t } = useI18n()

/* Diaporama du bandeau : changement d'image toutes les 5 secondes. */
const HERO_BACKGROUNDS = [heroBg1, heroBg2, heroBg3, heroBg4]
const heroBgIndex = ref(0)
let heroTimer = null

function startHeroTimer() {
  if (heroTimer) clearInterval(heroTimer)
  heroTimer = setInterval(() => {
    heroBgIndex.value = (heroBgIndex.value + 1) % HERO_BACKGROUNDS.length
  }, 5500)
}

function goToHeroSlide(index) {
  heroBgIndex.value = index
  startHeroTimer()
}

/* Les métiers mis en avant dans le bandeau : icônes SVG alignées sur home.panelItems. */
const TRADE_ICON_NAMES = ['electrical', 'plumbing', 'tiling', 'solar', 'cctv']

const heroTrades = computed(() =>
  t('home.panelItems').map((label, index) => ({
    iconName: TRADE_ICON_NAMES[index] ?? 'tool',
    label,
  })),
)

/* Cartes de la section « Nos domaines » : services offerts uniquement. */
const HIGHLIGHTS_DATA = [
  { id: 'electrical', iconName: 'electrical', title: 'home.serviceElectrical', description: 'home.serviceElectricalDesc', category: 'home.categoryTechnical' },
  { id: 'plumbing', iconName: 'plumbing', title: 'home.servicePlumbing', description: 'home.servicePlumbingDesc', category: 'home.categoryTechnical' },
  { id: 'solar', iconName: 'solar', title: 'home.serviceSolar', description: 'home.serviceSolarDesc', category: 'home.categoryTechnical' },
  { id: 'cctv', iconName: 'cctv', title: 'home.serviceCCTV', description: 'home.serviceCCTVDesc', category: 'home.categoryTechnical' },
  { id: 'tiling', iconName: 'tiling', title: 'home.serviceTiling', description: 'home.serviceTilingDesc', category: 'home.categoryTechnical' },
]

const highlights = computed(() =>
  HIGHLIGHTS_DATA.map((item) => ({
    id: item.id,
    iconName: item.iconName,
    title: t(item.title),
    description: t(item.description),
    category: t(item.category),
  })),
)

/* Sur mobile, une seule carte service est visible jusqu'au clic sur « Voir plus ». */
const servicesExpanded = ref(false)

const team = ref([])
/* Index libre (peut dépasser la liste) : la liste est dupliquée pour boucler sans fin. */
const activeMember = ref(0)
const instant = ref(false)

/* Liste affichée trois fois : on évolue dans la copie du milieu, avec toujours
   une carte à gauche et une à droite pour le rendu « coverflow ». */
const loopMembers = computed(() => [...team.value, ...team.value, ...team.value])

const activeTeamDot = computed(() => {
  const n = team.value.length
  if (!n) return 0
  return ((activeMember.value % n) + n) % n
})

function prevMember() {
  const n = team.value.length
  if (!n) return
  restartTeamAutoplay()
  if (activeMember.value === n) {
    instant.value = true
    activeMember.value = 2 * n
    requestAnimationFrame(() => {
      requestAnimationFrame(() => {
        instant.value = false
        activeMember.value = 2 * n - 1
      })
    })
    return
  }
  activeMember.value -= 1
}

function nextMember() {
  if (!team.value.length) return
  activeMember.value += 1
  restartTeamAutoplay()
}

/* Défilement automatique : une carte toutes les 6 s. */
const TEAM_AUTOPLAY_MS = 6000
let teamTimer = null

function stopTeamAutoplay() {
  if (teamTimer) clearInterval(teamTimer)
  teamTimer = null
}

function startTeamAutoplay() {
  if (teamTimer || team.value.length < 2) return
  if (window.matchMedia?.('(prefers-reduced-motion: reduce)').matches) return
  teamTimer = setInterval(() => {
    if (!team.value.length) return
    activeMember.value += 1
  }, TEAM_AUTOPLAY_MS)
}

function restartTeamAutoplay() {
  if (!teamTimer) return
  stopTeamAutoplay()
  startTeamAutoplay()
}

function selectMember(i) {
  activeMember.value = i
  restartTeamAutoplay()
}

function goToTeamMember(dotIndex) {
  const n = team.value.length
  if (!n) return
  activeMember.value = n + dotIndex
  restartTeamAutoplay()
}

function onTrackTransitionEnd() {
  const n = team.value.length
  if (!n) return
  if (activeMember.value >= 2 * n || activeMember.value < n) {
    instant.value = true
    activeMember.value = ((activeMember.value % n) + n) % n + n
    requestAnimationFrame(() => requestAnimationFrame(() => (instant.value = false)))
  }
}

const visibleMembers = computed(() => {
  if (!team.value.length) return new Set()
  const a = activeMember.value
  return new Set([a - 1, a, a + 1])
})

const waLink = computed(() =>
  whatsappLink(
    settings.value.whatsapp || settings.value.phone1,
    t('devis.waMessage'),
  ),
)

onMounted(async () => {
  load()
  loadSettings()
  startHeroTimer()
  try {
    const { getTeam } = await import('@/lib/api')
    team.value = await getTeam()
    activeMember.value = team.value.length
    startTeamAutoplay()
  } catch (err) {
    console.error('[team]', err)
  }
})

onBeforeUnmount(() => {
  if (heroTimer) clearInterval(heroTimer)
  stopTeamAutoplay()
})
</script>

<template>
  <div>
    <section class="hero">
      <div class="hero__bg" aria-hidden="true">
        <img
          v-for="(bg, i) in HERO_BACKGROUNDS"
          :key="bg"
          :src="bg"
          alt=""
          :class="{ 'is-active': i === heroBgIndex }"
        />
      </div>
      <div class="container">
        <div class="hero__grid">
          <div class="hero__content">
            <span class="hero__pill">
              <span class="hero__pill-dot" aria-hidden="true" />
              {{ t('home.heroEyebrow') }}
            </span>
            <h1 class="hero__title">{{ settings.tagline }}</h1>
            <p class="hero__lead">{{ t('home.intro') }}</p>
            <div class="hero__actions">
              <a href="#services" class="btn btn--primary btn--lg">
                <span>{{ t('nav.services') }}</span>
                <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                  <path d="M5 12h14M13 6l6 6-6 6" />
                </svg>
              </a>
              <a :href="waLink" target="_blank" rel="noopener" class="btn btn--ghost btn--lg">
                <svg viewBox="0 0 24 24" width="19" height="19" fill="currentColor" aria-hidden="true">
                  <path d="M17.472 14.382c-.297-.149-1.758-.867-2.03-.967-.273-.099-.471-.148-.67.15-.197.297-.767.966-.94 1.164-.173.199-.347.223-.644.075-.297-.15-1.255-.463-2.39-1.475-.883-.788-1.48-1.761-1.653-2.059-.173-.297-.018-.458.13-.606.134-.133.298-.347.446-.52.149-.174.198-.298.298-.497.099-.198.05-.371-.025-.52-.075-.149-.669-1.612-.916-2.207-.242-.579-.487-.5-.669-.51-.173-.008-.371-.01-.57-.01-.198 0-.52.074-.792.372-.272.297-1.04 1.016-1.04 2.479 0 1.462 1.065 2.875 1.213 3.074.149.198 2.096 3.2 5.077 4.487.709.306 1.262.489 1.694.625.712.227 1.36.195 1.871.118.571-.085 1.758-.719 2.006-1.413.248-.694.248-1.289.173-1.413-.074-.124-.272-.198-.57-.347m-5.421 7.403h-.004a9.87 9.87 0 01-5.031-1.378l-.361-.214-3.741.982.998-3.648-.235-.374a9.86 9.86 0 01-1.51-5.26c.001-5.45 4.436-9.884 9.888-9.884 2.64 0 5.122 1.03 6.988 2.898a9.825 9.825 0 012.893 6.994c-.003 5.45-4.437 9.884-9.885 9.884m8.413-18.297A11.815 11.815 0 0012.05 0C5.495 0 .16 5.335.157 11.892c0 2.096.547 4.142 1.588 5.945L.057 24l6.305-1.654a11.882 11.882 0 005.683 1.448h.005c6.554 0 11.89-5.335 11.893-11.893a11.821 11.821 0 00-3.48-8.413z"/>
                </svg>
                {{ t('home.whatsapp') }}
              </a>
            </div>
          </div>

          <aside class="hero__panel">
            <h3>{{ t('home.panelTitle') }}</h3>
            <ul class="hero__list">
              <li v-for="trade in heroTrades" :key="trade.label">
                <span class="hero__list-icon" aria-hidden="true">
                  <ServiceIcon :name="trade.iconName" :size="18" />
                </span>
                <span>{{ trade.label }}</span>
              </li>
            </ul>
          </aside>
        </div>

        <div class="hero__dots" role="tablist" aria-label="Diaporama">
          <button
            v-for="(_, i) in HERO_BACKGROUNDS"
            :key="i"
            type="button"
            class="hero__dot"
            :class="{ 'is-active': i === heroBgIndex }"
            :aria-label="`Image ${i + 1}`"
            :aria-selected="i === heroBgIndex"
            @click="goToHeroSlide(i)"
          />
        </div>
      </div>
    </section>

    <section id="services" class="section section--alt">
      <div class="container">
        <SectionHeading
          :eyebrow="t('home.domainsEyebrow')"
          :title="t('home.domainsTitle')"
          :text="t('home.domainsText')"
        />

        <div v-if="loading && !services.length" class="grid grid--3">
          <div v-for="n in 6" :key="n" class="skeleton" />
        </div>
        <div v-else class="grid grid--3 services-grid" :class="{ 'is-collapsed': !servicesExpanded }">
          <ServiceCard v-for="service in highlights" :key="service.id" :service="service" />
        </div>

        <button
          v-if="highlights.length > 1"
          class="btn btn--outline services-toggle"
          type="button"
          @click="servicesExpanded = !servicesExpanded"
        >
          {{ servicesExpanded ? t('home.showLess') : t('home.showMore') }}
        </button>

        <div class="row mt-lg">
          <RouterLink :to="{ name: 'realisations' }" class="btn btn--dark">
            <span>{{ t('home.realisationsCta') }}</span>
            <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
              <path d="M5 12h14M13 6l6 6-6 6" />
            </svg>
          </RouterLink>
        </div>
      </div>
    </section>

    <section id="equipe" class="section">
      <div class="container">
        <SectionHeading
          :eyebrow="t('team.eyebrow')"
          :title="t('team.title')"
          :text="t('team.text')"
          center
        />

        <div v-if="!team.length" class="empty">
          {{ t('team.empty') }}
        </div>

        <template v-else>
          <div
            class="team-carousel"
            @mouseenter="stopTeamAutoplay"
            @mouseleave="startTeamAutoplay"
            @focusin="stopTeamAutoplay"
            @focusout="startTeamAutoplay"
          >
            <button
              class="team-carousel__arrow"
              type="button"
              aria-label="Membre précédent"
              @click="prevMember"
            >
              <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                <path d="m15 18-6-6 6-6" />
              </svg>
            </button>

            <div class="team-carousel__viewport">
              <div
                class="team-carousel__track"
                :class="{ 'is-instant': instant }"
                :style="{ '--active': activeMember }"
                @transitionend.self="onTrackTransitionEnd"
              >
                <article
                  v-for="(member, i) in loopMembers"
                  :key="`${member.id}-${i}`"
                  class="team-slide"
                  :class="{ 'is-active': i === activeMember, 'is-hidden': !visibleMembers.has(i) }"
                  @click="selectMember(i)"
                >
                  <div v-if="member.photo" class="team-card__photo">
                    <img :src="member.photo" :alt="member.name" />
                  </div>
                  <div v-else class="team-card__avatar">
                    {{ member.name?.charAt(0).toUpperCase() }}
                  </div>
                  <h3>{{ member.name }}</h3>
                  <p class="team-card__role">{{ member.role }}</p>
                  <p class="muted small">{{ member.bio }}</p>
                </article>
              </div>
            </div>

            <button
              class="team-carousel__arrow"
              type="button"
              aria-label="Membre suivant"
              @click="nextMember"
            >
              <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                <path d="m9 18 6-6-6-6" />
              </svg>
            </button>
          </div>

          <div v-if="team.length > 1" class="team-carousel__dots" role="tablist" aria-label="Membres de l'équipe">
            <button
              v-for="(member, idx) in team"
              :key="member.id"
              type="button"
              class="team-carousel__dot"
              :class="{ 'is-active': idx === activeTeamDot }"
              :aria-label="member.name"
              :aria-selected="idx === activeTeamDot"
              @click="goToTeamMember(idx)"
            />
          </div>
        </template>
      </div>
    </section>

    <ContactSection />
  </div>
</template>
