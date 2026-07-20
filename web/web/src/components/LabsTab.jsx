import { useState } from 'react'
import { fetchNui } from '../lib/nui.js'
import {
  Card,
  Icon,
  OutlineButton,
  PrimaryButton,
  Row,
  Segmented,
  SelectField,
  Slider,
  StatusText,
} from './controls.jsx'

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
    <div className="flex flex-col gap-3 px-5 pt-5 pb-4">
      <Segmented
        value={type}
        onChange={setType}
        options={[
          { value: 'prop', label: 'Table Prop' },
          { value: 'circle', label: 'Marker Zone' },
        ]}
      />
      <p className="px-1 text-[12px] leading-relaxed text-[#909296]">
        {type === 'prop'
          ? 'Spawns a physical table just in front of you, facing your direction.'
          : 'Draws a marker circle at your position — no prop.'}
      </p>

      <Card>
        {type === 'prop' && (
          <Row label="Table model">
            <SelectField value={model} onChange={setModel}>
              {propModels.map((p) => (
                <option key={p.model} value={p.model}>
                  {p.label}
                </option>
              ))}
            </SelectField>
          </Row>
        )}
        <Row label="Interaction radius" hint="How close players must be to craft">
          <Slider value={radius} min={2} max={10} step={0.5} onChange={setRadius} format={(v) => `${v}m`} />
        </Row>
        <Row label="Place lab" hint="Stand where you want it — position is read server side">
          <PrimaryButton small onClick={place}>
            <Icon name="pin" className="w-3.5 h-3.5" strokeWidth={1.75} />
            Place Here
          </PrimaryButton>
        </Row>
      </Card>
      <StatusText status={status} />

      <h3 className="px-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-[#909296]">
        Placed labs ({labs.length})
      </h3>
      {labs.length === 0 ? (
        <p className="px-1 text-[12px] text-[#909296]">
          No labs placed yet. Players can only craft at a placed lab.
        </p>
      ) : (
        <Card>
          {labs.map((lab) => (
            <Row
              key={lab.id}
              label={lab.type === 'prop' ? modelLabel(lab.model) : 'Marker Zone'}
              hint={`${lab.coords.x.toFixed(1)}, ${lab.coords.y.toFixed(1)}, ${lab.coords.z.toFixed(1)} · ${lab.radius}m`}
            >
              <OutlineButton small danger onClick={() => remove(lab.id)}>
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
