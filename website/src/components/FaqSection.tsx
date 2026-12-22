import { useState } from 'react'
import { AnimatePresence, motion } from 'framer-motion'
import { Plus } from 'lucide-react'

const FAQS = [
  {
    q: 'Do I need an account to use Niyata?',
    a: 'No. The clock and focus timer work straight away without signing in. You only need an account if you choose to buy Niyata Plus so you can restore it on another device.',
  },
  {
    q: 'Does it work without internet?',
    a: 'Yes. Every clock style, layout, and chime lives right inside the app. You can use it on a flight, in a quiet library, or with mobile data and Wi-Fi turned off.',
  },
  {
    q: 'Is Niyata Plus a subscription?',
    a: 'No. There are no recurring charges and no auto-debit. Plus Yearly (₹19) is a single payment for 12 months that you renew manually if you want, and Plus Lifetime (₹49) is pay once and keep forever.',
  },
  {
    q: 'What happens if my Yearly plan ends?',
    a: 'Nothing you saved gets deleted. Your custom clock looks and focus presets stay right where you left them while the app goes back to the free defaults.',
  },
  {
    q: 'Does the timer stay accurate if I lock my phone?',
    a: 'Yes. Niyata keeps track of the actual finish time even if you lock your screen or switch to another app, so your focus session never falls behind.',
  },
  {
    q: 'Does it work in both portrait and landscape?',
    a: 'Yes. You can keep your phone upright beside your notebook or place it sideways beneath your monitor, and the display adjusts cleanly.',
  },
  {
    q: 'Will it light up my room at night?',
    a: 'No. Niyata uses a pure black background with calm, soft-white numbers so it stays gentle on your eyes in a dark room.',
  },
]

export function FaqSection() {
  const [openIndex, setOpenIndex] = useState<number | null>(0)

  const toggle = (index: number) => {
    setOpenIndex((prev) => (prev === index ? null : index))
  }

  return (
    <section
      id="faq"
      className="mx-auto max-w-6xl border-t border-white/[0.06] px-6 py-28 sm:px-8 sm:py-36"
    >
      <div className="grid gap-12 lg:grid-cols-12">
        <div className="lg:col-span-4">
          <p className="font-mono-ui text-[11px] tracking-[0.2em] text-[#6E6E74]">
            FAQ
          </p>
          <h2 className="mt-4 text-3xl font-semibold leading-[1.1] tracking-[-0.035em] text-[#F2F2F2] sm:text-4xl">
            Common questions.
          </h2>
          <p className="mt-4 max-w-xs text-sm leading-relaxed text-[#8E8E94]">
            Straight answers about how Niyata works, pricing, and offline use.
          </p>
        </div>

        <div className="lg:col-span-7 lg:col-start-6">
          <div className="divide-y divide-white/[0.08] border-t border-b border-white/[0.08]">
            {FAQS.map((item, i) => {
              const isOpen = openIndex === i
              return (
                <div key={item.q}>
                  <button
                    type="button"
                    onClick={() => toggle(i)}
                    aria-expanded={isOpen}
                    className="flex w-full cursor-pointer items-center justify-between gap-6 py-6 text-left transition-colors hover:text-white"
                  >
                    <span className="text-[15px] font-medium tracking-[-0.01em] text-[#F2F2F2]">
                      {item.q}
                    </span>
                    <motion.span
                      animate={{ rotate: isOpen ? 45 : 0 }}
                      transition={{ duration: 0.2, ease: [0.22, 1, 0.36, 1] }}
                      className="shrink-0 text-[#8E8E94]"
                      aria-hidden="true"
                    >
                      <Plus className="h-4 w-4" />
                    </motion.span>
                  </button>

                  <AnimatePresence initial={false}>
                    {isOpen && (
                      <motion.div
                        key="content"
                        initial={{ height: 0, opacity: 0 }}
                        animate={{ height: 'auto', opacity: 1 }}
                        exit={{ height: 0, opacity: 0 }}
                        transition={{ duration: 0.26, ease: [0.22, 1, 0.36, 1] }}
                        className="overflow-hidden"
                      >
                        <p className="pb-6 pr-8 text-sm leading-relaxed text-[#8E8E94]">
                          {item.a}
                        </p>
                      </motion.div>
                    )}
                  </AnimatePresence>
                </div>
              )
            })}
          </div>
        </div>
      </div>
    </section>
  )
}
