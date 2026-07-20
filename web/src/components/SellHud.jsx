import { useEffect, useState } from 'react'

function EffectTimer({ effect }) {
  const [remaining, setRemaining] = useState(0)

  useEffect(() => {
    if (!effect) return
    const tick = () => setRemaining(Math.max(0, Math.ceil((effect.endsAt - Date.now()) / 1000)))
    tick()
    const id = setInterval(tick, 1000)
    return () => clearInterval(id)
  }, [effect])

  if (!effect) return null
  return (
    <div className="animate-slide-in flex items-center gap-2 rounded-xl border border-purple-400/25 bg-zinc-950/85 px-4 py-2.5 shadow-lg backdrop-blur">
      <span className="text-base">💊</span>
      <div>
        <p className="text-xs font-medium text-purple-300">{effect.label || 'High'}</p>
        <p className="font-mono text-[11px] text-zinc-500">{remaining}s remaining</p>
      </div>
    </div>
  )
}

export default function SellHud({ sell, offer, toast, effect }) {
  return (
    <div className="pointer-events-none fixed top-6 right-6 flex w-64 flex-col items-end gap-2">
      {sell.active && (
        <div className="animate-slide-in w-full rounded-xl border border-emerald-400/25 bg-zinc-950/85 px-4 py-3 shadow-lg backdrop-blur">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2">
              <span className="relative flex h-2 w-2">
                <span className="absolute h-full w-full animate-ping rounded-full bg-emerald-400 opacity-60" />
                <span className="h-2 w-2 rounded-full bg-emerald-400" />
              </span>
              <span className="text-xs font-semibold tracking-wide text-emerald-300 uppercase">
                Selling
              </span>
            </div>
            <span className="rounded bg-zinc-800 px-1.5 py-0.5 font-mono text-[10px] text-zinc-400">
              {sell.mode}
            </span>
          </div>
          <div className="mt-2 flex justify-between text-xs">
            <span className="text-zinc-500">
              Sales <span className="font-mono text-zinc-200">{sell.sales}</span>
            </span>
            <span className="text-zinc-500">
              Earned{' '}
              <span className="font-mono text-emerald-300">${sell.earned.toLocaleString()}</span>
            </span>
          </div>
          {sell.warn && (
            <p className="mt-2 animate-pulse text-[11px] font-medium text-amber-400">
              ⚠ You're leaving the sell zone!
            </p>
          )}
        </div>
      )}

      {offer && (
        <div className="animate-slide-in w-full rounded-xl border border-sky-400/25 bg-zinc-950/85 px-4 py-3 shadow-lg backdrop-blur">
          <p className="text-xs text-sky-300">Buyer wants</p>
          <p className="mt-0.5 text-sm text-white">
            {offer.amount}x {offer.label}
            <span className="float-right font-mono text-emerald-300">
              ${offer.price.toLocaleString()}
            </span>
          </p>
        </div>
      )}

      {toast && (
        <div
          className={`animate-slide-in w-full rounded-xl border px-4 py-2.5 shadow-lg backdrop-blur ${
            toast.kind === 'success'
              ? 'border-emerald-400/30 bg-emerald-950/80 text-emerald-300'
              : 'border-red-400/30 bg-red-950/80 text-red-300'
          }`}
        >
          <p className="text-xs font-medium">{toast.text}</p>
        </div>
      )}

      <EffectTimer effect={effect} />
    </div>
  )
}
