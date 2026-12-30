import { fileURLToPath, URL } from 'node:url'
import { readFileSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

/** Stamp a unique version into dist/sw.js on every build so PWA auto-updates on deploy. */
function swVersionPlugin() {
  const version = Date.now().toString(36)
  return {
    name: 'sw-version-stamp',
    apply: 'build',
    closeBundle() {
      const swPath = resolve(process.cwd(), 'dist/sw.js')
      try {
        const content = readFileSync(swPath, 'utf8')
        const updated = content.replace(/__SW_VERSION__/g, version)
        if (updated !== content) writeFileSync(swPath, updated, 'utf8')
      } catch {
        /* sw.js absent */
      }
    },
  }
}

export default defineConfig({
  plugins: [vue(), swVersionPlugin()],
  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url)),
    },
  },
  build: {
    // Cible moderne : moins de code transpilé, donc moins d'octets à télécharger.
    target: 'es2020',
    sourcemap: false,
    // Les petites images/SVG restent inline : une requête réseau de moins.
    assetsInlineLimit: 2048,
    cssCodeSplit: true,
    reportCompressedSize: true,

  },
  server: {
    port: 5173,
    host: true,
  },
})
