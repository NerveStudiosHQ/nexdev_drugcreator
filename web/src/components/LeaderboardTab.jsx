import { useEffect, useState } from 'react'
import { fetchNui } from '../lib/nui.js'
import { Icon, OutlineButton, StatusText } from './controls.jsx'

const PAGE_SIZE = 10

export default function LeaderboardTab({ isAdmin }) {
  const [rows, setRows] = useState(null)
  const [error, setError] = useState(null)
  const [page, setPage] = useState(0)
  const [status, setStatus] = useState(null)
  const [sending, setSending] = useState(false)

  useEffect(() => {
    let cancelled = false
    fetchNui('getLeaderboard').then((res) => {
      if (cancelled) return
      if (res?.ok) setRows(res.rows || [])
      else setError(res?.error || 'Leaderboard unavailable')
    })
    return () => {
      cancelled = true
    }
  }, [])

  const sendToDiscord = async () => {
    setSending(true)
    const res = await fetchNui('sendLeaderboard')
    setSending(false)
    setStatus(
      res?.ok
        ? { kind: 'success', text: 'Leaderboard posted to Discord' }
        : { kind: 'error', text: res?.error || 'Sending failed' },
    )
    setTimeout(() => setStatus(null), 4000)
  }

  if (error) {
    return (
      <div className="flex h-full items-center justify-center text-[13px] text-[#909296]">{error}</div>
    )
  }
  if (!rows) {
    return (
      <div className="flex h-full items-center justify-center text-[13px] text-[#909296]">
        Loading…
      </div>
    )
  }
  if (rows.length === 0) {
    return (
      <div className="flex h-full items-center justify-center text-[13px] text-[#909296]">
        No sales recorded yet — get out there.
      </div>
    )
  }

  const pages = Math.max(1, Math.ceil(rows.length / PAGE_SIZE))
  const current = Math.min(page, pages - 1)
  const slice = rows.slice(current * PAGE_SIZE, current * PAGE_SIZE + PAGE_SIZE)

  return (
    <div className="flex h-full flex-col px-5 pt-5 pb-4">
      <div className="mb-3 flex items-center justify-between">
        <h3 className="px-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-[#909296]">
          Top sellers ({rows.length})
        </h3>
        {isAdmin && (
          <OutlineButton small disabled={sending} onClick={sendToDiscord}>
            <Icon name="send" className="w-3.5 h-3.5" strokeWidth={1.75} />
            {sending ? 'Sending…' : 'Send to Discord'}
          </OutlineButton>
        )}
      </div>
      <StatusText status={status} />

      <div className="flex-1 overflow-y-auto rounded-[8px] border border-[#373a40] bg-[#25262b] px-4">
        <div className="divide-y divide-[#2c2e33]">
          {slice.map((row, i) => {
            const rank = current * PAGE_SIZE + i + 1
            const top3 = rank <= 3
            return (
              <div key={rank} className="flex h-[52px] items-center gap-4">
                <span
                  className={`flex h-7 w-7 flex-shrink-0 items-center justify-center rounded-[6px] text-[12px] font-bold tabular-nums ${
                    top3 ? 'bg-white text-black' : 'bg-[#141517] text-[#909296]'
                  }`}
                >
                  {rank}
                </span>
                <span className={`min-w-0 flex-1 truncate text-[14px] font-medium ${top3 ? 'text-white' : 'text-[#c1c2c5]'}`}>
                  {row.name}
                </span>
                <span className="text-[12px] text-[#909296] tabular-nums">{row.sales} sales</span>
                <span className={`w-24 text-right text-[14px] font-semibold tabular-nums ${top3 ? 'text-white' : 'text-[#c1c2c5]'}`}>
                  ${Number(row.earned).toLocaleString()}
                </span>
              </div>
            )
          })}
        </div>
      </div>

      {pages > 1 && (
        <div className="mt-3 flex items-center justify-center gap-3">
          <OutlineButton small disabled={current === 0} onClick={() => setPage(current - 1)}>
            <Icon name="chevronLeft" className="w-4 h-4" strokeWidth={1.75} />
          </OutlineButton>
          <span className="text-[12px] font-medium text-[#909296] tabular-nums">
            Page {current + 1} / {pages}
          </span>
          <OutlineButton small disabled={current >= pages - 1} onClick={() => setPage(current + 1)}>
            <Icon name="chevronRight" className="w-4 h-4" strokeWidth={1.75} />
          </OutlineButton>
        </div>
      )}
    </div>
  )
}
