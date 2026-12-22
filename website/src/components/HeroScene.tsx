import { useRef } from 'react'
import {
  motion,
  useMotionValue,
  useReducedMotion,
  useScroll,
  useSpring,
  useTransform,
} from 'framer-motion'
import { ArrowDown } from 'lucide-react'
import { scrollToSection } from '../lenis'

const EASE = [0.16, 1, 0.3, 1] as const

export function HeroScene() {
  const ref = useRef<HTMLElement>(null)
  const reduceMotion = useReducedMotion()

  const mouseX = useMotionValue(0)
  const mouseY = useMotionValue(0)

  const rotateY = useSpring(useTransform(mouseX, [-0.5, 0.5], [-8, 8]), {
    stiffness: 75,
    damping: 22,
  })
  const rotateX = useSpring(useTransform(mouseY, [-0.5, 0.5], [6, -6]), {
    stiffness: 75,
    damping: 22,
  })
  const glowX = useSpring(useTransform(mouseX, [-0.5, 0.5], ['32%', '68%']), {
    stiffness: 60,
    damping: 26,
  })
  const glowY = useSpring(useTransform(mouseY, [-0.5, 0.5], ['28%', '62%']), {
    stiffness: 60,
    damping: 26,
  })

  // Scroll-linked handoff into the Manifesto below
  const { scrollYProgress } = useScroll({
    target: ref,
    offset: ['start start', 'end start'],
  })
  const heroTextY = useTransform(scrollYProgress, [0, 1], [0, -48])
  const heroTextOpacity = useTransform(scrollYProgress, [0, 0.55], [1, 0])
  const deviceY = useTransform(scrollYProgress, [0, 1], [0, -28])
  const deviceScale = useTransform(scrollYProgress, [0, 1], [1, 0.92])
  const deviceOpacity = useTransform(scrollYProgress, [0, 0.78], [1, 0.15])
  const cueOpacity = useTransform(scrollYProgress, [0, 0.18], [1, 0])

  const handleMouseMove = (e: React.MouseEvent<HTMLElement>) => {
    if (reduceMotion || !ref.current) return
    const rect = ref.current.getBoundingClientRect()
    mouseX.set((e.clientX - rect.left) / rect.width - 0.5)
    mouseY.set((e.clientY - rect.top) / rect.height - 0.5)
  }

  const handleMouseLeave = () => {
    mouseX.set(0)
    mouseY.set(0)
  }

  return (
    <section
      id="top"
      ref={ref}
      onMouseMove={handleMouseMove}
      onMouseLeave={handleMouseLeave}
      className="relative flex min-h-screen w-full flex-col items-center justify-center overflow-hidden px-6 pt-28 pb-16"
    >
      {/* Subtle monochrome ambient studio light tracking cursor */}
      <motion.div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0"
        style={{
          background: useTransform(
            [glowX, glowY],
            ([x, y]) =>
              `radial-gradient(720px circle at ${x} ${y}, rgba(255,255,255,0.07), transparent 60%)`,
          ),
        }}
      />

      {/* Monumental display headline with masked baseline reveal */}
      <motion.div
        style={reduceMotion ? undefined : { y: heroTextY, opacity: heroTextOpacity }}
        className="relative z-10 max-w-4xl text-center"
      >
        <div className="overflow-hidden py-1">
          <motion.h1
            initial={reduceMotion ? undefined : { y: '108%' }}
            animate={{ y: '0%' }}
            transition={{ duration: 0.88, delay: 0.08, ease: EASE }}
            className="text-[clamp(2.85rem,8vw,6.4rem)] font-semibold leading-[0.98] tracking-[-0.045em] text-[#F2F2F2]"
          >
            Silence is a feature.
          </motion.h1>
        </div>

        <motion.p
          initial={reduceMotion ? undefined : { opacity: 0, y: 14 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.72, delay: 0.28, ease: EASE }}
          className="mx-auto mt-6 max-w-md text-[15px] leading-relaxed text-[#8E8E94] sm:text-base"
        >
          A pure black clock and focus timer made for calm, uninterrupted work.
        </motion.p>
      </motion.div>

      {/* Sculptural floating hardware monolith (static horological 10:09 still, never a working web clock) */}
      <motion.div
        initial={
          reduceMotion
            ? undefined
            : { opacity: 0, y: 46, scale: 0.93 }
        }
        animate={{ opacity: 1, y: 0, scale: 1 }}
        transition={{ duration: 1.05, delay: 0.34, ease: EASE }}
        className="relative z-10 mt-14 w-full max-w-[660px]"
        style={{
          perspective: 1500,
          ...(reduceMotion ? {} : { y: deviceY, scale: deviceScale, opacity: deviceOpacity }),
        }}
      >
        <motion.div
          style={reduceMotion ? undefined : { rotateX, rotateY }}
          className="device-frame relative aspect-[19.5/9.2] w-full rounded-[34px] sm:rounded-[44px]"
        >
          <div className="device-glass relative flex h-full w-full flex-col items-center justify-center rounded-[32.5px] sm:rounded-[42.5px]">
            {/* One-shot physical glass sheen sweeping across the bezel on load */}
            {!reduceMotion && (
              <motion.div
                aria-hidden="true"
                initial={{ x: '-120%', opacity: 0 }}
                animate={{ x: '160%', opacity: [0, 0.55, 0] }}
                transition={{ duration: 1.45, delay: 0.85, ease: EASE }}
                className="pointer-events-none absolute inset-y-0 w-1/2 -skew-x-12 bg-gradient-to-r from-transparent via-white/[0.11] to-transparent"
              />
            )}

            {/* Subtle speaker notch hint */}
            <div
              aria-hidden="true"
              className="absolute top-1/2 left-3.5 h-12 w-1 -translate-y-1/2 rounded-full bg-white/[0.08] sm:left-4 sm:h-16"
            />

            {/* Static art-directed watch-ad time */}
            <motion.div
              initial={reduceMotion ? undefined : { opacity: 0, scale: 0.96, filter: 'blur(6px)' }}
              animate={{ opacity: 1, scale: 1, filter: 'blur(0px)' }}
              transition={{ duration: 0.9, delay: 0.62, ease: EASE }}
              className="flex flex-col items-center select-none"
            >
              <div className="flex items-baseline gap-1 font-bold tracking-[-0.045em] text-[#F2F2F2] tabular-nums">
                <span className="text-[clamp(3.2rem,11vw,6.8rem)] leading-none">
                  10
                  <motion.span
                    animate={reduceMotion ? undefined : { opacity: [0.35, 0.14, 0.35] }}
                    transition={{ duration: 2.8, repeat: Infinity, ease: 'easeInOut' }}
                  >
                    :
                  </motion.span>
                  09
                </span>
              </div>
              <span className="mt-3 font-mono-ui text-[10px] tracking-[0.18em] text-[#6E6E74] sm:text-[11px]">
                TUESDAY · 25 MIN FOCUS
              </span>
            </motion.div>

            <motion.span
              aria-hidden="true"
              initial={reduceMotion ? undefined : { opacity: 0 }}
              animate={{ opacity: 1 }}
              transition={{ duration: 0.7, delay: 0.95 }}
              className="absolute bottom-3.5 text-[8.5px] font-semibold tracking-[0.34em] text-white/22 sm:bottom-4"
            >
              NIYATA
            </motion.span>
          </div>
        </motion.div>

        {/* Grounded soft ambient floor shadow */}
        <motion.div
          aria-hidden="true"
          initial={reduceMotion ? undefined : { opacity: 0, scaleX: 0.8 }}
          animate={{ opacity: 1, scaleX: 1 }}
          transition={{ duration: 1.1, delay: 0.5, ease: EASE }}
          className="mx-auto mt-6 h-8 w-3/4 rounded-full bg-white/[0.045] blur-3xl"
        />
      </motion.div>

      {/* Primary CTA pair */}
      <motion.div
        initial={reduceMotion ? undefined : { opacity: 0, y: 14 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ duration: 0.72, delay: 0.56, ease: EASE }}
        style={reduceMotion ? undefined : { opacity: cueOpacity }}
        className="relative z-10 mt-6 flex flex-wrap items-center justify-center gap-4"
      >
        <a
          href="#download"
          onClick={(e) => {
            e.preventDefault()
            scrollToSection('#download')
          }}
          className="inline-flex h-11 items-center rounded-full bg-[#F2F2F2] px-6 text-xs font-semibold text-black transition-transform duration-150 hover:scale-[1.03] active:scale-[0.97]"
        >
          Get Niyata 2.0
        </a>
        <a
          href="#manifesto"
          onClick={(e) => {
            e.preventDefault()
            scrollToSection('#manifesto')
          }}
          className="inline-flex h-11 items-center gap-1.5 rounded-full border border-white/14 px-5 text-xs text-[#C4C4CA] transition-colors hover:border-white/32 hover:text-white"
        >
          Why Niyata
          <ArrowDown className="h-3.5 w-3.5" />
        </a>
      </motion.div>

      {/* Quiet breathing scroll cue hairline */}
      <motion.div
        aria-hidden="true"
        style={reduceMotion ? undefined : { opacity: cueOpacity }}
        className="pointer-events-none absolute bottom-6 left-1/2 hidden h-10 w-px -translate-x-1/2 overflow-hidden bg-white/[0.08] sm:block"
      >
        {!reduceMotion && (
          <motion.span
            animate={{ y: ['-100%', '100%'] }}
            transition={{ duration: 1.9, repeat: Infinity, ease: 'easeInOut' }}
            className="block h-1/2 w-full bg-gradient-to-b from-transparent via-white/60 to-transparent"
          />
        )}
      </motion.div>
    </section>
  )
}
