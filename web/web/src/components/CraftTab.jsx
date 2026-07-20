import { useEffect, useState } from 'react'
import { Icon, OutlineButton, PrimaryButton, StatusText, Stepper } from './controls.jsx'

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
    <div className="relative h-9 flex-1 overflow-hidden rounded-[8px] bg-[#141517] border border-[#373a40]">
      <div className="absolute inset-y-0 left-0 bg-white/[0.85] transition-all" style={{ width: `${pct}%` }} />
      <div className="absolute inset-0 flex items-center justify-center text-[12px] font-semibold mix-blend-difference text-white">
        {craft.auto ? `Auto · batch ${craft.made + 1}` : `${craft.made + 1} / ${craft.target}`}
      </div>
    </div>
  )
}

export default function CraftTab({ drugs, counts, craft, onStart, onCancel }) {
  const craftable = drugs.filter((d) => d.recipe)
  const [qty, setQty] = useState({})
  const [status, setStatus] = useState(null)

  const start = async (drug, auto) => {
    if (craft.active) return
    setStatus(null)
    const res = await onStart(drug.name, { count: Math.max(1, qty[drug.name] || 1), auto })
    if (res && !res.ok) {
      setStatus({ kind: 'error', text: res.error || 'Crafting failed' })
      setTimeout(() => setStatus(null), 3000)
    }
  }

  if (craftable.length === 0) {
    return (
      <div className="flex h-full items-center justify-center text-[13px] text-[#909296]">
        No craftable drugs have been defined yet.
      </div>
    )
  }

  return (
    <div className="flex flex-col gap-3 px-5 pt-5 pb-4">
      <StatusText status={status} />
      <div className="grid grid-cols-2 gap-3">
        {craftable.map((drug) => {
          const max = maxCraftable(drug.recipe, counts)
          const isCrafting = craft.active && craft.name === drug.name
          const amount = Math.min(Math.max(1, qty[drug.name] || 1), Math.max(1, max))

          return (
            <div
              key={drug.name}
              className={`rounded-[8px] border bg-[#25262b] p-4 transition-colors ${
                isCrafting ? 'border-white/40' : 'border-[#373a40]'
              }`}
            >
              <div className="flex items-start justify-between gap-2">
                <div className="min-w-0">
                  <h3 className="text-[14px] font-semibold text-white truncate">{drug.label}</h3>
                  <p className="text-[12px] text-[#909296]">
                    yields {drug.recipe.amount}x · {drug.recipe.craftTime}s · ${drug.price}/unit
                  </p>
                </div>
                <span
                  className={`rounded-[6px] px-2 py-0.5 text-[11px] font-medium tabular-nums flex-shrink-0 ${
                    max > 0 ? 'bg-[#2c2e33] text-white' : 'bg-[#141517] text-[#5c5f66]'
                  }`}
                >
                  max {max}
                </span>
              </div>

              <div className="mt-3 space-y-1 border-t border-[#2c2e33] pt-2.5">
                {drug.recipe.ingredients.map((ing, i) => {
                  const have = counts[ing.item] || 0
                  const enough = have >= ing.count
                  return (
                    <div key={i} className="flex justify-between text-[12px]">
                      <span className="text-[#909296]">{ing.item}</span>
                      <span className={`tabular-nums font-medium ${enough ? 'text-[#c1c2c5]' : 'text-red-400/90'}`}>
                        {have} / {ing.count}
                      </span>
                    </div>
                  )
                })}
              </div>

              <div className="mt-3.5">
                {isCrafting ? (
                  <div className="flex gap-2">
                    <CycleProgress craft={craft} />
                    <OutlineButton small danger onClick={onCancel}>
                      <Icon name="stop" className="w-3.5 h-3.5" strokeWidth={1.75} />
                      Stop
                    </OutlineButton>
                  </div>
                ) : (
                  <div className="flex gap-2">
                    <Stepper
                      value={amount}
                      min={1}
                      max={Math.max(1, max)}
                      onChange={(v) => setQty((q) => ({ ...q, [drug.name]: v }))}
                    />
                    <PrimaryButton
                      small
                      className="flex-1"
                      disabled={craft.active || max === 0}
                      onClick={() => start(drug, false)}
                    >
                      Craft
                    </PrimaryButton>
                    <OutlineButton small disabled={craft.active || max === 0} onClick={() => start(drug, true)}>
                      Auto
                    </OutlineButton>
                  </div>
                )}
              </div>
            </div>
          )
        })}
      </div>
      <p className="px-1 text-[12px] leading-relaxed text-[#909296]">
        Auto-craft pulls the required ingredients from your pockets each batch and stops when they
        run out, you walk away from the lab, or you press Stop.
      </p>
    </div>
  )
}
