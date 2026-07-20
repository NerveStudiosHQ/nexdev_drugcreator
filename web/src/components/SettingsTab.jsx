import { useState } from 'react'
import { fetchNui } from '../lib/nui.js'
import { Card, PrimaryButton, Row, Segmented } from './controls.jsx'

const MODE_DESC = {
  auto: 'The hand-to-hand starts on its own as soon as a buyer reaches you.',
  keypress: 'Press your interact key when a buyer is waiting in front of you.',
  target: 'Use ox_target / qb-target on the buyer to start the exchange.',
}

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
    <div className="flex flex-col gap-3 px-5 pt-5 pb-4">
      <h3 className="px-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-[#909296]">
        Buyer interaction
      </h3>
      <Segmented
        value={mode}
        onChange={setMode}
        options={[
          { value: 'auto', label: 'Automatic' },
          { value: 'keypress', label: 'Key Press' },
          { value: 'target', label: 'Third Eye' },
        ]}
      />
      <p className="px-1 text-[12px] leading-relaxed text-[#909296]">{MODE_DESC[mode]}</p>

      {mode === 'keypress' && (
        <Card>
          <Row label="Interact key" hint="Used when a buyer is waiting in front of you">
            <div className="flex flex-wrap justify-end gap-1.5 max-w-[320px]">
              {Object.keys(keys)
                .sort()
                .map((k) => (
                  <div
                    key={k}
                    onClick={() => setKey(k)}
                    className={`flex h-9 w-9 items-center justify-center rounded-[8px] text-[13px] font-semibold cursor-pointer transition-colors ${
                      key === k
                        ? 'bg-white text-black'
                        : 'bg-[#141517] border border-[#373a40] text-[#909296] hover:text-white hover:border-white/30'
                    }`}
                  >
                    {k}
                  </div>
                ))}
            </div>
          </Row>
        </Card>
      )}

      <PrimaryButton onClick={save} className="w-full">
        {saved ? 'Saved' : 'Save Settings'}
      </PrimaryButton>
    </div>
  )
}
