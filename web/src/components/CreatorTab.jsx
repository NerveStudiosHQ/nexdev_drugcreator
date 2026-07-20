import { useState } from 'react'
import { fetchNui } from '../lib/nui.js'

const EMPTY = {
  name: '',
  label: '',
  item: '',
  price: 100,
  sellable: true,
  effects: {
    sprint: 1.0,
    stamina: false,
    duration: 60,
    stress: 0,
    hunger: 0,
    thirst: 0,
    armor: 0,
    health: 0,
    screen: 'none',
  },
  recipe: { craftTime: 10, amount: 1, ingredients: [] },
}

function Slider({ label, value, min, max, step = 1, onChange, suffix = '' }) {
  return (
    <label className="block">
      <div className="mb-1 flex justify-between text-xs">
        <span className="text-zinc-400">{label}</span>
        <span className="font-mono text-emerald-300">
          {value}
          {suffix}
        </span>
      </div>
      <input
        type="range"
        min={min}
        max={max}
        step={step}
        value={value}
        onChange={(e) => onChange(parseFloat(e.target.value))}
        className="h-1.5 w-full cursor-pointer appearance-none rounded-full bg-zinc-800 accent-emerald-400"
      />
    </label>
  )
}

export default function CreatorTab({ drugs, limits, screenEffects, onDrugsChanged }) {
  const [form, setForm] = useState(EMPTY)
  const [isNew, setIsNew] = useState(true)
  const [status, setStatus] = useState(null)

  const flash = (kind, text) => {
    setStatus({ kind, text })
    setTimeout(() => setStatus(null), 3000)
  }

  const edit = (drug) => {
    setForm({
      ...EMPTY,
      ...drug,
      effects: { ...EMPTY.effects, ...drug.effects },
      recipe: drug.recipe
        ? { ...drug.recipe, ingredients: [...drug.recipe.ingredients] }
        : { craftTime: 10, amount: 1, ingredients: [] },
    })
    setIsNew(false)
  }

  const save = async () => {
    if (!form.name || !form.label || !form.item) {
      flash('error', 'Name, label and item are required')
      return
    }
    const payload = {
      ...form,
      recipe: form.recipe.ingredients.length > 0 ? form.recipe : null,
    }
    const res = await fetchNui('saveDrug', payload)
    if (res?.ok) {
      onDrugsChanged(res.drugs)
      flash('success', `Saved ${form.label}`)
      setIsNew(false)
    } else {
      flash('error', res?.error || 'Save failed')
    }
  }

  const remove = async (name) => {
    const res = await fetchNui('deleteDrug', { name })
    if (res?.ok) {
      onDrugsChanged(res.drugs)
      if (form.name === name) {
        setForm(EMPTY)
        setIsNew(true)
      }
      flash('success', 'Deleted')
    } else {
      flash('error', res?.error || 'Delete failed')
    }
  }

  const setFx = (key, value) => setForm((f) => ({ ...f, effects: { ...f.effects, [key]: value } }))
  const setRecipe = (key, value) => setForm((f) => ({ ...f, recipe: { ...f.recipe, [key]: value } }))
  const setIngredient = (i, key, value) =>
    setForm((f) => {
      const ingredients = [...f.recipe.ingredients]
      ingredients[i] = { ...ingredients[i], [key]: value }
      return { ...f, recipe: { ...f.recipe, ingredients } }
    })

  return (
    <div className="flex h-full">
      {/* Drug list */}
      <div className="w-60 shrink-0 overflow-y-auto border-r border-white/5 p-3">
        <button
          onClick={() => {
            setForm(EMPTY)
            setIsNew(true)
          }}
          className="mb-3 w-full rounded-lg border border-dashed border-emerald-400/30 py-2 text-sm text-emerald-300 transition-colors hover:bg-emerald-500/10"
        >
          + New Drug
        </button>
        {drugs.map((d) => (
          <div
            key={d.name}
            onClick={() => edit(d)}
            className={`group mb-1 flex cursor-pointer items-center justify-between rounded-lg px-3 py-2 transition-colors ${
              form.name === d.name && !isNew ? 'bg-emerald-500/15' : 'hover:bg-zinc-900'
            }`}
          >
            <div className="min-w-0">
              <p className="truncate text-sm text-zinc-200">{d.label}</p>
              <p className="truncate font-mono text-[10px] text-zinc-500">{d.item}</p>
            </div>
            <button
              onClick={(e) => {
                e.stopPropagation()
                remove(d.name)
              }}
              className="hidden shrink-0 text-xs text-red-400/70 hover:text-red-400 group-hover:block"
            >
              ✕
            </button>
          </div>
        ))}
      </div>

      {/* Editor */}
      <div className="flex-1 overflow-y-auto p-5">
        {status && (
          <div
            className={`mb-3 rounded-lg px-4 py-2 text-sm ${
              status.kind === 'success'
                ? 'border border-emerald-500/30 bg-emerald-500/10 text-emerald-300'
                : 'border border-red-500/30 bg-red-500/10 text-red-300'
            }`}
          >
            {status.text}
          </div>
        )}

        <div className="grid grid-cols-2 gap-x-6 gap-y-4">
          {/* Identity */}
          <div className="col-span-2 grid grid-cols-3 gap-3">
            {[
              ['name', 'Unique name', 'nexdev_meth_bag', isNew],
              ['label', 'Label', 'Bag of Meth', true],
              ['item', 'Inventory item', 'meth_bag', true],
            ].map(([key, label, ph, editable]) => (
              <label key={key} className="block">
                <span className="mb-1 block text-xs text-zinc-400">{label}</span>
                <input
                  value={form[key]}
                  disabled={!editable}
                  placeholder={ph}
                  onChange={(e) => setForm((f) => ({ ...f, [key]: e.target.value }))}
                  className="w-full rounded-lg border border-white/10 bg-zinc-900 px-3 py-2 text-sm text-white placeholder-zinc-600 outline-none focus:border-emerald-400/40 disabled:opacity-50"
                />
              </label>
            ))}
          </div>

          <div className="flex items-end gap-4">
            <label className="block flex-1">
              <span className="mb-1 block text-xs text-zinc-400">Street price ($/unit)</span>
              <input
                type="number"
                min={1}
                value={form.price}
                onChange={(e) => setForm((f) => ({ ...f, price: parseInt(e.target.value) || 1 }))}
                className="w-full rounded-lg border border-white/10 bg-zinc-900 px-3 py-2 text-sm text-white outline-none focus:border-emerald-400/40"
              />
            </label>
            <label className="flex cursor-pointer items-center gap-2 pb-2 text-sm text-zinc-300">
              <input
                type="checkbox"
                checked={form.sellable}
                onChange={(e) => setForm((f) => ({ ...f, sellable: e.target.checked }))}
                className="h-4 w-4 accent-emerald-400"
              />
              Sellable to NPCs
            </label>
          </div>

          <label className="block">
            <span className="mb-1 block text-xs text-zinc-400">Screen effect</span>
            <select
              value={form.effects.screen}
              onChange={(e) => setFx('screen', e.target.value)}
              className="w-full rounded-lg border border-white/10 bg-zinc-900 px-3 py-2 text-sm text-white outline-none focus:border-emerald-400/40"
            >
              {screenEffects.map((fx) => (
                <option key={fx} value={fx}>
                  {fx}
                </option>
              ))}
            </select>
          </label>

          {/* Effects */}
          <div className="col-span-2">
            <h3 className="mb-3 text-xs font-semibold tracking-wider text-emerald-400/80 uppercase">
              Effects on use
            </h3>
            <div className="grid grid-cols-2 gap-x-6 gap-y-3">
              <Slider label="Sprint speed" value={form.effects.sprint} min={limits.sprint.min} max={limits.sprint.max} step={0.01} suffix="x" onChange={(v) => setFx('sprint', v)} />
              <Slider label="Duration" value={form.effects.duration} min={limits.duration.min} max={limits.duration.max} suffix="s" onChange={(v) => setFx('duration', v)} />
              <Slider label="Stress relief" value={form.effects.stress} min={0} max={limits.stress.max} onChange={(v) => setFx('stress', v)} />
              <Slider label="Hunger restore" value={form.effects.hunger} min={0} max={limits.hunger.max} onChange={(v) => setFx('hunger', v)} />
              <Slider label="Thirst restore" value={form.effects.thirst} min={0} max={limits.thirst.max} onChange={(v) => setFx('thirst', v)} />
              <Slider label="Armor" value={form.effects.armor} min={0} max={limits.armor.max} onChange={(v) => setFx('armor', v)} />
              <Slider label="Health" value={form.effects.health} min={0} max={limits.health.max} onChange={(v) => setFx('health', v)} />
              <label className="flex cursor-pointer items-center gap-2 self-end text-sm text-zinc-300">
                <input
                  type="checkbox"
                  checked={form.effects.stamina}
                  onChange={(e) => setFx('stamina', e.target.checked)}
                  className="h-4 w-4 accent-emerald-400"
                />
                Infinite stamina
              </label>
            </div>
          </div>

          {/* Recipe */}
          <div className="col-span-2">
            <div className="mb-3 flex items-center justify-between">
              <h3 className="text-xs font-semibold tracking-wider text-emerald-400/80 uppercase">
                Recipe <span className="text-zinc-500 normal-case">(no ingredients = not craftable)</span>
              </h3>
              <button
                onClick={() =>
                  setRecipe('ingredients', [...form.recipe.ingredients, { item: '', count: 1 }])
                }
                className="text-xs text-emerald-300 hover:text-emerald-200"
              >
                + Ingredient
              </button>
            </div>
            <div className="mb-3 grid grid-cols-2 gap-3">
              <label className="block">
                <span className="mb-1 block text-xs text-zinc-400">Craft time (s)</span>
                <input
                  type="number"
                  min={1}
                  value={form.recipe.craftTime}
                  onChange={(e) => setRecipe('craftTime', parseInt(e.target.value) || 1)}
                  className="w-full rounded-lg border border-white/10 bg-zinc-900 px-3 py-2 text-sm text-white outline-none focus:border-emerald-400/40"
                />
              </label>
              <label className="block">
                <span className="mb-1 block text-xs text-zinc-400">Output amount</span>
                <input
                  type="number"
                  min={1}
                  value={form.recipe.amount}
                  onChange={(e) => setRecipe('amount', parseInt(e.target.value) || 1)}
                  className="w-full rounded-lg border border-white/10 bg-zinc-900 px-3 py-2 text-sm text-white outline-none focus:border-emerald-400/40"
                />
              </label>
            </div>
            {form.recipe.ingredients.map((ing, i) => (
              <div key={i} className="mb-2 flex gap-2">
                <input
                  value={ing.item}
                  placeholder="item name"
                  onChange={(e) => setIngredient(i, 'item', e.target.value)}
                  className="flex-1 rounded-lg border border-white/10 bg-zinc-900 px-3 py-1.5 text-sm text-white placeholder-zinc-600 outline-none focus:border-emerald-400/40"
                />
                <input
                  type="number"
                  min={1}
                  value={ing.count}
                  onChange={(e) => setIngredient(i, 'count', parseInt(e.target.value) || 1)}
                  className="w-20 rounded-lg border border-white/10 bg-zinc-900 px-3 py-1.5 text-sm text-white outline-none focus:border-emerald-400/40"
                />
                <button
                  onClick={() =>
                    setRecipe(
                      'ingredients',
                      form.recipe.ingredients.filter((_, j) => j !== i),
                    )
                  }
                  className="w-8 rounded-lg text-red-400/70 hover:bg-red-500/10 hover:text-red-400"
                >
                  ✕
                </button>
              </div>
            ))}
          </div>
        </div>

        <button
          onClick={save}
          className="mt-5 w-full rounded-lg bg-emerald-500 py-2.5 text-sm font-semibold text-zinc-950 transition-colors hover:bg-emerald-400"
        >
          {isNew ? 'Create Drug' : 'Save Changes'}
        </button>
        <p className="mt-2 text-center text-[11px] text-zinc-600">
          The inventory item must already exist in your framework's item list. All values are
          re-validated and clamped on the server.
        </p>
      </div>
    </div>
  )
}
