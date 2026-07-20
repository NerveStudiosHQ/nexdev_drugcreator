import { useEffect, useState } from 'react'

function EffectTimer({ effect }) {
  const [remaining, setRemaining] = useState(0)
  const [total, setTotal] = useState(1)

  useEffect(() => {
    if (!effect) return
    setTotal(Math.max(1, Math.ceil((effect.endsAt - Date.now()) / 1000)))
    const tick = () => setRemaining(Math.max(0, Math.ceil((effect.endsAt - Date.now()) / 1000)))
    tick()
    const id = setInterval(tick, 1000)
    return () => clearInterval(id)
  }, [effect])

  if (!effect) return null
  const pct = Math.max(0, Math.min(100, (remaining / total) * 100))
  return (
    <div className="nex-slide-in w-full rounded-[10px] border border-[#2c2e33] bg-[#1a1b1e]/95 px-4 py-2.5 shadow-[0_8px_30px_rgba(0,0,0,0.5)]">
      <div className="flex items-center justify-between">
        <p className="text-[12px] font-semibold text-white">{effect.label || 'High'}</p>
        <p className="text-[11px] font-medium text-[#909296] tabular-nums">{remaining}s</p>
      </div>
      <div className="mt-1.5 h-[4px] overflow-hidden rounded-full bg-[#2c2e33]">
        <div
          className="h-full rounded-full bg-white/[0.85] transition-all duration-1000 ease-linear"
          style={{ width: `${pct}%` }}
        />
      </div>
    </div>
  )
}

export default function SellHud({ sell, offer, toast, effect }) {
  return (
    <div className="pointer-events-none fixed top-6 right-6 flex w-60 flex-col items-end gap-2 font-sans">
      {sell.active && (
        <div className="nex-slide-in w-full rounded-[10px] border border-[#2c2e33] bg-[#1a1b1e]/95 px-4 py-3 shadow-[0_8px_30px_rgba(0,0,0,0.5)]">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2">
              <span className="nex-blink h-1.5 w-1.5 rounded-full bg-white" />
              <span className="text-[11px] font-semibold uppercase tracking-[0.08em] text-white">
                Selling
              </span>
            </div>
            <span className="rounded-[5px] bg-[#25262b] px-1.5 py-0.5 text-[10px] font-medium text-[#909296]">
              {sell.mode}
            </span>
          </div>
          <div className="mt-2 flex justify-between text-[12px]">
            <span className="text-[#909296]">
              Sales <span className="font-semibold text-[#c1c2c5] tabular-nums">{sell.sales}</span>
            </span>
            <span className="text-[#909296]">
              Earned{' '}
              <span className="font-semibold text-white tabular-nums">
                ${sell.earned.toLocaleString()}
              </span>
            </span>
          </div>
          {sell.warn && (
            <p className="nex-blink mt-2 text-[11px] font-semibold text-white">
              You're leaving the sell zone
            </p>
          )}
        </div>
      )}

      {offer && (
        <div className="nex-slide-in w-full rounded-[10px] border border-[#373a40] bg-[#1a1b1e]/95 px-4 py-3 shadow-[0_8px_30px_rgba(0,0,0,0.5)]">
          <p className="text-[11px] font-medium uppercase tracking-[0.08em] text-[#909296]">
            Buyer wants
          </p>
          <p className="mt-1 flex items-baseline justify-between text-[13px] text-white">
            <span>
              {offer.amount}x {offer.label}
            </span>
            <span className="font-semibold tabular-nums">${offer.price.toLocaleString()}</span>
          </p>
        </div>
      )}

      {toast && (
        <div
          className={`nex-slide-in w-full rounded-[10px] border px-4 py-2.5 shadow-[0_8px_30px_rgba(0,0,0,0.5)] ${
            toast.kind === 'success'
              ? 'border-[#2c2e33] bg-[#1a1b1e]/95 text-white'
              : 'border-red-500/30 bg-[#1a1b1e]/95 text-red-400'
          }`}
        >
          <p className="text-[12px] font-semibold">{toast.text}</p>
        </div>
      )}

      <EffectTimer effect={effect} />
    </div>
  )
}
