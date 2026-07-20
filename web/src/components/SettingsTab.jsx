import { useState } from 'react'
import { fetchNui } from '../lib/nui.js'

const MODES = [
  {
    id: 'auto',
    label: 'Automatic',
    desc: 'The hand-to-hand starts on its own as soon as a buyer reaches you.',
  },
  {
    id: 'keypress',
    label: 'Key Press',
    desc: 'Press your interact key when a buyer is waiting in front of you.',
  },
  {
    id: 'target',
    label: 'Third Eye',
    desc: 'Use ox_target / qb-target on the buyer to start the exchange.',
  },
]

export default function SettingsTab({ keys, settings, onSaved }) {
  const [mode, setMode] = useState(settings.mode)
  const [key, setKey] = useState(settings.key)
  const [saved, setSaved] = useState(false)

  const save = async () => {
    await fetchNui('saveSettings', { mode, key })
    onSaved({ mode, key })
    setSaved(true)
    setTimeout(() => setSaved(false), 2000)
  }

  return (
    <div className="mx-auto h-full max-w-xl overflow-y-auto p-6">
      <h3 className="mb-3 text-xs font-semibold tracking-wider text-emerald-400/80 uppercase">
        Buyer interaction
      </h3>
      <div className="space-y-2">
        {MODES.map((m) => (
          <button
            key={m.id}
            onClick={() => setMode(m.id)}
            className={`w-full rounded-xl border p-4 text-left transition-colors ${
              mode === m.id
                ? 'border-emerald-400/40 bg-emerald-500/10'
                : 'border-white/5 bg-zinc-900/60 hover:border-white/15'
            }`}
          >
            <div className="flex items-center justify-between">
              <span className={`font-medium ${mode === m.id ? 'text-emerald-300' : 'text-zinc-200'}`}>
                {m.label}
              </span>
              {mode === m.id && <span className="text-emerald-400">●</span>}
            </div>
            <p className="mt-1 text-xs text-zinc-500">{m.desc}</p>
          </button>
        ))}
      </div>

      {mode === 'keypress' && (
        <div className="mt-5">
          <h3 className="mb-3 text-xs font-semibold tracking-wider text-emerald-400/80 uppercase">
            Interact key
          </h3>
          <div className="flex flex-wrap gap-2">
            {Object.keys(keys)
              .sort()
              .map((k) => (
                <button
                  key={k}
                  onClick={() => setKey(k)}
                  className={`h-10 w-10 rounded-lg border font-mono text-sm transition-colors ${
                    key === k
                      ? 'border-emerald-400/50 bg-emerald-500/20 text-emerald-300'
                      : 'border-white/10 bg-zinc-900 text-zinc-400 hover:border-white/25'
                  }`}
                >
                  {k}
                </button>
              ))}
          </div>
        </div>
      )}

      <button
        onClick={save}
        className="mt-6 w-full rounded-lg bg-emerald-500 py-2.5 text-sm font-semibold text-zinc-950 transition-colors hover:bg-emerald-400"
      >
        {saved ? 'Saved ✓' : 'Save Settings'}
      </button>
    </div>
  )
}
