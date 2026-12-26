import { useEffect, useRef, useState, type MouseEvent } from 'react'
import { AnimatePresence, motion, useScroll, useSpring } from 'framer-motion'
import { Menu, X } from 'lucide-react'
import { scrollToSection } from '../lenis'

const LINKS = [
  { id: 'manifesto', href: '#manifesto', label: 'Why Niyata' },
  { id: 'instrument', href: '#instrument', label: 'Modes' },
  { id: 'craft', href: '#craft', label: 'Styles' },
  { id: 'story', href: '#story', label: 'Story' },
  { id: 'plus', href: '#plus', label: 'Pricing' },
  { id: 'faq', href: '#faq', label: 'FAQ' },
]

export function Navbar() {
  const [menuOpen, setMenuOpen] = useState(false)
  const [scrolled, setScrolled] = useState(false)
  const [activeId, setActiveId] = useState<string>('')
  const manualTargetRef = useRef<{ id: string; until: number } | null>(null)

  const handleNavClick = (
    e: MouseEvent<HTMLAnchorElement>,
    href: string,
    id = '',
  ) => {
    e.preventDefault()
    setMenuOpen(false)
    if (id) {
      setActiveId(id)
      manualTargetRef.current = { id, until: Date.now() + 1150 }
    } else if (href === '#top' || href === '#download') {
      setActiveId('')
      manualTargetRef.current = { id: '', until: Date.now() + 1150 }
    }
    scrollToSection(href)
  }

  const { scrollYProgress } = useScroll()
  const scaleX = useSpring(scrollYProgress, {
    stiffness: 180,
    damping: 32,
    restDelta: 0.001,
  })

  useEffect(() => {
    const onScroll = () => {
      setScrolled(window.scrollY > 32)

      // Keep clicked pill locked while smooth-scrolling so it doesn't flicker across intermediate sections
      if (manualTargetRef.current && Date.now() < manualTargetRef.current.until) {
        return
      }
      manualTargetRef.current = null

      // Determine active section based on scroll position
      const marker = window.scrollY + window.innerHeight * 0.32
      let current = ''
      for (const link of LINKS) {
        const el = document.getElementById(link.id)
        if (!el) continue
        if (el.offsetTop <= marker) {
          current = link.id
        }
      }
      setActiveId(current)
    }

    onScroll()
    window.addEventListener('scroll', onScroll, { passive: true })
    return () => window.removeEventListener('scroll', onScroll)
  }, [])

  // Lock body scroll and support Escape key when mobile drawer is open
  useEffect(() => {
    if (!menuOpen) return
    const prev = document.body.style.overflow
    document.body.style.overflow = 'hidden'
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setMenuOpen(false)
    }
    window.addEventListener('keydown', onKeyDown)
    return () => {
      document.body.style.overflow = prev
      window.removeEventListener('keydown', onKeyDown)
    }
  }, [menuOpen])

  return (
    <header
      className={`fixed inset-x-0 top-0 z-50 transition-colors duration-300 ${
        scrolled || menuOpen
          ? 'border-b border-white/[0.11] bg-black/84 backdrop-blur-2xl'
          : 'border-b border-white/[0.05] bg-black/45 backdrop-blur-md'
      }`}
    >
      <nav
        aria-label="Primary"
        className="mx-auto grid h-16 max-w-6xl grid-cols-2 items-center px-5 sm:px-8 lg:grid-cols-12"
      >
        {/* Left: Brand mark */}
        <a
          href="#top"
          onClick={(e) => handleNavClick(e, '#top')}
          className="flex items-center gap-2.5 text-[#F5F5F5] transition-opacity hover:opacity-85 lg:col-span-3"
        >
          <img
            src="/icon/splash_icon.png"
            alt=""
            className="h-7 w-7 object-contain"
          />
          <span className="text-[13px] font-semibold tracking-[0.22em]">
            NIYATA
          </span>
        </a>

        {/* Center: Live scroll-spy navigation rail */}
        <div className="hidden items-center justify-center lg:col-span-6 lg:flex">
          <div className="flex items-center gap-1 rounded-full border border-white/[0.08] bg-white/[0.03] p-1">
            {LINKS.map((link) => {
              const isActive = activeId === link.id
              return (
                <a
                  key={link.id}
                  href={link.href}
                  onClick={(e) => handleNavClick(e, link.href, link.id)}
                  aria-current={isActive ? 'true' : undefined}
                  className={`relative rounded-full px-3.5 py-1.5 text-[12.5px] font-medium transition-colors duration-150 ${
                    isActive
                      ? 'text-[#F5F5F5]'
                      : 'text-[#9A9A9F] hover:text-[#F2F2F2]'
                  }`}
                >
                  {isActive && (
                    <motion.span
                      layoutId="nav-active-pill"
                      transition={{ type: 'spring', stiffness: 360, damping: 32 }}
                      className="absolute inset-0 -z-10 rounded-full bg-white/[0.12] ring-1 ring-white/[0.14]"
                    />
                  )}
                  {link.label}
                </a>
              )
            })}
          </div>
        </div>

        {/* Right: Primary action & mobile trigger */}
        <div className="flex items-center justify-end gap-3 lg:col-span-3">
          <a
            href="#download"
            onClick={(e) => handleNavClick(e, '#download')}
            className="hidden h-9 items-center rounded-full bg-[#F5F5F5] px-4.5 text-xs font-semibold text-black transition-transform duration-150 hover:scale-[1.03] active:scale-[0.97] sm:inline-flex"
          >
            Join waitlist
          </a>

          <button
            type="button"
            onClick={() => setMenuOpen((o) => !o)}
            aria-label={menuOpen ? 'Close menu' : 'Open menu'}
            aria-expanded={menuOpen}
            className="inline-flex h-9 w-9 cursor-pointer items-center justify-center rounded-full border border-white/16 bg-white/[0.04] text-[#F2F2F2] transition-colors hover:border-white/35 lg:hidden"
          >
            {menuOpen ? <X className="h-4 w-4" /> : <Menu className="h-4 w-4" />}
          </button>
        </div>
      </nav>

      {/* Subtle integrated scroll progress line along bottom hairline */}
      <motion.div
        aria-hidden="true"
        style={{ scaleX, transformOrigin: '0% 50%' }}
        className="pointer-events-none absolute inset-x-0 bottom-[-1px] h-[1px] bg-white/55"
      />

      {/* Mobile navigation drawer */}
      <AnimatePresence>
        {menuOpen && (
          <motion.div
            initial={{ opacity: 0, height: 0 }}
            animate={{ opacity: 1, height: 'auto' }}
            exit={{ opacity: 0, height: 0 }}
            transition={{ duration: 0.24, ease: [0.22, 1, 0.36, 1] }}
            className="overflow-hidden border-t border-white/[0.08] bg-black/96 lg:hidden"
          >
            <div className="mx-auto flex max-w-6xl flex-col px-5 pt-3 pb-6 sm:px-8">
              {LINKS.map((link) => {
                const isActive = activeId === link.id
                return (
                  <a
                    key={link.id}
                    href={link.href}
                    onClick={(e) => handleNavClick(e, link.href, link.id)}
                    className={`flex items-center justify-between border-b border-white/[0.07] py-4 text-[15px] font-medium transition-colors ${
                      isActive ? 'text-white' : 'text-[#B4B4BA] hover:text-white'
                    }`}
                  >
                    <span>{link.label}</span>
                    {isActive && (
                      <span
                        className="h-1.5 w-1.5 rounded-full bg-white"
                        aria-hidden="true"
                      />
                    )}
                  </a>
                )
              })}

              <a
                href="#download"
                onClick={(e) => handleNavClick(e, '#download')}
                className="mt-6 inline-flex h-12 items-center justify-center rounded-full bg-[#F5F5F5] text-sm font-semibold text-black"
              >
                Join waitlist
              </a>

              <div className="mt-6 flex flex-wrap items-center justify-center gap-x-5 gap-y-2 text-xs text-[#8E8E94]">
                <a href="/releases" className="hover:text-white">
                  Releases
                </a>
                <a href="/privacy" className="hover:text-white">
                  Privacy
                </a>
                <a href="/terms" className="hover:text-white">
                  Terms
                </a>
                <a href="/delete-account" className="hover:text-white">
                  Delete account
                </a>
                <a href="mailto:niyataappsupport@gmail.com" className="hover:text-white">
                  Support
                </a>
              </div>
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </header>
  )
}
