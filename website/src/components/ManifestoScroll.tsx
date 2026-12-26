import { useRef } from 'react'
import { motion, useScroll, useTransform, type MotionValue } from 'framer-motion'

const LINES = [
  'Every app fights for your glance.',
  'Badges. Feeds. Streaks. Noise.',
  'Your phone was never meant to nag you while you think.',
  'So we removed everything that isn’t time.',
]

function ScrollLine({
  text,
  index,
  total,
  progress,
}: {
  text: string
  index: number
  total: number
  progress: MotionValue<number>
}) {
  const start = index / total
  const mid = (index + 0.45) / total
  const end = (index + 0.95) / total

  const opacity = useTransform(
    progress,
    [Math.max(0, start - 0.08), mid, end, Math.min(1, end + 0.14)],
    [0.14, 1, 1, 0.2],
  )
  const y = useTransform(
    progress,
    [Math.max(0, start - 0.08), mid],
    [14, 0],
  )

  return (
    <motion.p
      style={{ opacity, y }}
      className="text-[clamp(1.9rem,5.2vw,3.9rem)] font-semibold leading-[1.12] tracking-[-0.038em] text-[#F2F2F2]"
    >
      {text}
    </motion.p>
  )
}

export function ManifestoScroll() {
  const containerRef = useRef<HTMLElement>(null)
  const { scrollYProgress } = useScroll({
    target: containerRef,
    offset: ['start start', 'end end'],
  })

  return (
    <section
      id="manifesto"
      ref={containerRef}
      className="relative h-[220vh] w-full border-t border-white/[0.06]"
    >
      <div className="sticky top-0 flex h-screen items-center justify-center px-6">
        <div className="mx-auto max-w-4xl space-y-6 sm:space-y-8">
          {LINES.map((line, i) => (
            <ScrollLine
              key={line}
              text={line}
              index={i}
              total={LINES.length}
              progress={scrollYProgress}
            />
          ))}
        </div>
      </div>
    </section>
  )
}
