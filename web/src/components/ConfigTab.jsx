import { useState } from 'react'
import { fetchNui } from '../lib/nui.js'
import {
  Card,
  PrimaryButton,
  Row,
  SelectField,
  Slider,
  StatusText,
  TextField,
  Toggle,
} from './controls.jsx'

// Schema-driven admin config: the server sends field definitions (type,
// bounds, defaults) and re-validates everything on save — this tab is just a
// renderer, so new settings added to the server schema appear automatically.
export default function ConfigTab({ schema, values, onSaved }) {
  const [form, setForm] = useState(values || {})
  const [status, setStatus] = useState(null)

  const set = (key, value) => setForm((f) => ({ ...f, [key]: value }))

  const save = async () => {
    const res = await fetchNui('saveConfig', form)
    if (res?.ok) {
      setForm(res.values)
      onSaved(res.values)
      setStatus({ kind: 'success', text: 'Config saved — applied live to everyone' })
    } else {
      setStatus({ kind: 'error', text: res?.error || 'Save failed' })
    }
    setTimeout(() => setStatus(null), 3000)
  }

  const renderField = (field) => {
    const value = form[field.key] ?? field.default
    switch (field.type) {
      case 'number':
        return (
          <Slider
            value={Number(value) || field.min}
            min={field.min}
            max={field.max}
            step={field.step || 1}
            onChange={(v) => set(field.key, v)}
            format={(v) => `${field.step && field.step < 1 ? v.toFixed(2) : v}${field.unit || ''}`}
          />
        )
      case 'toggle':
        return <Toggle checked={value === true} onChange={(v) => set(field.key, v)} />
      case 'enum':
        return (
          <SelectField value={value} onChange={(v) => set(field.key, v)} className="w-[180px]">
            {field.options.map((o) => (
              <option key={o} value={o}>
                {o}
              </option>
            ))}
          </SelectField>
        )
      case 'text':
        return <TextField value={value} onChange={(v) => set(field.key, v)} className="w-[180px]" />
      default:
        return null
    }
  }

  if (!schema) {
    return (
      <div className="flex h-full items-center justify-center text-[13px] text-[#909296]">
        Config unavailable.
      </div>
    )
  }

  return (
    <div className="flex flex-col gap-3 px-5 pt-5 pb-4">
      <p className="px-1 text-[12px] leading-relaxed text-[#909296]">
        Everything here applies live to all players and persists across restarts — no config
        file edits needed. Values are validated and clamped on the server.
      </p>
      <StatusText status={status} />

      {schema.map((group) => (
        <div key={group.group} className="flex flex-col gap-3">
          <h3 className="px-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-[#909296]">
            {group.group}
          </h3>
          <Card>
            {group.fields.map((field) => (
              <Row key={field.key} label={field.label} hint={field.hint}>
                {renderField(field)}
              </Row>
            ))}
          </Card>
        </div>
      ))}

      <PrimaryButton onClick={save} className="w-full">
        Save Config
      </PrimaryButton>
    </div>
  )
}
