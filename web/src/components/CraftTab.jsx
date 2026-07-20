import { useEffect, useState } from 'react'

function maxCraftable(recipe, counts) {
  let max = Infinity
  for (const ing of recipe.ingredients) {
    max = Math.min(max, Math.floor((counts[ing.item] || 0) / ing.count))
  }
  return Number.isFinite(max) ? max : 0
}

function CycleProgress({ craft }) {
  const [pct, setPct] = useState(0)

  useEffect(() => {
    const id = setInterval(() => {
      const elapsed = Date.now() - craft.cycleStart
      setPct(Math.min(100, (elapsed / (craft.craftTime * 1000)) * 100))
    }, 100)
    return () => clearInterval(id)
  }, [craft.cycleStart, craft.craftTime])

  return (
    <div className="h-9 overflow-hidden rounded-lg bg-zinc-800">
      <div
        className="flex h-full items-center justify-center bg-emerald-500/30 text-xs font-medium whitespace-nowrap text-emerald-200 transition-all"
        style={{ width: `${pct}%` }}
      >
        {pct > 25 && (craft.auto ? `Auto · batch ${craft.made + 1}` : `${craft.made + 1} / ${craft.target}`)}
      </div>
    </div>
  )
}

export default function CraftTab({ drugs, counts, craft, onStart, onCancel }) {
  const craftable = drugs.filter((d) => d.recipe)
  const [qty, setQty] = useState({})
  const [error, setError] = useState(null)

  const start = async (drug, auto) => {
    if (craft.active) return
    setError(null)
    const res = await onStart(drug.name, {
      count: Math.max(1, qty[drug.name] || 1),
      auto,
    })
    if (res && !res.ok) {
      setError(res.error || 'Crafting failed')
      setTimeout(() => setError(null), 3000)
    }
  }

  if (craftable.length === 0) {
    return (
      <div className="flex h-full items-center justify-center text-sm text-zinc-500">
        No craftable drugs have been defined yet.
      </div>
    )
  }

  return (
    <div className="h-full overflow-y-auto p-6">
      {error && (
        <div className="mb-4 rounded-lg border border-red-500/30 bg-red-500/10 px-4 py-2 text-sm text-red-300">
          {error}
        </div>
      )}
      <div className="grid grid-cols-2 gap-4">
        {craftable.map((drug) => {
          const max = maxCraftable(drug.recipe, counts)
          const isCrafting = craft.active && craft.name === drug.name
          const amount = Math.min(Math.max(1, qty[drug.name] || 1), Math.max(1, max))

          return (
            <div
              key={drug.name}
              className={`rounded-xl border p-4 transition-colors ${
                isCrafting
                  ? 'border-emerald-400/40 bg-emerald-500/5'
                  : 'border-white/5 bg-zinc-900/60 hover:border-emerald-400/20'
              }`}
            >
              <div className="flex items-start justify-between">
                <div>
                  <h3 className="font-semibold text-white">{drug.label}</h3>
                  <p className="text-xs text-zinc-500">
                    yields {drug.recipe.amount}x · {drug.recipe.craftTime}s ·{' '}
                    <span className="text-emerald-400/80">${drug.price}/unit street</span>
                  </p>
                </div>
                <span
                  className={`rounded-md px-2 py-0.5 font-mono text-[10px] ${
                    max > 0 ? 'bg-emerald-500/15 text-emerald-300' : 'bg-zinc-800 text-zinc-500'
                  }`}
                >
                  max {max}
                </span>
              </div>

              <div className="mt-3 space-y-1">
                {drug.recipe.ingredients.map((ing, i) => {
                  const have = counts[ing.item] || 0
                  const enough = have >= ing.count
                  return (
                    <div key={i} className="flex justify-between text-xs">
                      <span className="text-zinc-400">{ing.item}</span>
                      <span className={`font-mono ${enough ? 'text-emerald-400/90' : 'text-red-400/90'}`}>
                        {have} / {ing.count}
                      </span>
                    </div>
                  )
                })}
              </div>

              <div className="mt-4">
                {isCrafting ? (
                  <div className="flex gap-2">
                    <div className="flex-1">
                      <CycleProgress craft={craft} />
                    </div>
                    <button
                      onClick={onCancel}
                      className="h-9 rounded-lg bg-red-500/15 px-3 text-xs font-medium text-red-300 transition-colors hover:bg-red-500/25"
                    >
                      Stop
                    </button>
                  </div>
                ) : (
                  <div className="flex gap-2">
                    <div className="flex h-9 items-center rounded-lg bg-zinc-800">
                      <button
                        onClick={() => setQty((q) => ({ ...q, [drug.name]: Math.max(1, amount - 1) }))}
                        className="h-full w-8 text-zinc-400 hover:text-white"
                      >
                        −
                      </button>
                      <span className="w-8 text-center font-mono text-sm text-white">{amount}</span>
                      <button
                        onClick={() => setQty((q) => ({ ...q, [drug.name]: Math.min(Math.max(1, max), amount + 1) }))}
                        className="h-full w-8 text-zinc-400 hover:text-white"
                      >
                        +
                      </button>
                    </div>
                    <button
                      onClick={() => start(drug, false)}
                      disabled={craft.active || max === 0}
                      className="h-9 flex-1 rounded-lg bg-emerald-500/15 text-sm font-medium text-emerald-300 transition-colors hover:bg-emerald-500/25 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      Craft
                    </button>
                    <button
                      onClick={() => start(drug, true)}
                      disabled={craft.active || max === 0}
                      title="Keeps crafting until you run out of ingredients"
                      className="h-9 rounded-lg bg-sky-500/15 px-3 text-sm font-medium text-sky-300 transition-colors hover:bg-sky-500/25 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      Auto
                    </button>
                  </div>
                )}
              </div>
            </div>
          )
        })}
      </div>
      <p className="mt-4 text-center text-[11px] text-zinc-600">
        Auto-craft pulls the required ingredients from your pockets each batch and stops when
        they run out, you walk away from the lab, or you press Stop.
      </p>
    </div>
  )
}
