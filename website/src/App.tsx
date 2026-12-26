import { useEffect } from 'react'
import Lenis from 'lenis'
import { setLenis } from './lenis'
import { Navbar } from './components/Navbar'
import { HeroScene } from './components/HeroScene'
import { ManifestoScroll } from './components/ManifestoScroll'
import { MonolithScroll } from './components/MonolithScroll'
import { WhyAppSection } from './components/WhyAppSection'
import { CraftPosterSection } from './components/CraftPosterSection'
import { PricingSection } from './components/PricingSection'
import { FaqSection } from './components/FaqSection'
import { DeveloperNoteSection } from './components/DeveloperNoteSection'
import { DownloadSection } from './components/DownloadSection'

export function App() {
  useEffect(() => {
    const prefersReduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches
    if (prefersReduced) return

    const lenis = new Lenis({
      duration: 1.15,
      easing: (t) => Math.min(1, 1.001 - Math.pow(2, -10 * t)),
      smoothWheel: true,
    })
    setLenis(lenis)

    let rafId = 0
    const raf = (time: number) => {
      lenis.raf(time)
      rafId = requestAnimationFrame(raf)
    }
    rafId = requestAnimationFrame(raf)

    return () => {
      cancelAnimationFrame(rafId)
      setLenis(null)
      lenis.destroy()
    }
  }, [])

  return (
    <div className="min-h-screen bg-black text-[#F2F2F2]">
      {/* Subtle cinema grain */}
      <div className="film-grain" aria-hidden="true" />

      <Navbar />

      <main>
        <HeroScene />
        <ManifestoScroll />
        <MonolithScroll />
        <WhyAppSection />
        <CraftPosterSection />
        <DeveloperNoteSection />
        <PricingSection />
        <FaqSection />
        <section
          aria-label="Motto"
          className="mx-auto max-w-6xl border-t border-white/[0.06] px-6 py-24 text-center sm:px-8 sm:py-32"
        >
          <p className="font-mono-ui text-[11px] tracking-[0.2em] text-[#8A8A92]">
            MOTTO
          </p>
          <p className="mx-auto mt-5 max-w-2xl text-3xl font-semibold leading-[1.12] tracking-[-0.035em] text-[#F2F2F2] sm:text-5xl">
            Quiet the noise.
            <br />
            Do the work that matters.
          </p>
          <p className="mt-5 text-xs text-[#8E8E94]">
            Shaped slowly, kept simple on purpose.
          </p>
        </section>
        <DownloadSection />
      </main>

      <footer className="border-t border-white/[0.06] px-6 py-10 sm:px-8">
        <div className="mx-auto flex max-w-6xl flex-col items-center justify-between gap-4 text-xs text-[#808088] sm:flex-row">
          <div className="flex items-center gap-3">
            <img
              src="/icon/splash_icon.png"
              alt=""
              className="h-5 w-5 object-contain"
            />
            <span className="font-semibold tracking-[0.16em] text-[#D4D4D8]">
              NIYATA
            </span>
            <span className="h-3 w-px bg-white/15" aria-hidden="true" />
            <span>© 2025-2026</span>
          </div>
          <div className="flex flex-wrap items-center justify-center gap-6">
            <a
              href="/releases"
              className="transition-colors hover:text-[#F2F2F2]"
            >
              Releases
            </a>
            <a
              href="/privacy"
              className="transition-colors hover:text-[#F2F2F2]"
            >
              Privacy
            </a>
            <a
              href="/terms"
              className="transition-colors hover:text-[#F2F2F2]"
            >
              Terms
            </a>
            <a
              href="/delete-account"
              className="transition-colors hover:text-[#F2F2F2]"
            >
              Delete account
            </a>
            <a
              href="mailto:niyataappsupport@gmail.com"
              className="transition-colors hover:text-[#F2F2F2]"
            >
              Support
            </a>
          </div>
        </div>
      </footer>
    </div>
  )
}

export default App
