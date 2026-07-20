// Mantine-inspired dark primitives ported from nex_watermark.
// Strictly black and white: Mantine's dark gray scale with white as the
// only accent (red reserved for destructive/missing states).
//   #1a1b1e body · #141517 dark.8 · #25262b dark.6 (surfaces/inputs)
//   #2c2e33 dark.5 (dividers/hover) · #373a40 dark.4 (borders)
//   #c1c2c5 text · #909296 dimmed · #ffffff accent

export function Icon({ name, className = 'w-4 h-4', strokeWidth = 2 }) {
  const paths = {
    close: <path d="M18 6 6 18M6 6l12 12" />,
    check: <path d="M20 6 9 17l-5-5" />,
    plus: <path d="M12 5v14M5 12h14" />,
    minus: <path d="M5 12h14" />,
    sliders: (
      <>
        <path d="M21 4h-7M10 4H3M21 12h-9M8 12H3M21 20h-5M12 20H3" />
        <path d="M14 2v4M8 10v4M16 18v4" />
      </>
    ),
    sparkle: (
      <path d="M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9L12 3zM19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8L19 15z" />
    ),
    flask: (
      <>
        <path d="M9 3h6" />
        <path d="M10 3v6L4.5 18.5A2 2 0 0 0 6.2 21h11.6a2 2 0 0 0 1.7-2.5L14 9V3" />
        <path d="M7.5 15h9" />
      </>
    ),
    pin: (
      <>
        <path d="M12 21s-7-5.4-7-11a7 7 0 0 1 14 0c0 5.6-7 11-7 11z" />
        <circle cx="12" cy="10" r="2.5" />
      </>
    ),
    leaf: (
      <>
        <path d="M12 21C7.5 17.4 4 13.4 4 9.2A8 8 0 0 1 12 3a8 8 0 0 1 8 6.2c0 4.2-3.5 8.2-8 11.8z" />
        <path d="M12 21V9" />
      </>
    ),
    trash: (
      <>
        <path d="M3 6h18M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2" />
        <path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6" />
        <path d="M10 11v6M14 11v6" />
      </>
    ),
    stop: <rect x="7" y="7" width="10" height="10" rx="1.5" />,
    reset: (
      <>
        <path d="M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8" />
        <path d="M3 3v5h5" />
      </>
    ),
    gear: (
      <>
        <circle cx="12" cy="12" r="3" />
        <path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4" />
      </>
    ),
    trophy: (
      <>
        <path d="M6 9H4.5a2.5 2.5 0 0 1 0-5H6M18 9h1.5a2.5 2.5 0 0 0 0-5H18" />
        <path d="M4 22h16" />
        <path d="M10 14.66V17c0 .55-.47.98-.97 1.21C7.85 18.75 7 20.24 7 22M14 14.66V17c0 .55.47.98.97 1.21C16.15 18.75 17 20.24 17 22" />
        <path d="M18 2H6v7a6 6 0 0 0 12 0V2Z" />
      </>
    ),
    chevronLeft: <path d="m15 18-6-6 6-6" />,
    chevronRight: <path d="m9 18 6-6-6-6" />,
    send: (
      <>
        <path d="m22 2-7 20-4-9-9-4 20-7z" />
        <path d="M22 2 11 13" />
      </>
    ),
  }
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={strokeWidth}
      strokeLinecap="round"
      strokeLinejoin="round"
      className={className}
    >
      {paths[name] ?? null}
    </svg>
  )
}

/** Mantine filled button (white). */
export function PrimaryButton({ children, onClick, small, disabled, className = '' }) {
  return (
    <div
      onClick={disabled ? undefined : onClick}
      className={`${small ? 'h-8 px-3.5 text-[13px]' : 'h-9 px-[18px] text-[14px]'} inline-flex items-center justify-center gap-2 bg-white text-black rounded-[8px] font-semibold cursor-pointer whitespace-nowrap hover:bg-white/[0.85] transition-colors ${
        disabled ? 'opacity-40 pointer-events-none' : ''
      } ${className}`}
    >
      {children}
    </div>
  )
}

/** Mantine default variant (dark surface + border); muted/danger variants. */
export function OutlineButton({ children, onClick, muted, danger, small, disabled, className = '' }) {
  const look = danger
    ? 'bg-[#25262b] border border-[#373a40] text-red-400/80 hover:bg-red-500/10 hover:text-red-400 hover:border-red-500/30'
    : muted
      ? 'text-[#909296] hover:bg-[#25262b] hover:text-[#c1c2c5]'
      : 'bg-[#25262b] border border-[#373a40] text-[#c1c2c5] hover:bg-[#2c2e33] hover:text-white'
  return (
    <div
      onClick={disabled ? undefined : onClick}
      className={`${small ? 'h-8 px-3.5 text-[13px]' : 'h-9 px-[18px] text-[14px]'} inline-flex items-center justify-center gap-2 rounded-[8px] font-medium cursor-pointer whitespace-nowrap transition-colors ${look} ${
        disabled ? 'opacity-40 pointer-events-none' : ''
      } ${className}`}
    >
      {children}
    </div>
  )
}

/** Paper: bordered dark surface holding a group of rows. */
export function Card({ children, className = '' }) {
  return (
    <div className={`rounded-[8px] border border-[#373a40] bg-[#25262b] px-4 ${className}`}>
      <div className="divide-y divide-[#2c2e33]">{children}</div>
    </div>
  )
}

/** Label + description on the left, control on the right. */
export function Row({ label, hint, children }) {
  return (
    <div className="min-h-[54px] flex items-center justify-between gap-4 py-2.5">
      <div className="flex flex-col min-w-0">
        <span className="text-[14px] font-medium text-[#c1c2c5] leading-snug">{label}</span>
        {hint ? <span className="text-[12px] text-[#909296] leading-snug mt-0.5">{hint}</span> : null}
      </div>
      <div className="flex items-center gap-2 flex-shrink-0">{children}</div>
    </div>
  )
}

