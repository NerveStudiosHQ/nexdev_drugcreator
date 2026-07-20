import { useState } from 'react'
import { fetchNui } from '../lib/nui.js'
import {
  Card,
  Icon,
  NumberField,
  OutlineButton,
  PrimaryButton,
  Row,
  SelectField,
  Slider,
  StatusText,
  TextField,
  Toggle,
} from './controls.jsx'

const EMPTY = {
  name: '',
  label: '',
  item: '',
  price: 100,
  sellable: true,
  useAnim: 'none',
  effects: {
    sprint: 1.0,
    swim: 1.0,
    stamina: false,
    jump: false,
    lung: false,
    nightVision: false,
    thermal: false,
    drunk: false,
    duration: 60,
    stress: 0,
    hunger: 0,
    thirst: 0,
    armor: 0,
    health: 0,
    healthRegen: 0,
    damageResist: 0,
    screen: 'none',
    timecycle: 'none',
  },
  overdose: { enabled: false, maxUses: 5, window: 120, damage: 35 },
  recipe: { craftTime: 10, amount: 1, ingredients: [] },
}

function SectionLabel({ children }) {
  return (
    <h3 className="px-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-[#909296]">
      {children}
    </h3>
  )
}

export default function CreatorTab({ drugs, limits, screenEffects, timecycles, useAnims, onDrugsChanged, onPreview }) {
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
      overdose: { ...EMPTY.overdose, ...(drug.overdose || {}) },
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
    const payload = { ...form, recipe: form.recipe.ingredients.length > 0 ? form.recipe : null }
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
  const setOd = (key, value) => setForm((f) => ({ ...f, overdose: { ...f.overdose, [key]: value } }))
  const setRecipe = (key, value) => setForm((f) => ({ ...f, recipe: { ...f.recipe, [key]: value } }))
  const setIngredient = (i, key, value) =>
    setForm((f) => {
      const ingredients = [...f.recipe.ingredients]
      ingredients[i] = { ...ingredients[i], [key]: value }
      return { ...f, recipe: { ...f.recipe, ingredients } }
    })

  return (
    <div className="flex h-full min-h-0">
      {/* Drug list */}
      <div className="w-[204px] flex-shrink-0 overflow-y-auto border-r border-[#2c2e33] p-3">
        <OutlineButton
          small
          className="w-full mb-2"
          onClick={() => {
            setForm(EMPTY)
            setIsNew(true)
          }}
        >
          <Icon name="plus" className="w-3.5 h-3.5" strokeWidth={1.75} />
          New Drug
        </OutlineButton>
        <div className="flex flex-col gap-1">
          {drugs.map((d) => (
            <div
              key={d.name}
              onClick={() => edit(d)}
              className={`group flex items-center justify-between h-11 px-3 rounded-[8px] cursor-pointer transition-colors ${
                form.name === d.name && !isNew
                  ? 'bg-[#2c2e33] text-white'
                  : 'text-[#909296] hover:bg-[#25262b] hover:text-[#c1c2c5]'
              }`}
            >
              <div className="min-w-0">
                <p className="truncate text-[13px] font-medium leading-tight">{d.label}</p>
                <p className="truncate text-[10px] text-[#5c5f66] leading-tight">{d.item}</p>
              </div>
              <div
                onClick={(e) => {
                  e.stopPropagation()
                  remove(d.name)
                }}
                className="hidden flex-shrink-0 text-[#909296] hover:text-red-400 group-hover:block"
              >
                <Icon name="trash" className="w-3.5 h-3.5" strokeWidth={1.75} />
              </div>
            </div>
          ))}
        </div>
      </div>

      {/* Editor */}
      <div className="flex-1 overflow-y-auto [scrollbar-gutter:stable] px-5 pt-5 pb-4 flex flex-col gap-3 min-w-0">
        <StatusText status={status} />

        <SectionLabel>Identity</SectionLabel>
        <Card>
          <Row label="Unique name" hint="Internal id — locked after creation">
            <TextField
              value={form.name}
              disabled={!isNew}
              placeholder="nexdev_meth_bag"
              onChange={(v) => setForm((f) => ({ ...f, name: v }))}
            />
          </Row>
          <Row label="Label">
            <TextField
              value={form.label}
              placeholder="Bag of Meth"
              onChange={(v) => setForm((f) => ({ ...f, label: v }))}
            />
          </Row>
          <Row label="Inventory item" hint="Must exist in your framework's items">
            <TextField
              value={form.item}
              placeholder="meth_bag"
              onChange={(v) => setForm((f) => ({ ...f, item: v }))}
            />
          </Row>
          <Row label="Street price" hint="Base $ per unit when selling">
            <NumberField
              value={form.price}
              min={1}
              onChange={(v) => setForm((f) => ({ ...f, price: Math.max(1, v) }))}
            />
          </Row>
          <Row label="Sellable to NPCs">
            <Toggle checked={form.sellable} onChange={(v) => setForm((f) => ({ ...f, sellable: v }))} />
          </Row>
        </Card>

        <SectionLabel>Effects — movement</SectionLabel>
        <Card>
          <Row label="Duration" hint="How long all timed effects last">
            <Slider
              value={form.effects.duration}
              min={limits.duration.min}
              max={limits.duration.max}
              step={1}
              onChange={(v) => setFx('duration', v)}
              format={(v) => `${v}s`}
            />
          </Row>
          <Row label="Sprint speed">
            <Slider
              value={form.effects.sprint}
              min={limits.sprint.min}
              max={limits.sprint.max}
              step={0.01}
              onChange={(v) => setFx('sprint', v)}
              format={(v) => `${v.toFixed(2)}x`}
            />
          </Row>
          <Row label="Swim speed">
            <Slider
              value={form.effects.swim}
              min={limits.swim.min}
              max={limits.swim.max}
              step={0.01}
              onChange={(v) => setFx('swim', v)}
              format={(v) => `${v.toFixed(2)}x`}
            />
          </Row>
          <Row label="Infinite stamina">
            <Toggle checked={form.effects.stamina} onChange={(v) => setFx('stamina', v)} />
          </Row>
          <Row label="Super jump">
            <Toggle checked={form.effects.jump} onChange={(v) => setFx('jump', v)} />
          </Row>
          <Row label="Deep breath" hint="Breathe underwater for the duration">
            <Toggle checked={form.effects.lung} onChange={(v) => setFx('lung', v)} />
          </Row>
        </Card>

        <SectionLabel>Effects — vitals & combat</SectionLabel>
        <Card>
          <Row label="Armor" hint="Added instantly on use">
            <Slider value={form.effects.armor} min={0} max={limits.armor.max} step={1} onChange={(v) => setFx('armor', v)} />
          </Row>
          <Row label="Health" hint="Added instantly on use">
            <Slider value={form.effects.health} min={0} max={limits.health.max} step={1} onChange={(v) => setFx('health', v)} />
          </Row>
          <Row label="Health regen" hint="HP per second while active">
            <Slider
              value={form.effects.healthRegen}
              min={0}
              max={limits.healthRegen.max}
              step={0.5}
              onChange={(v) => setFx('healthRegen', v)}
              format={(v) => `${v}/s`}
            />
          </Row>
          <Row label="Damage resistance" hint="% less damage taken while active">
            <Slider
              value={form.effects.damageResist}
              min={0}
              max={limits.damageResist.max}
              step={1}
              onChange={(v) => setFx('damageResist', v)}
              format={(v) => `${v}%`}
            />
          </Row>
          <Row label="Stress relief">
            <Slider value={form.effects.stress} min={0} max={limits.stress.max} step={1} onChange={(v) => setFx('stress', v)} />
          </Row>
          <Row label="Hunger restore">
            <Slider value={form.effects.hunger} min={0} max={limits.hunger.max} step={1} onChange={(v) => setFx('hunger', v)} />
          </Row>
          <Row label="Thirst restore">
            <Slider value={form.effects.thirst} min={0} max={limits.thirst.max} step={1} onChange={(v) => setFx('thirst', v)} />
          </Row>
        </Card>

        <SectionLabel>Effects — visuals</SectionLabel>
        <Card>
          <Row label="Screen effect" hint="One-shot / looping AnimPostFX overlay">
            <SelectField value={form.effects.screen} onChange={(v) => setFx('screen', v)}>
              {screenEffects.map((fx) => (
                <option key={fx} value={fx}>
                  {fx}
                </option>
              ))}
            </SelectField>
          </Row>
          <Row label="Timecycle filter" hint="Persistent color grade for the duration">
            <SelectField value={form.effects.timecycle} onChange={(v) => setFx('timecycle', v)}>
              {timecycles.map((tc) => (
                <option key={tc} value={tc}>
                  {tc}
                </option>
              ))}
            </SelectField>
          </Row>
          <Row label="Night vision">
            <Toggle checked={form.effects.nightVision} onChange={(v) => setFx('nightVision', v)} />
          </Row>
          <Row label="Thermal vision">
            <Toggle checked={form.effects.thermal} onChange={(v) => setFx('thermal', v)} />
          </Row>
          <Row label="Drunk walk" hint="Wobbly movement + camera sway">
            <Toggle checked={form.effects.drunk} onChange={(v) => setFx('drunk', v)} />
          </Row>
          <Row label="Use animation" hint="Played when the item is consumed">
            <SelectField value={form.useAnim} onChange={(v) => setForm((f) => ({ ...f, useAnim: v }))}>
              {useAnims.map((a) => (
                <option key={a.id} value={a.id}>
                  {a.label}
                </option>
              ))}
            </SelectField>
          </Row>
          <Row label="Preview" hint="Panel fades while the effects play on you">
            <OutlineButton small onClick={() => onPreview(form.effects, form.useAnim)}>
              Preview Effects
            </OutlineButton>
          </Row>
        </Card>

        <SectionLabel>Overdose</SectionLabel>
        <Card>
          <Row label="Enable overdose" hint="Too many uses in the window collapses the player instead">
            <Toggle checked={form.overdose.enabled} onChange={(v) => setOd('enabled', v)} />
          </Row>
          {form.overdose.enabled && (
            <>
              <Row label="Max uses" hint="Uses allowed inside the window">
                <Slider
                  value={form.overdose.maxUses}
                  min={limits.odUses.min}
                  max={limits.odUses.max}
                  step={1}
                  onChange={(v) => setOd('maxUses', v)}
                />
              </Row>
              <Row label="Window">
                <Slider
                  value={form.overdose.window}
                  min={limits.odWindow.min}
                  max={limits.odWindow.max}
                  step={5}
                  onChange={(v) => setOd('window', v)}
                  format={(v) => `${v}s`}
                />
              </Row>
              <Row label="Damage" hint="HP lost during the overdose (never lethal by itself)">
                <Slider
                  value={form.overdose.damage}
                  min={limits.odDamage.min}
                  max={limits.odDamage.max}
                  step={1}
                  onChange={(v) => setOd('damage', v)}
                />
              </Row>
            </>
          )}
        </Card>

        <div className="flex items-center justify-between">
          <SectionLabel>Recipe — no ingredients = not craftable</SectionLabel>
          <OutlineButton
            small
            muted
            onClick={() => setRecipe('ingredients', [...form.recipe.ingredients, { item: '', count: 1 }])}
          >
            <Icon name="plus" className="w-3.5 h-3.5" strokeWidth={1.75} />
            Ingredient
          </OutlineButton>
        </div>
        <Card>
          <Row label="Craft time">
            <Slider
              value={form.recipe.craftTime}
              min={1}
              max={120}
              step={1}
              onChange={(v) => setRecipe('craftTime', v)}
              format={(v) => `${v}s`}
            />
          </Row>
          <Row label="Output amount">
            <NumberField value={form.recipe.amount} min={1} max={50} onChange={(v) => setRecipe('amount', Math.max(1, v))} />
          </Row>
          {form.recipe.ingredients.map((ing, i) => (
            <div key={i} className="flex items-center gap-2 py-2.5">
              <TextField
                value={ing.item}
                placeholder="item name"
                className="flex-1"
                onChange={(v) => setIngredient(i, 'item', v)}
              />
              <NumberField value={ing.count} min={1} max={100} className="w-[72px]" onChange={(v) => setIngredient(i, 'count', Math.max(1, v))} />
              <div
                onClick={() => setRecipe('ingredients', form.recipe.ingredients.filter((_, j) => j !== i))}
                className="flex h-9 w-9 items-center justify-center rounded-[8px] text-[#909296] cursor-pointer hover:bg-red-500/10 hover:text-red-400 transition-colors"
              >
                <Icon name="trash" className="w-4 h-4" strokeWidth={1.75} />
              </div>
            </div>
          ))}
        </Card>

        <PrimaryButton onClick={save} className="w-full">
          {isNew ? 'Create Drug' : 'Save Changes'}
        </PrimaryButton>
        <p className="px-1 pb-1 text-[12px] leading-relaxed text-[#909296]">
          All values are re-validated and clamped on the server.
        </p>
      </div>
    </div>
  )
}
