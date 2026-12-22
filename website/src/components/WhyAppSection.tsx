const REASONS = [
  {
    index: '01',
    title: 'A browser tab isn’t focus.',
    body: 'Tabs sit inches from email, messages, and endless distractions. A dedicated full-screen app gives your mind a clear signal: it’s time to focus.',
  },
  {
    index: '02',
    title: 'Accurate when the screen locks.',
    body: 'Niyata keeps your screen awake while you work, stays accurate even if you lock your phone or switch apps, and rings right on time.',
  },
  {
    index: '03',
    title: 'No internet needed.',
    body: 'Every clock style, layout, and chime lives right inside the app. Open it on a flight, in a quiet library, or with Wi-Fi switched off.',
  },
  {
    index: '04',
    title: 'Gentle on your eyes and battery.',
    body: 'Pure black stays calm in a dim room instead of lighting up your desk, and uses far less battery across a full day.',
  },
]

export function WhyAppSection() {
  return (
    <section className="mx-auto max-w-6xl border-t border-white/[0.06] px-6 py-28 sm:px-8 sm:py-36">
      <div className="grid gap-14 lg:grid-cols-12">
        <div className="lg:col-span-5">
          <p className="font-mono-ui text-[11px] tracking-[0.2em] text-[#6E6E74]">
            WHY AN APP
          </p>
          <h2 className="mt-4 text-3xl font-semibold leading-[1.08] tracking-[-0.035em] text-[#F2F2F2] sm:text-5xl">
            Made to sit beside you, not inside a tab.
          </h2>
          <p className="mt-5 max-w-sm text-[15px] leading-relaxed text-[#8E8E94]">
            Prop your phone beneath your monitor or rest it on your nightstand.
            Niyata turns the screen you already own into a calm, single-purpose object.
          </p>
        </div>

        <div className="lg:col-span-6 lg:col-start-7">
          <div className="divide-y divide-white/[0.08] border-t border-b border-white/[0.08]">
            {REASONS.map((item) => (
              <div key={item.index} className="grid gap-3 py-8 sm:grid-cols-12 sm:gap-6">
                <span className="font-mono-ui text-xs text-[#525258] sm:col-span-2">
                  {item.index}
                </span>
                <div className="sm:col-span-10">
                  <h3 className="text-base font-medium tracking-[-0.015em] text-[#F2F2F2]">
                    {item.title}
                  </h3>
                  <p className="mt-2 text-sm leading-relaxed text-[#8E8E94]">
                    {item.body}
                  </p>
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </section>
  )
}
