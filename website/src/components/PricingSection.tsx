import { Check } from 'lucide-react'

const FREE = [
  'Full-screen clock & Pomodoro focus timer',
  '12-hour, 24-hour, and AM/PM formats',
  'Custom focus (5–120m) & break (1–30m) lengths',
  'Clean Inter clock style & Classic layout',
  'Optional seconds & simple date display',
  'Keep screen awake, sound & vibration',
  'Works offline with no account needed',
]

const PLUS = [
  '5 more clock styles including Digital-7',
  'Editorial, Compact & Stacked layouts',
  'Adjustable clock size',
  'Optional milliseconds readout',
  '6 extra date styles to match how you read the date',
  'Option to hide the subtle logo on screen',
  'Saved clock looks & focus timer presets',
]

export function PricingSection() {
  return (
    <section
      id="plus"
      className="mx-auto max-w-6xl border-t border-white/[0.06] px-6 py-28 sm:px-8 sm:py-36"
    >
      <div className="max-w-2xl">
        <p className="font-mono-ui text-[11px] tracking-[0.2em] text-[#6E6E74]">
          PRICING
        </p>
        <h2 className="mt-4 text-3xl font-semibold tracking-[-0.035em] text-[#F2F2F2] sm:text-5xl">
          Own your quiet.
        </h2>
        <p className="mt-4 text-[15px] leading-relaxed text-[#8E8E94]">
          Core Niyata is free forever with no account required. Niyata Plus is a
          tiny one-time unlock with no subscriptions and no auto-debit.
        </p>
      </div>

      <div className="mt-14 grid gap-5 lg:grid-cols-3">
        {/* Free */}
        <div className="flex flex-col rounded-2xl border border-white/[0.08] bg-[#060608] p-7">
          <div className="flex items-baseline justify-between">
            <h3 className="text-base font-medium text-[#F2F2F2]">Free</h3>
            <span className="text-xs text-[#6E6E74]">Forever offline</span>
          </div>
          <div className="mt-5 flex items-baseline gap-1.5">
            <span className="font-mono-ui text-4xl font-bold tracking-[-0.04em] text-[#F2F2F2]">
              ₹0
            </span>
          </div>
          <ul className="mt-7 space-y-3 border-t border-white/[0.07] pt-6">
            {FREE.map((item) => (
              <li key={item} className="flex items-start gap-2.5 text-[13px] text-[#A1A1AA]">
                <Check className="mt-0.5 h-3.5 w-3.5 shrink-0 text-[#6E6E74]" />
                <span>{item}</span>
              </li>
            ))}
          </ul>
        </div>

        {/* Yearly */}
        <div className="flex flex-col rounded-2xl border border-white/[0.12] bg-[#09090C] p-7">
          <div className="flex items-baseline justify-between">
            <h3 className="text-base font-medium text-[#F2F2F2]">Plus Yearly</h3>
            <span className="text-xs text-[#8E8E94]">Manual renewal</span>
          </div>
          <div className="mt-5 flex items-baseline gap-1.5">
            <span className="font-mono-ui text-4xl font-bold tracking-[-0.04em] text-[#F2F2F2]">
              ₹19
            </span>
            <span className="text-xs text-[#7E7E84]">/ year</span>
          </div>
          <p className="mt-3 text-xs leading-relaxed text-[#7E7E84]">
            If your year ends, your saved styles and timers stay right where you left them.
          </p>
          <div className="mt-6 border-t border-white/[0.07] pt-6">
            <p className="text-xs font-medium text-[#E4E4E7]">
              Everything in Free, plus:
            </p>
            <ul className="mt-3.5 space-y-3">
              {PLUS.map((item) => (
                <li key={item} className="flex items-start gap-2.5 text-[13px] text-[#D4D4D8]">
                  <Check className="mt-0.5 h-3.5 w-3.5 shrink-0 text-[#F2F2F2]" />
                  <span>{item}</span>
                </li>
              ))}
            </ul>
          </div>
        </div>

        {/* Lifetime */}
        <div className="flex flex-col rounded-2xl border border-white/25 bg-[#0D0D10] p-7">
          <div className="flex items-baseline justify-between">
            <h3 className="text-base font-medium text-[#F2F2F2]">Plus Lifetime</h3>
            <span className="rounded-full bg-[#F2F2F2] px-2.5 py-0.5 text-[10px] font-semibold text-black">
              One-time
            </span>
          </div>
          <div className="mt-5 flex items-baseline gap-1.5">
            <span className="font-mono-ui text-4xl font-bold tracking-[-0.04em] text-[#F2F2F2]">
              ₹49
            </span>
            <span className="text-xs text-[#7E7E84]">pay once</span>
          </div>
          <p className="mt-3 text-xs leading-relaxed text-[#8E8E94]">
            Unlock every Free &amp; Plus feature once and restore it anytime you sign in.
          </p>
          <div className="mt-6 flex-1 border-t border-white/[0.08] pt-6">
            <p className="text-xs font-medium text-[#E4E4E7]">
              Everything in Free &amp; Plus, forever
            </p>
            <p className="mt-5 text-xs font-medium text-[#8E8E94]">
              Coming next to Plus:
            </p>
            <ul className="mt-3 space-y-2.5 text-[13px] text-[#9A9A9E]">
              <li>Automatic focus &amp; break cycles</li>
              <li>Longer break intervals between sessions</li>
              <li>Session history &amp; daily/weekly totals</li>
            </ul>
          </div>
          <a
            href="#download"
            className="mt-8 inline-flex h-11 items-center justify-center rounded-full bg-[#F2F2F2] px-5 text-xs font-semibold text-black transition-transform duration-150 hover:scale-[1.02] active:scale-[0.98]"
          >
            Join launch notification
          </a>
        </div>
      </div>
    </section>
  )
}
