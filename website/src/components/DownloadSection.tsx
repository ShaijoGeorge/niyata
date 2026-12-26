import { useState, type FormEvent } from 'react'
import { Check, Monitor, Smartphone } from 'lucide-react'

export function DownloadSection() {
  const [email, setEmail] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [done, setDone] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const handleSubmit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault()
    const trimmed = email.trim()
    if (!trimmed || !trimmed.includes('@') || !trimmed.includes('.')) {
      setError('Enter a valid email address.')
      return
    }

    setError(null)
    setSubmitting(true)

    try {
      const formData = new FormData(e.currentTarget)
      const params = new URLSearchParams()
      formData.forEach((value, key) => {
        if (typeof value === 'string') params.append(key, value)
      })

      const res = await fetch('/__forms.html', {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: params.toString(),
      })

      if (!res.ok) {
        throw new Error('Submission failed')
      }

      setDone(true)
      setEmail('')
    } catch {
      setError('Could not submit right now. Please try again.')
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <section
      id="download"
      className="mx-auto max-w-6xl border-t border-white/[0.06] px-6 py-28 sm:px-8 sm:py-36"
    >
      <div className="mx-auto flex max-w-2xl flex-col items-center text-center">
        <img
          src="/icon/splash_icon.png"
          alt="Niyata emblem"
          className="h-16 w-16 object-contain"
        />
        <h2 className="mt-8 text-4xl font-semibold tracking-[-0.04em] text-[#F2F2F2] sm:text-5xl">
          Put time on your desk.
        </h2>
        <p className="mt-4 max-w-md text-[15px] leading-relaxed text-[#8E8E94]">
          Niyata 2.0 is almost ready. Leave your email and we’ll send a single
          note the day it’s ready to download.
        </p>

        {done ? (
          <div className="mt-9 inline-flex items-center gap-2 rounded-full border border-white/18 bg-white/[0.04] px-5 py-3 text-sm text-[#F2F2F2]">
            <Check className="h-4 w-4" />
            You’re on the launch list.
          </div>
        ) : (
          <form
            name="launch-waitlist"
            method="POST"
            onSubmit={handleSubmit}
            noValidate
            className="mt-9 flex w-full max-w-md flex-col gap-2.5 sm:flex-row"
          >
            <input type="hidden" name="form-name" value="launch-waitlist" />
            <p hidden>
              <label>
                Leave this empty: <input name="bot-field" />
              </label>
            </p>
            <input
              type="email"
              name="email"
              value={email}
              onChange={(e) => {
                setEmail(e.target.value)
                if (error) setError(null)
              }}
              placeholder="you@example.com"
              aria-label="Email address"
              disabled={submitting}
              className="h-12 flex-1 rounded-full border border-white/14 bg-[#070709] px-5 text-sm text-[#F2F2F2] placeholder:text-[#525258] transition-colors focus:border-white/35 focus:outline-none disabled:opacity-60"
            />
            <button
              type="submit"
              disabled={submitting}
              className="h-12 shrink-0 cursor-pointer rounded-full bg-[#F2F2F2] px-6 text-xs font-semibold text-black transition-transform duration-150 hover:scale-[1.02] active:scale-[0.98] disabled:cursor-not-allowed disabled:opacity-60"
            >
              {submitting ? 'Sending...' : 'Notify me'}
            </button>
          </form>
        )}
        {error && <p className="mt-2.5 text-xs text-[#D4D4D8]">{error}</p>}

        <div className="mt-10 flex flex-wrap items-center justify-center gap-3">
          {[
            { label: 'Android (Google Play)', icon: Smartphone },
            { label: 'Windows (planned)', icon: Monitor },
          ].map(({ label, icon: Icon }) => (
            <span
              key={label}
              className="inline-flex items-center gap-1.5 rounded-full border border-white/[0.08] px-3.5 py-1.5 text-xs text-[#7E7E84]"
            >
              <Icon className="h-3.5 w-3.5 text-[#525258]" />
              {label}
            </span>
          ))}
        </div>
      </div>
    </section>
  )
}
