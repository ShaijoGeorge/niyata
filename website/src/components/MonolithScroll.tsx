import { useRef, useState } from 'react'
import {
  AnimatePresence,
  motion,
  useMotionValueEvent,
  useScroll,
  useTransform,
} from 'framer-motion'

const STATES = [
  {
    id: 'clock',
    tab: 'Digital Clock',
    title: 'A clean full-screen clock for your desk.',
    subtitle: 'Choose 12-hour, 24-hour, or AM/PM, with optional seconds, milliseconds, and date.',
  },
  {
    id: 'focus',
    tab: 'Focus Timer',
    title: 'A Pomodoro timer that stays accurate.',
    subtitle: 'Set your focus and break times. It keeps track even when your screen locks.',
  },
] as const

export function MonolithScroll() {
  const sectionRef = useRef<HTMLElement>(null)
  const [activeIndex, setActiveIndex] = useState(0)

  const { scrollYProgress } = useScroll({
    target: sectionRef,
    offset: ['start start', 'end end'],
  })

  useMotionValueEvent(scrollYProgress, 'change', (latest) => {
    const next = latest < 0.5 ? 0 : 1
    setActiveIndex((prev) => (prev === next ? prev : next))
  })

  const frameScale = useTransform(scrollYProgress, [0, 0.5, 1], [0.95, 1.01, 0.96])
  const frameTiltX = useTransform(scrollYProgress, [0, 0.5, 1], [5, 0, -4])
  const frameTiltY = useTransform(scrollYProgress, [0, 0.5, 1], [-4, 0, 4])

  const active = STATES[activeIndex]

  return (
    <section
      id="instrument"
      ref={sectionRef}
      className="relative h-[200vh] w-full border-t border-white/[0.06]"
    >
      <div className="sticky top-0 flex h-screen flex-col items-center justify-center overflow-hidden px-6">
        {/* Clear mode tabs so users immediately know what each state is */}
        <div
          className="mb-8 flex items-center gap-1 rounded-full border border-white/10 bg-[#070709] p-1"
          role="tablist"
          aria-label="App modes"
        >
          {STATES.map((s, i) => {
            const isActive = activeIndex === i
            return (
              <button
                key={s.id}
                type="button"
                role="tab"
                aria-selected={isActive}
                onClick={() => setActiveIndex(i)}
                className={`cursor-pointer rounded-full px-4 py-1.5 text-xs font-medium transition-all duration-200 ${
                  isActive
                    ? 'bg-[#F2F2F2] text-black'
                    : 'text-[#8E8E94] hover:text-[#F2F2F2]'
                }`}
              >
                {s.tab}
              </button>
            )
          })}
        </div>

        {/* Scroll-linked 3D monolith */}
        <div className="w-full max-w-[700px]" style={{ perspective: 1600 }}>
          <motion.div
            style={{
              scale: frameScale,
              rotateX: frameTiltX,
              rotateY: frameTiltY,
            }}
            className="device-frame aspect-[19.5/9.4] w-full rounded-[32px] sm:rounded-[44px]"
          >
            <div className="device-glass relative flex h-full w-full items-center justify-center rounded-[30.5px] sm:rounded-[42.5px]">
              <AnimatePresence mode="wait">
                {activeIndex === 0 && (
                  <motion.div
                    key="clock"
                    initial={{ opacity: 0, y: 10 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -10 }}
                    transition={{ duration: 0.28, ease: [0.22, 1, 0.36, 1] }}
                    className="pointer-events-none flex flex-col items-center justify-center"
                  >
                    <div className="flex items-baseline gap-1.5 text-[#F2F2F2]">
                      <span className="text-[clamp(2.4rem,7.8vw,4.9rem)] font-bold leading-none tracking-[-0.045em] tabular-nums">
                        10<span className="opacity-30">:</span>09
                        <span className="opacity-30">:</span>42
                      </span>
                      <span className="font-mono-ui text-[clamp(0.95rem,2.4vw,1.65rem)] font-medium tracking-[-0.02em] text-[#7E7E84] tabular-nums">
                        .84
                      </span>
                      <span className="ml-1.5 font-mono-ui text-xs font-medium tracking-[0.12em] text-[#8A8A92] sm:text-sm">
                        AM
                      </span>
                    </div>
                    <span className="mt-3 font-mono-ui text-[11px] tracking-[0.14em] text-[#7E7E84]">
                      Tuesday, 22 Dec
                    </span>
                  </motion.div>
                )}

                {activeIndex === 1 && (
                  <motion.div
                    key="focus"
                    initial={{ opacity: 0, y: 10 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -10 }}
                    transition={{ duration: 0.28, ease: [0.22, 1, 0.36, 1] }}
                    className="pointer-events-none flex items-center justify-center gap-7 sm:gap-11"
                  >
                    <svg
                      viewBox="0 0 120 120"
                      className="h-24 w-24 -rotate-90 sm:h-32 sm:w-32"
                      aria-hidden="true"
                    >
                      <circle
                        cx="60"
                        cy="60"
                        r="50"
                        fill="none"
                        stroke="rgba(255,255,255,0.1)"
                        strokeWidth="3.5"
                      />
                      <circle
                        cx="60"
                        cy="60"
                        r="50"
                        fill="none"
                        stroke="#F2F2F2"
                        strokeWidth="3.5"
                        strokeLinecap="round"
                        strokeDasharray="314"
                        strokeDashoffset="98"
                      />
                    </svg>
                    <div className="flex flex-col items-start">
                      <span className="text-[11px] font-medium tracking-[0.06em] text-[#8E8E94]">
                        Focus session · 25 min
                      </span>
                      <span className="mt-1 font-mono-ui text-[clamp(2.4rem,7vw,4.5rem)] font-bold leading-none tracking-[-0.04em] text-[#F2F2F2]">
                        17:12
                      </span>
                      <span className="mt-2 text-[11px] text-[#8A8A92]">
                        5 min break up next
                      </span>
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>

              <span
                aria-hidden="true"
                className="absolute bottom-3.5 text-[8.5px] font-semibold tracking-[0.34em] text-white/18 sm:bottom-4"
              >
                NIYATA
              </span>
            </div>
          </motion.div>
        </div>

        {/* Synchronized editorial caption */}
        <div className="relative mt-10 flex h-14 w-full max-w-lg items-start justify-center text-center">
          <AnimatePresence mode="wait">
            <motion.div
              key={active.id}
              initial={{ opacity: 0, y: 6 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -6 }}
              transition={{ duration: 0.24, ease: [0.22, 1, 0.36, 1] }}
            >
              <p className="text-sm font-medium text-[#F2F2F2]">{active.title}</p>
              <p className="mt-1 text-xs text-[#7E7E84]">{active.subtitle}</p>
            </motion.div>
          </AnimatePresence>
        </div>
      </div>
    </section>
  )
}
