import { useCallback, useEffect, useRef, useState } from 'react'
import { fetchNui, useNuiEvent } from './lib/nui.js'
import { Icon } from './components/controls.jsx'
import CraftTab from './components/CraftTab.jsx'
import CreatorTab from './components/CreatorTab.jsx'
import LabsTab from './components/LabsTab.jsx'
import PickupsTab from './components/PickupsTab.jsx'
import SettingsTab from './components/SettingsTab.jsx'
import ConfigTab from './components/ConfigTab.jsx'
import LeaderboardTab from './components/LeaderboardTab.jsx'
import SellHud from './components/SellHud.jsx'

const IDLE_CRAFT = { active: false, name: null, made: 0, target: 0, auto: false, craftTime: 0, cycleStart: 0 }

const TAB_META = {
  craft: { icon: 'flask', label: 'Craft' },
  leaderboard: { icon: 'trophy', label: 'Top Sellers' },
  creator: { icon: 'sparkle', label: 'Creator' },
  labs: { icon: 'pin', label: 'Labs' },
  pickups: { icon: 'leaf', label: 'Pickups' },
  config: { icon: 'gear', label: 'Config' },
  settings: { icon: 'sliders', label: 'Settings' },
}

/* Mantine NavLink: flat row, raised neutral background when active. */
function TabItem({ icon, label, active, onClick }) {
  return (
    <div
      onClick={onClick}
      className={`flex items-center gap-3 h-10 px-3 rounded-[8px] cursor-pointer transition-colors ${
        active ? 'bg-[#2c2e33] text-white' : 'text-[#909296] hover:bg-[#25262b] hover:text-[#c1c2c5]'
      }`}
    >
      <Icon name={icon} className="w-[18px] h-[18px] flex-shrink-0" strokeWidth={1.75} />
      <span className="text-[14px] font-medium">{label}</span>
    </div>
  )
}

