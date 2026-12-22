import { ArrowUpRight } from 'lucide-react'

export function DeveloperNoteSection() {
  return (
    <section
      id="story"
      className="mx-auto max-w-6xl border-t border-white/[0.06] px-6 py-28 sm:px-8 sm:py-36"
    >
      <div className="grid gap-12 lg:grid-cols-12">
        <div className="lg:col-span-4">
          <p className="font-mono-ui text-[11px] tracking-[0.2em] text-[#6E6E74]">
            FROM THE DEVELOPER
          </p>
          <h2 className="mt-4 text-3xl font-semibold leading-[1.1] tracking-[-0.035em] text-[#F2F2F2] sm:text-4xl">
            Zero recipes. All focus.
          </h2>
        </div>

        <div className="lg:col-span-7 lg:col-start-6">
          <div className="space-y-5 text-[15px] leading-relaxed text-[#A1A1AA]">
            <p className="text-[#F2F2F2]">
              Yes, the first version of this app was actually called{' '}
              <span className="font-medium">Let’s Cook Together</span>. No, it
              never had a single recipe inside.
            </p>
            <p>
              It started as an inside joke about locking in. Not cooking dinner,
              cooking your goals. Sitting down with a friend at midnight, flipping
              a phone sideways, and saying “alright, let’s cook.” No fancy
              dashboards, no productivity lectures, just a calm black screen that
              told you how long you had left to finish the thing that mattered.
            </p>
            <p>
              For a long time, the only people who even knew it existed were my
              friends and a handful of nerdy colleagues. Everyone else who heard
              the name politely assumed I had built a recipe app. They were
              wrong, of course, though a few of them still ended up keeping that
              quiet black screen on their desks anyway.
            </p>
            <p>
              So I retired the joke name and rebuilt everything properly as{' '}
              <span className="font-medium text-[#F2F2F2]">Niyata</span>, from the
              Sanskrit word for steady and disciplined. The spirit stayed the
              same. Whether you are studying for an exam, writing your first
              book, shipping a project at 2 AM, or just trying to stay present
              for twenty-five honest minutes, this little black screen is here
              for one thing.
            </p>
            <p className="text-[#F2F2F2] font-medium">
              Put the distractions away. Let’s cook.
            </p>
          </div>

          {/* Simple timeline of versions */}
          <div className="mt-10 divide-y divide-white/[0.08] border-t border-b border-white/[0.08]">
            <div className="grid gap-2 py-5 sm:grid-cols-12 sm:gap-4">
              <span className="font-mono-ui text-xs text-[#6E6E74] sm:col-span-3">
                v1.0
              </span>
              <div className="sm:col-span-9">
                <p className="text-sm font-medium text-[#F2F2F2]">
                  Let’s Cook Together
                </p>
                <p className="mt-1 text-xs leading-relaxed text-[#8E8E94]">
                  Born from a late-night “lock in and build” joke. Zero recipes,
                  one stubbornly minimal black screen.
                </p>
              </div>
            </div>

            <div className="grid gap-2 py-5 sm:grid-cols-12 sm:gap-4">
              <span className="font-mono-ui text-xs text-[#F2F2F2] sm:col-span-3">
                v2.0
              </span>
              <div className="sm:col-span-9">
                <p className="text-sm font-medium text-[#F2F2F2]">Niyata</p>
                <p className="mt-1 text-xs leading-relaxed text-[#8E8E94]">
                  Grew up into a true everyday clock and Pomodoro focus timer,
                  rebuilt from scratch for steady, distraction-free work.
                </p>
              </div>
            </div>
          </div>

          {/* Developer sign-off */}
          <div className="mt-12 flex flex-col gap-7 pt-2 sm:flex-row sm:items-end sm:justify-between">
            <div>
              <p className="font-mono-ui text-[11px] tracking-[0.12em] text-[#6E6E74]">
                Shaped slowly, kept simple on purpose.
              </p>
              <div className="mt-4 flex items-center gap-3.5">
                <span
                  aria-hidden="true"
                  className="inline-flex h-10 w-10 shrink-0 items-center justify-center rounded-full border border-white/16 bg-white/[0.03] font-mono-ui text-xs font-medium tracking-[0.08em] text-[#F2F2F2]"
                >
                  SG
                </span>
                <div>
                  <p className="text-base font-medium tracking-[-0.015em] text-[#F2F2F2]">
                    Shaijo George
                  </p>
                  <p className="text-xs text-[#7E7E84]">
                    Designer &amp; developer behind Niyata
                  </p>
                </div>
              </div>
            </div>

            <a
              href="https://shaijogeorge.vercel.app/"
              target="_blank"
              rel="noreferrer"
              className="group inline-flex w-fit items-center gap-2 border-b border-white/25 pb-1.5 text-sm font-medium text-[#E4E4E7] transition-colors duration-200 hover:border-white hover:text-white"
            >
              <span>See what else I’m cooking</span>
              <ArrowUpRight className="h-4 w-4 text-[#8E8E94] transition-all duration-200 group-hover:translate-x-0.5 group-hover:-translate-y-0.5 group-hover:text-white" />
            </a>
          </div>
        </div>
      </div>
    </section>
  )
}
