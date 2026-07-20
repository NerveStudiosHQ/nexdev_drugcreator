import { useState } from 'react'
import { fetchNui } from '../lib/nui.js'

export default function LabsTab({ labs, propModels, onLabsChanged }) {
  const [type, setType] = useState('prop')
  const [model, setModel] = useState(propModels[0]?.model || '')
  const [radius, setRadius] = useState(3)
  const [status, setStatus] = useState(null)

  const flash = (kind, text) => {
    setStatus({ kind, text })
    setTimeout(() => setStatus(null), 3000)
  }

  const place = async () => {
    const res = await fetchNui('addLab', { type, model, radius })
    if (res?.ok) {
      onLabsChanged(res.labs)
      flash('success', 'Lab placed at your position')
    } else {
      flash('error', res?.error || 'Placement failed')
    }
  }

  const remove = async (id) => {
    const res = await fetchNui('removeLab', { id })
    if (res?.ok) {
      onLabsChanged(res.labs)
      flash('success', 'Lab removed')
    } else {
      flash('error', res?.error || 'Delete failed')
    }
  }

  const modelLabel = (m) => propModels.find((p) => p.model === m)?.label || m

  return (
    <div className="flex h-full">
      {/* Placement */}
      <div className="w-80 shrink-0 overflow-y-auto border-r border-white/5 p-5">
        <h3 className="mb-3 text-xs font-semibold tracking-wider text-emerald-400/80 uppercase">
          Place a new lab
        </h3>

        <div className="mb-4 flex gap-2">
          {[
            { id: 'prop', label: '🛠 Table', desc: 'physical prop' },
            { id: 'circle', label: '⭕ Zone', desc: 'marker circle' },
          ].map((t) => (
            <button
              key={t.id}
              onClick={() => setType(t.id)}
              className={`flex-1 rounded-xl border p-3 text-left transition-colors ${
                type === t.id
                  ? 'border-emerald-400/40 bg-emerald-500/10'
                  : 'border-white/5 bg-zinc-900/60 hover:border-white/15'
              }`}
            >
              <p className={`text-sm font-medium ${type === t.id ? 'text-emerald-300' : 'text-zinc-200'}`}>
                {t.label}
              </p>
              <p className="mt-0.5 text-[10px] text-zinc-500">{t.desc}</p>
            </button>
          ))}
        </div>

        {type === 'prop' && (
          <label className="mb-4 block">
            <span className="mb-1 block text-xs text-zinc-400">Table model</span>
            <select
              value={model}
              onChange={(e) => setModel(e.target.value)}
              className="w-full rounded-lg border border-white/10 bg-zinc-900 px-3 py-2 text-sm text-white outline-none focus:border-emerald-400/40"
            >
              {propModels.map((p) => (
                <option key={p.model} value={p.model}>
                  {p.label}
                </option>
              ))}
            </select>
          </label>
        )}

        <label className="mb-5 block">
          <div className="mb-1 flex justify-between text-xs">
            <span className="text-zinc-400">Interaction radius</span>
            <span className="font-mono text-emerald-300">{radius}m</span>
          </div>
          <input
            type="range"
            min={2}
            max={10}
            step={0.5}
            value={radius}
            onChange={(e) => setRadius(parseFloat(e.target.value))}
            className="h-1.5 w-full cursor-pointer appearance-none rounded-full bg-zinc-800 accent-emerald-400"
          />
        </label>

        <button
          onClick={place}
          className="w-full rounded-lg bg-emerald-500 py-2.5 text-sm font-semibold text-zinc-950 transition-colors hover:bg-emerald-400"
        >
          Place At My Position
        </button>
        <p className="mt-2 text-[11px] text-zinc-600">
          Stand where you want the lab before placing — tables spawn just in front of you,
          facing your direction. The position is read server side.
        </p>

        {status && (
          <div
            className={`mt-3 rounded-lg px-3 py-2 text-xs ${
              status.kind === 'success'
                ? 'border border-emerald-500/30 bg-emerald-500/10 text-emerald-300'
                : 'border border-red-500/30 bg-red-500/10 text-red-300'
            }`}
          >
            {status.text}
          </div>
        )}
      </div>

      {/* Lab list */}
      <div className="flex-1 overflow-y-auto p-5">
        <h3 className="mb-3 text-xs font-semibold tracking-wider text-emerald-400/80 uppercase">
          Placed labs ({labs.length})
        </h3>
        {labs.length === 0 && (
          <p className="text-sm text-zinc-500">
            No labs placed yet. Players can only craft at a placed lab.
          </p>
        )}
        <div className="space-y-2">
          {labs.map((lab) => (
            <div
              key={lab.id}
              className="flex items-center justify-between rounded-xl border border-white/5 bg-zinc-900/60 px-4 py-3"
            >
              <div>
                <p className="text-sm text-zinc-200">
                  {lab.type === 'prop' ? `🛠 ${modelLabel(lab.model)}` : '⭕ Craft Zone'}
                </p>
                <p className="font-mono text-[11px] text-zinc-500">
                  {lab.coords.x.toFixed(1)}, {lab.coords.y.toFixed(1)}, {lab.coords.z.toFixed(1)} ·{' '}
                  {lab.radius}m
                </p>
              </div>
              <button
                onClick={() => remove(lab.id)}
                className="rounded-lg bg-red-500/10 px-3 py-1.5 text-xs font-medium text-red-300 transition-colors hover:bg-red-500/20"
              >
                Delete
              </button>
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}
