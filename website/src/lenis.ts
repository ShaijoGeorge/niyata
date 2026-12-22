import type Lenis from 'lenis'

let lenisInstance: Lenis | null = null

export function setLenis(instance: Lenis | null) {
  lenisInstance = instance
}

export function scrollToSection(href: string) {
  if (!href.startsWith('#')) return
  const target = href === '#top' ? 0 : document.querySelector(href)
  if (target === null) return

  if (lenisInstance) {
    lenisInstance.scrollTo(target === 0 ? 0 : (target as HTMLElement), {
      offset: href === '#top' ? 0 : -56,
      duration: 1.05,
      easing: (t) => 1 - Math.pow(1 - t, 4),
    })
    return
  }

  if (target === 0) {
    window.scrollTo({ top: 0, behavior: 'smooth' })
  } else {
    ;(target as HTMLElement).scrollIntoView({ behavior: 'smooth' })
  }
}
