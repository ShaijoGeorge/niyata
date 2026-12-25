import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'

const cleanLegalUrls = () => ({
  name: 'clean-legal-urls',
  configureServer(server: {
    middlewares: { use: (fn: (req: { url?: string }, _res: unknown, next: () => void) => void) => void }
  }) {
    server.middlewares.use((req, _res, next) => {
      if (req.url === '/privacy' || req.url === '/privacy/') req.url = '/privacy.html'
      if (req.url === '/terms' || req.url === '/terms/') req.url = '/terms.html'
      if (req.url === '/releases' || req.url === '/releases/') req.url = '/releases.html'
      if (req.url === '/delete-account' || req.url === '/delete-account/') req.url = '/delete-account.html'
      next()
    })
  },
  configurePreviewServer(server: {
    middlewares: { use: (fn: (req: { url?: string }, _res: unknown, next: () => void) => void) => void }
  }) {
    server.middlewares.use((req, _res, next) => {
      if (req.url === '/privacy' || req.url === '/privacy/') req.url = '/privacy.html'
      if (req.url === '/terms' || req.url === '/terms/') req.url = '/terms.html'
      if (req.url === '/releases' || req.url === '/releases/') req.url = '/releases.html'
      if (req.url === '/delete-account' || req.url === '/delete-account/') req.url = '/delete-account.html'
      next()
    })
  },
})

export default defineConfig({
  plugins: [react(), tailwindcss(), cleanLegalUrls()],
})
