import { useMemo, useState } from 'react'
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
} from './controls.jsx'

export default function PickupsTab({ pickups, pickupModels, pickupAnims, drugs, onPickupsChanged }) {
  const [item, setItem] = useState('')
  const [model, setModel] = useState(pickupModels[0]?.model || 'none')
  const [anim, setAnim] = useState(pickupAnims[0]?.id || 'pick')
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
      anim,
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
  const animLabel = (a) => pickupAnims.find((x) => x.id === a)?.label || a

  return (
    <div className="flex flex-col gap-3 px-5 pt-5 pb-4">
      <Card>
        <Row label="Ingredient item" hint="The item players receive when gathering">
          <TextField value={item} list="known-ingredients" placeholder="weed_bud" onChange={setItem} />
          <datalist id="known-ingredients">
            {knownIngredients.map((ing) => (
              <option key={ing} value={ing} />
            ))}
          </datalist>
        </Row>
        {knownIngredients.length > 0 && (
          <div className="flex flex-wrap gap-1.5 py-2.5">
            {knownIngredients.map((ing) => (
              <div
                key={ing}
                onClick={() => setItem(ing)}
                className={`rounded-[6px] px-2 py-1 text-[11px] font-medium cursor-pointer transition-colors ${
                  item === ing
                    ? 'bg-white text-black'
                    : 'bg-[#141517] text-[#909296] hover:text-[#c1c2c5]'
                }`}
              >
                {ing}
              </div>
            ))}
          </div>
        )}
        <Row label="Prop" hint="'Marker only' draws a circle instead">
          <SelectField value={model} onChange={setModel}>
            {pickupModels.map((p) => (
              <option key={p.model} value={p.model}>
                {p.label}
              </option>
            ))}
          </SelectField>
        </Row>
        <Row label="Gather animation" hint="Played while the server-paced gather runs">
          <SelectField value={anim} onChange={setAnim}>
            {pickupAnims.map((a) => (
              <option key={a.id} value={a.id}>
                {a.label}
              </option>
            ))}
          </SelectField>
        </Row>
        <Row label="Amount" hint="Rolled per harvest (min – max)">
          <NumberField value={amountMin} min={1} max={100} className="w-[72px]" onChange={setAmountMin} />
          <span className="text-[#5c5f66]">–</span>
          <NumberField value={amountMax} min={1} max={100} className="w-[72px]" onChange={setAmountMax} />
        </Row>
        <Row label="Respawn" hint="Depleted for everyone until it respawns">
          <Slider value={respawn} min={5} max={600} step={5} onChange={setRespawn} format={(v) => `${v}s`} />
        </Row>
        <Row label="Gather time" hint="Enforced on the server">
          <Slider value={gatherTime} min={1} max={30} step={1} onChange={setGatherTime} format={(v) => `${v}s`} />
        </Row>
        <Row label="Interaction radius">
          <Slider value={radius} min={1.5} max={10} step={0.5} onChange={setRadius} format={(v) => `${v}m`} />
        </Row>
        <Row label="Place gather spot" hint="Stand where players should gather">
          <PrimaryButton small onClick={place}>
            <Icon name="pin" className="w-3.5 h-3.5" strokeWidth={1.75} />
            Place Here
          </PrimaryButton>
        </Row>
      </Card>
      <StatusText status={status} />

      <h3 className="px-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-[#909296]">
        Placed pickups ({pickups.length})
      </h3>
      {pickups.length === 0 ? (
        <p className="px-1 text-[12px] text-[#909296]">
          No gather spots placed yet. Place spots for recipe ingredients so players can collect
          them in the world.
        </p>
      ) : (
        <Card>
          {pickups.map((p) => (
            <Row
              key={p.id}
              label={
                <>
                  {p.item}
                  <span className="ml-2 text-[12px] font-normal text-[#909296]">
                    {p.amountMin === p.amountMax ? p.amountMin : `${p.amountMin}–${p.amountMax}`}x ·{' '}
                    {modelLabel(p.model)}
                  </span>
                </>
              }
              hint={`${p.coords.x.toFixed(1)}, ${p.coords.y.toFixed(1)}, ${p.coords.z.toFixed(1)} · respawn ${p.respawn}s · gather ${p.gatherTime}s · ${animLabel(p.anim)}`}
            >
              <OutlineButton small danger onClick={() => remove(p.id)}>
                <Icon name="trash" className="w-3.5 h-3.5" strokeWidth={1.75} />
                Delete
              </OutlineButton>
            </Row>
          ))}
        </Card>
      )}
    </div>
  )
}