/** SegmentedControl: raised indicator slides between options. */
export function Segmented({ value, onChange, options }) {
  const idx = Math.max(0, options.findIndex((o) => o.value === value))
  return (
    <div className="relative flex h-10 rounded-[8px] bg-[#141517] p-[4px]">
      <div
        className="absolute top-[4px] bottom-[4px] left-[4px] rounded-[6px] bg-[#373a40] shadow-[0_1px_3px_rgba(0,0,0,0.35)] transition-transform duration-200 ease-out"
        style={{
          width: `calc((100% - 8px) / ${options.length})`,
          transform: `translateX(${idx * 100}%)`,
        }}
      />
      {options.map((o) => (
        <div
          key={o.value}
          onClick={() => onChange(o.value)}
          className={`relative flex-1 flex items-center justify-center px-3 text-[14px] cursor-pointer whitespace-nowrap transition-colors ${
            value === o.value ? 'text-white font-medium' : 'text-[#909296] font-medium hover:text-[#c1c2c5]'
          }`}
        >
          {o.label}
        </div>
      ))}
    </div>
  )
}

/** Switch: white filled when on. */
export function Toggle({ checked, onChange }) {
  return (
    <div
      onClick={() => onChange(!checked)}
      className={`relative w-[42px] h-[24px] rounded-full cursor-pointer transition-colors flex-shrink-0 ${
        checked ? 'bg-white' : 'bg-[#25262b] border border-[#373a40]'
      }`}
    >
      <span
        className={`absolute top-1/2 -translate-y-1/2 h-[18px] w-[18px] rounded-full transition-all shadow-[0_1px_3px_rgba(0,0,0,0.4)] ${
          checked ? 'left-[21px] bg-black' : 'left-[3px] bg-white/70'
        }`}
      />
    </div>
  )
}

export function TextField({ value, onChange, placeholder, disabled, list, className = '' }) {
  return (
    <input
      value={value ?? ''}
      disabled={disabled}
      list={list}
      onChange={(e) => onChange(e.target.value)}
      placeholder={placeholder}
      className={`h-9 px-3 bg-[#25262b] border border-[#373a40] rounded-[8px] text-[#c1c2c5] text-[14px] font-normal focus:border-white/40 transition-colors disabled:opacity-50 ${className || 'w-[220px]'}`}
    />
  )
}

export function NumberField({ value, onChange, min, max, className = '' }) {
  return (
    <input
      type="number"
      min={min}
      max={max}
      value={value}
      onChange={(e) => {
        const v = parseInt(e.target.value)
        onChange(Number.isNaN(v) ? min ?? 0 : v)
      }}
      className={`h-9 px-3 bg-[#25262b] border border-[#373a40] rounded-[8px] text-[#c1c2c5] text-[14px] focus:border-white/40 transition-colors ${className || 'w-[90px]'}`}
    />
  )
}

export function SelectField({ value, onChange, children, className = '' }) {
  return (
    <select
      value={value}
      onChange={(e) => onChange(e.target.value)}
      className={`h-9 px-2.5 bg-[#25262b] border border-[#373a40] rounded-[8px] text-[#c1c2c5] text-[14px] cursor-pointer focus:border-white/40 transition-colors ${className || 'w-[220px]'}`}
    >
      {children}
    </select>
  )
}

/** Slider: white filled bar, white thumb (thumb styled in CSS). */
export function Slider({ value, min, max, step, onChange, format, width = 'w-[200px]' }) {
  const pct = Math.max(0, Math.min(100, ((value - min) / (max - min)) * 100))
  return (
    <div className="flex items-center gap-3">
      <div className={`relative ${width} h-4 flex items-center`}>
        <div className="absolute inset-x-0 h-[6px] rounded-full bg-[#373a40]" />
        <div className="absolute left-0 h-[6px] rounded-full bg-white/[0.85]" style={{ width: `${pct}%` }} />
        <input
          type="range"
          min={min}
          max={max}
          step={step}
          value={value}
          onChange={(e) => onChange(parseFloat(e.target.value))}
          className="nex-range absolute inset-0 w-full h-full"
        />
      </div>
      <span className="w-[52px] text-right text-[13px] font-medium text-[#c1c2c5] tabular-nums">
        {format ? format(value) : value}
      </span>
    </div>
  )
}

/** Quantity stepper: −  n  + on a dark surface. */
export function Stepper({ value, onChange, min = 1, max = 99 }) {
  return (
    <div className="flex h-9 items-center rounded-[8px] bg-[#25262b] border border-[#373a40]">
      <div
        onClick={() => onChange(Math.max(min, value - 1))}
        className="flex h-full w-8 items-center justify-center text-[#909296] cursor-pointer hover:text-white transition-colors"
      >
        <Icon name="minus" className="w-3.5 h-3.5" />
      </div>
      <span className="w-8 text-center text-[14px] font-medium text-white tabular-nums">{value}</span>
      <div
        onClick={() => onChange(Math.min(max, value + 1))}
        className="flex h-full w-8 items-center justify-center text-[#909296] cursor-pointer hover:text-white transition-colors"
      >
        <Icon name="plus" className="w-3.5 h-3.5" />
      </div>
    </div>
  )
}

/** Inline status flash (success = dimmed, error = white bold, per watermark). */
export function StatusText({ status }) {
  if (!status) return null
  return (
    <div
      className={`nex-fade-in py-1 text-[12px] ${
        status.kind === 'success' ? 'text-[#909296] font-medium' : 'text-red-400 font-medium'
      }`}
    >
      {status.text}
    </div>
  )
}
