import { ArrowUpRight } from 'lucide-react'

export function DeveloperNoteSection() {
  return (
    <section
      id="story"
      className="mx-auto max-w-6xl border-t border-white/[0.06] px-6 py-24 sm:px-8 sm:py-28"
    >
      <div className="grid gap-10 lg:grid-cols-12 lg:gap-12">
        <div className="lg:col-span-4 lg:sticky lg:top-28 lg:self-start">
          <p className="font-mono-ui text-[11px] tracking-[0.2em] text-[#8A8A92]">
            FROM THE DEVELOPER
          </p>
          <h2 className="mt-4 text-3xl font-semibold leading-[1.1] tracking-[-0.035em] text-[#F2F2F2] sm:text-4xl">
            Zero recipes. All focus.
          </h2>
        </div>

        <div className="lg:col-span-7 lg:col-start-6">
          <div className="space-y-4 text-[15px] leading-relaxed text-[#A1A1AA]">
            <p className="text-[#F2F2F2]">
              Yes, the first version of this app was actually called{' '}
              <span className="font-medium">Let’s Cook Together</span>. No, it
              never had a single recipe inside. Someone once asked me how to
              make better biryani with it. I did not have the heart to tell them
              it was a clock.
            </p>
            <p>
              It started as an inside joke with a friend at 1 AM. Not cooking
              dinner, cooking our goals. We were tired of loud apps begging for
              attention, tired of streaks, badges, and guilt trips dressed up as
              productivity. So we flipped a phone sideways, turned the screen
              pitch black, and made a quiet pact: just finish the one thing that
              matters tonight.
            </p>
            <p>
              Somewhere along the way, that silly little screen stopped being a
              joke. It stayed on desks through hard exams, nervous job
              applications, sleepless deadlines, and dreams people were still
              afraid to say out loud. So I retired the goofy name and rebuilt it
              from scratch as{' '}
              <span className="font-medium text-[#F2F2F2]">
                Niyata (<span lang="hi">नियत</span>)
              </span>
              , from the Sanskrit word for steady and disciplined.
            </p>
            <p>
              You don’t need another noisy system promising to fix your life
              overnight. You just need one honest hour, a quiet room, and the
              courage to begin. Wherever you are starting from tonight, I am
              quietly rooting for you.
            </p>
            <p className="font-medium text-[#F2F2F2]">
              Put the distractions away. Let’s cook.
            </p>
          </div>

          {/* Side-by-side version timeline */}
          <div className="mt-8 grid gap-6 border-t border-b border-white/[0.08] py-5 sm:grid-cols-2">
            <div>
              <p className="font-mono-ui text-xs text-[#8A8A92]">v1.0</p>
              <p className="mt-1 text-sm font-medium text-[#F2F2F2]">
                Let’s Cook Together
              </p>
              <p className="mt-1 text-xs leading-relaxed text-[#8E8E94]">
                A late-night joke turned minimal black clock. Zero recipes.
              </p>
            </div>

            <div>
              <p className="font-mono-ui text-xs text-[#F2F2F2]">v2.0</p>
              <p className="mt-1 text-sm font-medium text-[#F2F2F2]">Niyata</p>
              <p className="mt-1 text-xs leading-relaxed text-[#8E8E94]">
                Rebuilt from scratch for steady, distraction-free focus.
              </p>
            </div>
          </div>

          {/* Developer sign-off */}
          <div className="mt-8 flex flex-col gap-5 sm:flex-row sm:items-center sm:justify-between">
            <div className="flex items-center gap-3.5">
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

            <a
              href="https://shaijogeorge.vercel.app/"
              target="_blank"
              rel="noopener noreferrer"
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
