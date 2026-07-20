import { useCallback, useEffect, useState } from 'react'
import { fetchNui, useNuiEvent } from './lib/nui.js'
import CraftTab from './components/CraftTab.jsx'
import CreatorTab from './components/CreatorTab.jsx'
import LabsTab from './components/LabsTab.jsx'
import PickupsTab from './components/PickupsTab.jsx'
import SettingsTab from './components/SettingsTab.jsx'
import SellHud from './components/SellHud.jsx'

const IDLE_CRAFT = { active: false, name: null, made: 0, target: 0, auto: false, craftTime: 0, cycleStart: 0 }

export default function App() {
  const [visible, setVisible] = useState(false)
  const [tab, setTab] = useState('craft')
  const [data, setData] = useState(null)
  const [playerSettings, setPlayerSettings] = useState({ mode: 'auto', key: 'E' })
  const [craft, setCraft] = useState(IDLE_CRAFT)

  const [sell, setSell] = useState({ active: false, sales: 0, earned: 0, warn: false, mode: 'auto' })
  const [offer, setOffer] = useState(null)
  const [toast, setToast] = useState(null)
  const [effect, setEffect] = useState(null)

  const close = useCallback(() => {
    setVisible(false)
    fetchNui('close')
  }, [])

  useNuiEvent(
    useCallback((msg) => {
      switch (msg.action) {
        case 'open':
          setData(msg.data)
          setPlayerSettings(msg.playerSettings || { mode: 'auto', key: 'E' })
          setTab(msg.tab === 'creator' && msg.data?.isAdmin ? 'creator' : msg.tab || 'craft')
          setVisible(true)
          break
        case 'close':
          setVisible(false)
          break
        case 'craftProgress':
          setCraft((c) => ({
            ...c,
            active: true,
            name: msg.data.name,
            made: msg.data.made,
            target: msg.data.target,
            cycleStart: Date.now(),
          }))
          setData((d) => (d ? { ...d, ingredientCounts: msg.data.counts } : d))
          break
        case 'craftEnd':
          setCraft(IDLE_CRAFT)
          setData((d) => (d ? { ...d, ingredientCounts: msg.data.counts } : d))
          break
        case 'labsUpdated':
          setData((d) => (d ? { ...d, labs: msg.labs } : d))
          break
        case 'pickupsUpdated':
          setData((d) => (d ? { ...d, pickups: msg.pickups } : d))
          break
        case 'sellStart':
          setSell({ active: true, sales: 0, earned: 0, warn: false, mode: msg.mode })
          break
        case 'sellStop':
          setSell((s) => ({ ...s, active: false, warn: false }))
          setOffer(null)
          break
        case 'sellWarn':
          setSell((s) => ({ ...s, warn: msg.warn }))
          break
        case 'sellOffer':
          setOffer({ label: msg.label, amount: msg.amount, price: msg.price })
          break
        case 'sellResult':
          setOffer(null)
          if (msg.sold) {
            setSell((s) => ({ ...s, sales: msg.sales, earned: msg.earned }))
            setToast({ kind: 'success', text: `Sold for $${msg.price.toLocaleString()}` })
          } else {
            setToast({ kind: 'error', text: msg.reason || 'The deal fell through' })
          }
          setTimeout(() => setToast(null), 3500)
          break
        case 'effectStart':
          setEffect({ label: msg.label, endsAt: Date.now() + msg.duration * 1000 })
          break
        case 'effectEnd':
          setEffect(null)
          break
        default:
          break
      }
    }, []),
  )

  useEffect(() => {
    const onKey = (e) => {
      if (e.key === 'Escape' && visible) close()
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [visible, close])

  const startCraft = useCallback(async (name, opts) => {
    const res = await fetchNui('craftDrug', { name, ...opts })
    if (res?.ok) {
      setCraft({
        active: true,
        name,
        made: 0,
        target: res.target,
        auto: res.auto,
        craftTime: res.craftTime,
        cycleStart: Date.now(),
      })
    }
    return res
  }, [])

  const cancelCraft = useCallback(() => fetchNui('cancelCraft'), [])

  const tabs = [
    { id: 'craft', label: 'Craft', show: true },
    { id: 'creator', label: 'Creator', show: data?.isAdmin },
    { id: 'labs', label: 'Labs', show: data?.isAdmin },
    { id: 'pickups', label: 'Pickups', show: data?.isAdmin },
    { id: 'settings', label: 'Settings', show: data?.allowOverride },
  ].filter((t) => t.show)

  return (
    <div className="h-full w-full">
      <SellHud sell={sell} offer={offer} toast={toast} effect={effect} />

      {visible && data && (
        <div className="flex h-full items-center justify-center">
          <div className="animate-pop-in flex h-[620px] w-[880px] flex-col overflow-hidden rounded-2xl border border-emerald-400/20 bg-zinc-950/95 shadow-2xl shadow-black/60 backdrop-blur">
            {/* Header */}
            <div className="flex items-center justify-between border-b border-white/5 px-6 py-4">
              <div className="flex items-center gap-3">
                <div className="flex h-9 w-9 items-center justify-center rounded-lg bg-emerald-500/15 text-lg">
                  🧪
                </div>
                <div>
                  <h1 className="text-base font-semibold text-white">Drug Lab</h1>
                  <p className="text-xs text-zinc-500">
                    {data.isAdmin ? 'Administrator access' : 'Underground chemistry'}
                  </p>
                </div>
              </div>
              <div className="flex items-center gap-2">
                <nav className="flex gap-1 rounded-lg bg-zinc-900 p-1">
                  {tabs.map((t) => (
                    <button
                      key={t.id}
                      onClick={() => setTab(t.id)}
                      className={`rounded-md px-4 py-1.5 text-sm font-medium transition-colors ${
                        tab === t.id
                          ? 'bg-emerald-500/20 text-emerald-300'
                          : 'text-zinc-400 hover:text-zinc-200'
                      }`}
                    >
                      {t.label}
                    </button>
                  ))}
                </nav>
                <button
                  onClick={close}
                  className="ml-2 flex h-8 w-8 items-center justify-center rounded-lg text-zinc-500 transition-colors hover:bg-red-500/15 hover:text-red-400"
                >
                  ✕
                </button>
              </div>
            </div>

            {/* Body */}
            <div className="min-h-0 flex-1">
              {tab === 'craft' && (
                <CraftTab
                  drugs={data.drugs}
                  counts={data.ingredientCounts || {}}
                  craft={craft}
                  onStart={startCraft}
                  onCancel={cancelCraft}
                />
              )}
              {tab === 'creator' && data.isAdmin && (
                <CreatorTab
                  drugs={data.drugs}
                  limits={data.limits}
                  screenEffects={data.screenEffects}
                  onDrugsChanged={(drugs) => setData((d) => ({ ...d, drugs }))}
                />
              )}
              {tab === 'labs' && data.isAdmin && (
                <LabsTab
                  labs={data.labs || []}
                  propModels={data.propModels || []}
                  onLabsChanged={(labs) => setData((d) => ({ ...d, labs }))}
                />
              )}
              {tab === 'pickups' && data.isAdmin && (
                <PickupsTab
                  pickups={data.pickups || []}
                  pickupModels={data.pickupModels || []}
                  drugs={data.drugs}
                  onPickupsChanged={(pickups) => setData((d) => ({ ...d, pickups }))}
                />
              )}
              {tab === 'settings' && data.allowOverride && (
                <SettingsTab
                  keys={data.keys}
                  settings={playerSettings}
                  onSaved={setPlayerSettings}
                />
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