export default function App() {
  const [visible, setVisible] = useState(false)
  const [data, setData] = useState(null)
  const [playerSettings, setPlayerSettings] = useState({ mode: 'auto', key: 'E' })
  const [craft, setCraft] = useState(IDLE_CRAFT)

  const [sell, setSell] = useState({ active: false, sales: 0, earned: 0, warn: false, mode: 'auto' })
  const [offer, setOffer] = useState(null)
  const [toast, setToast] = useState(null)
  const [effect, setEffect] = useState(null)

  // Two-phase tab switching (ported from nex_watermark): the sidebar
  // highlights the target immediately, the old content plays its exit
  // animation, then the content swaps and plays the entrance.
  const [activeTab, setActiveTab] = useState('craft')
  const [shownTab, setShownTab] = useState('craft')
  const [tabAnim, setTabAnim] = useState('in')
  const targetRef = useRef('craft')

  const switchTab = useCallback((id, instant) => {
    if (id === targetRef.current && !instant) return
    targetRef.current = id
    setActiveTab(id)
    if (instant) {
      setShownTab(id)
      setTabAnim('in')
      return
    }
    setTabAnim('out')
    setTimeout(() => {
      setShownTab(targetRef.current)
      setTabAnim('in')
    }, 140)
  }, [])

  const close = useCallback(() => {
    setVisible(false)
    fetchNui('close')
  }, [])

  useNuiEvent(
    useCallback(
      (msg) => {
        switch (msg.action) {
          case 'open': {
            setData(msg.data)
            setPlayerSettings(msg.playerSettings || { mode: 'auto', key: 'E' })
            const tab = msg.tab === 'creator' && !msg.data?.isAdmin ? 'craft' : msg.tab || 'craft'
            switchTab(tab, true)
            setVisible(true)
            break
          }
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
      },
      [switchTab],
    ),
  )

  useEffect(() => {
    const onKey = (e) => {
      if (e.key === 'Escape' && visible) close()
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [visible, close])

  // Effects preview: the panel fades (watermark "peek") while the effects
  // play on the player; clicking anywhere restores it and stops the preview.
  const [previewing, setPreviewing] = useState(false)
  const previewTimer = useRef(null)

  const startPreview = useCallback(async (effects, useAnim) => {
    const res = await fetchNui('previewEffects', { effects, useAnim })
    if (!res?.ok) return
    setPreviewing(true)
    clearTimeout(previewTimer.current)
    previewTimer.current = setTimeout(() => setPreviewing(false), (res.duration || 10) * 1000)
  }, [])

  const stopPreview = useCallback(() => {
    clearTimeout(previewTimer.current)
    setPreviewing(false)
    fetchNui('stopPreview')
  }, [])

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
    { id: 'craft', show: true },
    { id: 'leaderboard', show: data?.lbVisible },
    { id: 'creator', show: data?.isAdmin },
    { id: 'labs', show: data?.isAdmin },
    { id: 'pickups', show: data?.isAdmin },
    { id: 'config', show: data?.isAdmin },
    { id: 'settings', show: data?.allowOverride },
  ].filter((t) => t.show)

  return (
    <div className="h-full w-full text-[#c1c2c5]">
      <SellHud sell={sell} offer={offer} toast={toast} effect={effect} />

      {visible && data && (
        <div className="pointer-events-auto absolute inset-0 flex items-center justify-center p-6">
          <div
            onClick={previewing ? stopPreview : undefined}
            className={`nex-panel-in relative w-[1100px] max-w-full flex flex-col overflow-hidden rounded-[12px] border border-[#2c2e33] bg-[#1a1b1e] text-[#c1c2c5] shadow-[0_20px_60px_rgba(0,0,0,0.65)] transition-opacity duration-200 ease-out ${
              previewing ? 'opacity-[0.12]' : 'opacity-100'
            }`}
            style={{ height: 'min(740px, 92vh)' }}
          >
            {/* Header */}
            <div className="flex items-center justify-between h-[56px] px-4 border-b border-[#2c2e33] bg-[#141517] flex-shrink-0">
              <div className="flex items-center gap-1">
                <img
                  src="https://r2.fivemanage.com/R7IAid9kRm2Lfcw4iVs2o/ZEX-dev-banner-1000x1000-removebg-preview.png"
                  alt=""
                  draggable={false}
                  className="h-12 w-12 object-contain -ml-2"
                />
                <span className="text-[14px] font-semibold text-white whitespace-nowrap">
                  Drug Creator
                </span>
              </div>
              <div
                onClick={close}
                className="flex h-8 w-8 items-center justify-center rounded-[8px] text-[#909296] cursor-pointer hover:bg-[#25262b] hover:text-white transition-colors"
              >
                <Icon name="close" className="w-4 h-4" />
              </div>
            </div>

            {/* Body */}
            <div className="flex flex-1 min-h-0">
              {/* Sidebar */}
              <div className="relative w-[196px] flex-shrink-0 flex flex-col border-r border-[#2c2e33] bg-[#141517] p-3">
                <div className="flex flex-col gap-1">
                  {tabs.map((t) => (
                    <TabItem
                      key={t.id}
                      icon={TAB_META[t.id].icon}
                      label={TAB_META[t.id].label}
                      active={activeTab === t.id}
                      onClick={() => switchTab(t.id)}
                    />
                  ))}
                </div>
                <div className="mt-auto px-3 pb-1">
                  <span className="text-[11px] text-[#5c5f66]">
                    {data.isAdmin ? 'Administrator' : 'nexdev_drugcreator'}
                  </span>
                </div>
              </div>

              {/* Content */}
              <div className="relative flex-1 flex flex-col min-w-0">
                <div
                  key={shownTab}
                  className={`${tabAnim === 'out' ? 'nex-tab-out' : 'nex-tab-in'} flex-1 overflow-y-auto [scrollbar-gutter:stable] min-h-0`}
                >
                  {shownTab === 'craft' && (
                    <CraftTab
                      drugs={data.drugs}
                      counts={data.ingredientCounts || {}}
                      craft={craft}
                      onStart={startCraft}
                      onCancel={cancelCraft}
                    />
                  )}
                  {shownTab === 'creator' && data.isAdmin && (
                    <CreatorTab
                      drugs={data.drugs}
                      limits={data.limits}
                      screenEffects={data.screenEffects}
                      timecycles={data.timecycles || ['none']}
                      useAnims={data.useAnims || [{ id: 'none', label: 'None' }]}
                      onDrugsChanged={(drugs) => setData((d) => ({ ...d, drugs }))}
                      onPreview={startPreview}
                    />
                  )}
                  {shownTab === 'labs' && data.isAdmin && (
                    <LabsTab
                      labs={data.labs || []}
                      propModels={data.propModels || []}
                      onLabsChanged={(labs) => setData((d) => ({ ...d, labs }))}
                    />
                  )}
                  {shownTab === 'pickups' && data.isAdmin && (
                    <PickupsTab
                      pickups={data.pickups || []}
                      pickupModels={data.pickupModels || []}
                      pickupAnims={data.pickupAnims || []}
                      drugs={data.drugs}
                      onPickupsChanged={(pickups) => setData((d) => ({ ...d, pickups }))}
                    />
                  )}
                  {shownTab === 'leaderboard' && data.lbVisible && (
                    <LeaderboardTab isAdmin={data.isAdmin} />
                  )}
                  {shownTab === 'config' && data.isAdmin && (
                    <ConfigTab
                      schema={data.settingsSchema}
                      values={data.settingsValues}
                      onSaved={(settingsValues) => setData((d) => ({ ...d, settingsValues }))}
                    />
                  )}
                  {shownTab === 'settings' && data.allowOverride && (
                    <SettingsTab keys={data.keys} settings={playerSettings} onSaved={setPlayerSettings} />
                  )}
                </div>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
