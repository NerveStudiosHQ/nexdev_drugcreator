import { useMemo, useState } from 'react'
import { fetchNui } from '../lib/nui.js'

export default function PickupsTab({ pickups, pickupModels, drugs, onPickupsChanged }) {
  const [item, setItem] = useState('')
  const [model, setModel] = useState(pickupModels[0]?.model || 'none')
  const [amountMin, setAmountMin] = useState(1)
  const [amountMax, setAmountMax] = useState(3)
  const [respawn, setRespawn] = useState(60)
  const [gatherTime, setGatherTime] = useState(3)
  const [radius, setRadius] = useState(2.5)
  const [status, setStatus] = useState(null)

  // Every ingredient referenced by a recipe — offered as quick suggestions.
  const knownIngredients = useMemo(() => {
    const set = new Set()
    for (const d of drugs) {
      if (d.recipe) for (const ing of d.recipe.ingredients) set.add(ing.item)
    }
    return [...set].sort()
  }, [drugs])

  const flash = (kind, text) => {
    setStatus({ kind, text })
    setTimeout(() => setStatus(null), 3000)
  }

  const place = async () => {
    if (!item.trim()) {
      flash('error', 'Pick an ingredient item first')
      return
    }
    const res = await fetchNui('addPickup', {
      item: item.trim(),
      model,
      amountMin,
      amountMax: Math.max(amountMin, amountMax),
      respawn,
      gatherTime,
      radius,
    })
    if (res?.ok) {
      onPickupsChanged(res.pickups)
      flash('success', 'Pickup placed at your position')
    } else {
      flash('error', res?.error || 'Placement failed')
    }
  }

  const remove = async (id) => {
    const res = await fetchNui('removePickup', { id })
    if (res?.ok) {
      onPickupsChanged(res.pickups)
      flash('success', 'Pickup removed')
    } else {
      flash('error', res?.error || 'Delete failed')
    }
  }

  const modelLabel = (m) => pickupModels.find((p) => p.model === m)?.label || m

  const numField = (label, value, setter, min, max, suffix) => (
    <label className="block">
      <span className="mb-1 block text-xs text-zinc-400">
        {label} {suffix && <span className="text-zinc-600">({suffix})</span>}
      </span>
      <input
        type="number"
        min={min}
        max={max}
        value={value}
        onChange={(e) => setter(Math.max(min, Math.min(max, parseInt(e.target.value) || min)))}
        className="w-full rounded-lg border border-white/10 bg-zinc-900 px-3 py-2 text-sm text-white outline-none focus:border-emerald-400/40"
      />
    </label>
  )

  return (
    <div className="flex h-full">
      {/* Placement */}
      <div className="w-80 shrink-0 overflow-y-auto border-r border-white/5 p-5">
        <h3 className="mb-3 text-xs font-semibold tracking-wider text-emerald-400/80 uppercase">
          Place a gather spot
        </h3>

        <label className="mb-3 block">
          <span className="mb-1 block text-xs text-zinc-400">Ingredient item</span>
          <input
            value={item}
            list="known-ingredients"
            placeholder="weed_bud"
            onChange={(e) => setItem(e.target.value)}
            className="w-full rounded-lg border border-white/10 bg-zinc-900 px-3 py-2 text-sm text-white placeholder-zinc-600 outline-none focus:border-emerald-400/40"
          />
          <datalist id="known-ingredients">
            {knownIngredients.map((ing) => (
              <option key={ing} value={ing} />
            ))}
          </datalist>
        </label>
        {knownIngredients.length > 0 && (
          <div className="mb-3 flex flex-wrap gap-1">
            {knownIngredients.map((ing) => (
              <button
                key={ing}
                onClick={() => setItem(ing)}
                className={`rounded-md px-2 py-0.5 font-mono text-[10px] transition-colors ${
                  item === ing
                    ? 'bg-emerald-500/20 text-emerald-300'
                    : 'bg-zinc-800 text-zinc-400 hover:text-zinc-200'
                }`}
              >
                {ing}
              </button>
            ))}
          </div>
        )}

        <label className="mb-3 block">
          <span className="mb-1 block text-xs text-zinc-400">Prop</span>
          <select
            value={model}
            onChange={(e) => setModel(e.target.value)}
            className="w-full rounded-lg border border-white/10 bg-zinc-900 px-3 py-2 text-sm text-white outline-none focus:border-emerald-400/40"
          >
            {pickupModels.map((p) => (
              <option key={p.model} value={p.model}>
                {p.label}
              </option>
            ))}
          </select>
        </label>

        <div className="mb-3 grid grid-cols-2 gap-3">
          {numField('Min amount', amountMin, setAmountMin, 1, 100)}
          {numField('Max amount', amountMax, setAmountMax, 1, 100)}
          {numField('Respawn', respawn, setRespawn, 5, 3600, 'sec')}
          {numField('Gather time', gatherTime, setGatherTime, 1, 30, 'sec')}
        </div>

        <label className="mb-5 block">
          <div className="mb-1 flex justify-between text-xs">
            <span className="text-zinc-400">Interaction radius</span>
            <span className="font-mono text-emerald-300">{radius}m</span>
          </div>
          <input
            type="range"
            min={1.5}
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
          Stand where players should gather. After a pickup, the spot is depleted for everyone
          until it respawns. Position is read server side.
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

      {/* Pickup list */}
      <div className="flex-1 overflow-y-auto p-5">
        <h3 className="mb-3 text-xs font-semibold tracking-wider text-emerald-400/80 uppercase">
          Placed pickups ({pickups.length})
        </h3>
        {pickups.length === 0 && (
          <p className="text-sm text-zinc-500">
            No gather spots placed yet. Place spots for recipe ingredients so players can
            collect them in the world.
          </p>
        )}
        <div className="space-y-2">
          {pickups.map((p) => (
            <div
              key={p.id}
              className="flex items-center justify-between rounded-xl border border-white/5 bg-zinc-900/60 px-4 py-3"
            >
              <div>
                <p className="text-sm text-zinc-200">
                  🌿 <span className="font-mono text-emerald-300">{p.item}</span>
                  <span className="ml-2 text-xs text-zinc-500">
                    {p.amountMin === p.amountMax ? p.amountMin : `${p.amountMin}–${p.amountMax}`}x ·{' '}
                    {modelLabel(p.model)}
                  </span>
                </p>
                <p className="font-mono text-[11px] text-zinc-500">
                  {p.coords.x.toFixed(1)}, {p.coords.y.toFixed(1)}, {p.coords.z.toFixed(1)} ·{' '}
                  respawn {p.respawn}s · gather {p.gatherTime}s
                </p>
              </div>
              <button
                onClick={() => remove(p.id)}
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
