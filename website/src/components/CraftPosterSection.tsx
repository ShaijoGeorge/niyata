import { useEffect, useRef, useState } from 'react'
import { motion } from 'framer-motion'
import { Volume2 } from 'lucide-react'

const STYLES = [
  { name: 'Inter', family: '"Inter", sans-serif', weight: 700, tracking: '-0.045em' },
  { name: 'Space Grotesk', family: '"SpaceGrotesk", sans-serif', weight: 700, tracking: '-0.04em' },
  { name: 'IBM Plex Mono', family: '"IBMPlexMono", monospace', weight: 600, tracking: '-0.03em' },
  { name: 'Roboto Mono', family: '"RobotoMono", monospace', weight: 600, tracking: '-0.03em' },
  { name: 'JetBrains Mono', family: '"JetBrainsMono", monospace', weight: 600, tracking: '-0.03em' },
  { name: 'Digital-7', family: '"Digital7", monospace', weight: 400, tracking: '0.06em' },
] as const

export function CraftPosterSection() {
  const [playing, setPlaying] = useState(false)
  const audioRef = useRef<HTMLAudioElement | null>(null)

  useEffect(() => {
    return () => {
      audioRef.current?.pause()
    }
  }, [])

  const playChime = () => {
    try {
      if (!audioRef.current) {
        audioRef.current = new Audio('/audio/completion.wav')
        audioRef.current.addEventListener('ended', () => setPlaying(false))
      }
      audioRef.current.currentTime = 0
      setPlaying(true)
      void audioRef.current.play().catch(() => setPlaying(false))
    } catch {
      setPlaying(false)
    }
  }

  return (
    <section
      id="craft"
      className="border-t border-white/[0.06] py-28 sm:py-36"
    >
      {/* Header */}
      <div className="mx-auto flex max-w-6xl flex-col justify-between gap-6 px-6 sm:flex-row sm:items-end sm:px-8">
        <div>
          <p className="font-mono-ui text-[11px] tracking-[0.2em] text-[#8A8A92]">
            CLOCK STYLES
          </p>
          <h2 className="mt-4 text-3xl font-semibold tracking-[-0.035em] text-[#F2F2F2] sm:text-5xl">
            Six ways to see the time.
          </h2>
        </div>
        <p className="max-w-xs text-sm leading-relaxed text-[#8E8E94]">
          Every style works completely offline. Hover to pause and look closer.
        </p>
      </div>

      {/* Silent infinite filmstrip marquee */}
      <div
        className="marquee-viewport relative mt-16 overflow-hidden py-8"
        style={{
          maskImage:
            'linear-gradient(to right, transparent 0%, black 12%, black 88%, transparent 100%)',
          WebkitMaskImage:
            'linear-gradient(to right, transparent 0%, black 12%, black 88%, transparent 100%)',
        }}
      >
        <div className="marquee-track items-end">
          {[...STYLES, ...STYLES].map((style, idx) => (
            <div
              key={`${style.name}-${idx}`}
              className="group flex shrink-0 flex-col items-start px-10 sm:px-14"
            >
              <span
                className="select-none text-[clamp(3.6rem,8.5vw,6.4rem)] leading-none text-white/78 transition-colors duration-300 group-hover:text-white tabular-nums"
                style={{
                  fontFamily: style.family,
                  fontWeight: style.weight,
                  letterSpacing: style.tracking,
                }}
              >
                10:09
              </span>
              <span className="mt-4 text-xs text-[#8E8E94] transition-colors group-hover:text-[#F2F2F2]">
                {style.name}
              </span>
            </div>
          ))}
        </div>
      </div>

      {/* Signature Completion Chime Audition */}
      <div className="mx-auto mt-16 max-w-6xl px-6 sm:px-8">
        <div className="flex flex-col items-start justify-between gap-10 border-t border-white/[0.08] pt-14 sm:flex-row sm:items-center sm:pt-16">
          <div className="max-w-lg">
            <p className="font-mono-ui text-[10.5px] tracking-[0.2em] text-[#8A8A92]">
              THE CHIME
            </p>
            <h3 className="mt-3 text-2xl font-semibold tracking-[-0.03em] text-[#F2F2F2] sm:text-3xl">
              A gentle tap on the shoulder.
            </h3>
            <p className="mt-3 text-[15px] leading-relaxed text-[#8E8E94]">
              You gave it your full attention. You don’t need a siren screaming at
              you when you’re done. Just one soft note to let you exhale.
            </p>
          </div>

          {/* Minimal circular acoustic ripple trigger */}
          <div className="relative flex h-32 w-32 shrink-0 items-center justify-center self-center sm:h-36 sm:w-36 sm:self-auto">
            {playing && (
              <>
                <motion.span
                  aria-hidden="true"
                  initial={{ scale: 0.72, opacity: 0.45 }}
                  animate={{ scale: 1.55, opacity: 0 }}
                  transition={{ duration: 1.6, ease: [0.16, 1, 0.3, 1], repeat: Infinity }}
                  className="pointer-events-none absolute inset-4 rounded-full border border-white/45"
                />
                <motion.span
                  aria-hidden="true"
                  initial={{ scale: 0.72, opacity: 0.35 }}
                  animate={{ scale: 1.55, opacity: 0 }}
                  transition={{
                    duration: 1.6,
                    delay: 0.55,
                    ease: [0.16, 1, 0.3, 1],
                    repeat: Infinity,
                  }}
                  className="pointer-events-none absolute inset-4 rounded-full border border-white/30"
                />
              </>
            )}

            <button
              type="button"
              onClick={playChime}
              aria-pressed={playing}
              aria-label={playing ? 'Playing chime' : 'Listen to the chime'}
              className={`group relative z-10 flex h-24 w-24 cursor-pointer flex-col items-center justify-center gap-1.5 rounded-full border transition-all duration-300 active:scale-[0.96] sm:h-28 sm:w-28 ${
                playing
                  ? 'border-white/55 bg-white/[0.08] text-white'
                  : 'border-white/18 bg-[#060608] text-[#D4D4D8] hover:border-white/45 hover:bg-white/[0.05] hover:text-white'
              }`}
            >
              <Volume2 className="h-4.5 w-4.5 transition-transform duration-200 group-hover:scale-110" />
              <span className="text-[11px] font-medium tracking-[0.04em]">
                {playing ? 'Playing' : 'Listen'}
              </span>
            </button>
          </div>
        </div>
      </div>
    </section>
  )
}
