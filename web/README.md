# nexdev_drugcreator

Drug creation, crafting and street selling for FiveM with a React + Tailwind NUI.
Supports **ESX**, **QBCore** and **QBX** (auto-detected).

## Features

- **In-game drug creator panel** (`/drugcreator`, admin only) — create/edit/delete drugs live:
  name, label, inventory item, street price, sellable flag, effects, recipe. Definitions
  persist to `data/drugs.json` and apply instantly without a restart. Nothing lives in a
  convar/config — drugs, recipes and labs are all managed in game.
- **In-game lab placement** (creator panel → **Labs** tab, admin only) — place crafting
  spots anywhere in the world as a **table prop** (weed/meth/coke table, work bench, …)
  or a **marker circle zone**, with a per-lab interaction radius. Labs persist to
  `data/labs.json` and sync to all players instantly. Players open the craft panel by
  third-eyeing the lab (ox_target/qb-target) or pressing **E** at it — no command.
- **Crafting** — recipe-based, with live ingredient tracking (`have / need` per item and
  max-craftable), a **quantity batcher**, and **auto-craft**: the server keeps pulling the
  required ingredients from the player's inventory batch after batch until they run out,
  the player walks away from the lab, or they press Stop.
- **Ingredient pickups** (creator panel → **Pickups** tab, admin only) — place gather
  spots for any recipe ingredient anywhere in the world: pick the item (with suggestions
  from your recipes), a prop (weed plants, packages, barrels, crates — or a marker
  circle), the amount range, gather time and respawn timer. Players harvest with the
  third eye or **E**; a harvested spot is depleted for everyone until it respawns.
  Persisted to `data/pickups.json`.
- **Street selling** (`/selldrugs`) —
  - Full phone sequence: the player pulls the phone out, idles in a texting pose with
    occasional typing/swipe motions, and puts it away when selling ends.
  - NPCs walk up to the player to buy — nearby ambient peds are used first
    (`BuyerSearchRadius`, 25 m), and if none are around a buyer is spawned 12–20 m away
    on a safe sidewalk spot (`SpawnBuyers` / `SpawnDistance` / `SpawnModels`).
  - Interaction is configurable: **automatic** hand-to-hand, **key press** (default `E`,
    changeable in config *and* from the in-game Settings tab), or **third eye**
    (ox_target / qb-target).
  - Leaving the **50 m radius** (configurable) auto-cancels the session and buyers stop coming.
  - Live selling HUD: sales count, earnings, offer popups, leave-zone warning.
- **Drug effects on use** — a full per-drug effect suite, all configured from sliders and
  toggles in the creator panel and clamped server side:
  - *Movement*: sprint & swim speed multipliers, infinite stamina, super jump,
    underwater breathing.
  - *Vitals & combat*: instant armor/health, health regen per second, % damage
    resistance, stress relief, hunger/thirst restore.
  - *Visuals*: the full AnimPostFX screen-effect catalog (~75 effects: drug trips,
    peyote, DMT, focus, rampage, switches…), persistent timecycle color filters
    (stoned, spliff, flying…), night vision, thermal vision, drunk walk with camera sway.
  - *Use animation*: joint prop + smoking, eating, drinking presets.
  - *Overdose*: per-drug limit — too many uses inside a time window collapses the
    player (ragdoll, heavy visuals, gradual HP loss; never lethal by itself) instead of
    giving the high. Tracked server side so it can't be bypassed.
  - All of it previewable live from the creator panel.
- **In-game Config tab** (admin only) — every gameplay value is editable live from the
  panel and persists to `data/settings.json`: all selling tuning (radius, chances,
  intervals, amounts, price variance, payment type/item, dispatch), lab & pickup
  interaction mode (**third eye vs marker + E**, switchable at runtime), auto-craft cap,
  leaderboard visibility. `config.lua` only supplies defaults — no more file editing or
  restarts for balance changes.
- **Top Sellers leaderboard** — persistent per-character sales & earnings
  (`data/leaderboard.json`), shown as a paginated tab in the same UI (public or
  admin-only, toggleable in-game). Admins can post the top 10 to Discord — the webhook
  URL is read **only** from a server convar, never stored in the resource:
  ```cfg
  set nexdev_drugcreator_webhook "https://discord.com/api/webhooks/…"
  ```
  (use `set`, **not** `setr` — `setr` would replicate the URL to clients)
- **Server-authoritative** — see [Security](#security).

## Installation

1. Drop the resource in your resources folder as `nexdev_drugcreator`.
2. `ensure nexdev_drugcreator` **after** your framework (`es_extended` / `qb-core` / `qbx_core`).
3. Add the drug **items** to your framework/inventory (see below).
4. Grant admin access for the creator panel, either via framework group
   (`admin` / `superadmin` / `god` by default) or ace:
   ```cfg
   add_ace group.admin nexdev_drugcreator.admin allow
   ```

The NUI ships prebuilt in `web/dist`. To rebuild after UI changes:

```bash
cd web && npm install && npm run build
```

## Items

Every drug's `item` (and recipe ingredients) must exist in your item list. For the two
default drugs:

**ox_inventory** (`data/items.lua`):
```lua
['weed_joint']    = { label = 'Joint',        weight = 5 },
['weed_bud']      = { label = 'Weed Bud',     weight = 20 },
['rolling_paper'] = { label = 'Rolling Paper',weight = 1 },
['coke_bag']      = { label = 'Bag of Coke',  weight = 15 },
['coke_brick']    = { label = 'Coke Brick',   weight = 1000 },
['plastic_bag']   = { label = 'Plastic Bag',  weight = 2 },
```

**QBCore / QBX** (`qb-core/shared/items.lua`): add equivalent entries with
`useable = true` for the finished drugs.

**ESX (database inventory)**:
```sql
INSERT INTO items (name, label, weight) VALUES
  ('weed_joint', 'Joint', 1), ('weed_bud', 'Weed Bud', 1),
  ('rolling_paper', 'Rolling Paper', 1), ('coke_bag', 'Bag of Coke', 1),
  ('coke_brick', 'Coke Brick', 5), ('plastic_bag', 'Plastic Bag', 1);
```

## Configuration highlights (`config.lua`)

| Key | What it does |
| --- | --- |
| `Config.Selling.Interaction` | `'auto'` (NPC arrives → hand-to-hand starts), `'keypress'`, `'target'` |
| `Config.Selling.Key` | Default interact key for keypress mode |
| `Config.Selling.AllowPlayerOverride` | Lets players change mode/key in the in-game Settings tab |
| `Config.Selling.Radius` | Sell radius (50 m); leaving cancels the session |
| `Config.Selling.PoliceAlertChance` / `Dispatch` | Police alerts — `auto` (detects the running system), `ps-dispatch`, `cd_dispatch`, `qs-dispatch`, `core_dispatch`, `rcore_dispatch`, `tk_dispatch`, `lb-tablet`, `origen_police`, `aty_dispatch`, `redutzu-mdt`, custom `event`, or `none` |
| `Config.Payment` | Pay in `cash` or an `item` (e.g. `markedbills`) |
| `Config.Crafting.UseTarget` | Third-eye on labs when ox_target/qb-target is running; marker + E otherwise |
| `Config.Crafting.PropModels` | Table prop models admins can pick when placing a lab |
| `Config.Crafting.MaxAutoBatches` | Safety cap on recipe cycles per auto-craft run |
| `Config.EffectLimits` | Hard server-side caps for every effect value |
| `Config.DefaultDrugs` | Seed drugs written to `data/drugs.json` on first start |

## Security

No event trusts the client:

- **Selling sessions** are created server side by the `/selldrugs` command; the anchor
  position comes from the player's *server* ped, and the 50 m radius is re-checked on the
  server for every offer and every acceptance (client cancellation is only cosmetic).
- **Offers are generated on the server**: which drug (from the player's *actual* server-side
  inventory), the amount, and the price. The client can only echo back an unguessable
  128-bit offer id — it never sends items, amounts or prices.
- Offers are **single-use**, expire after `OfferTimeout`, and sales are rate limited by
  `MinSaleInterval`. Buyer-ped claims are sanity checked (entity type + distance).
- **Item removal is verified** before money is paid; reject/police rolls happen server side.
- **Crafting** validates lab proximity, ingredients, and timing entirely server side; the
  UI progress bar is cosmetic. Each auto-craft cycle re-checks proximity and stock before
  removing anything, and ingredients are refunded if the player leaves or cancels mid-cycle.
- **Lab placement** is admin-gated server side, the position/heading come from the admin's
  *server-side* ped (the client never submits coordinates), and prop models are validated
  against the `Config.Crafting.PropModels` allowlist.
- **Pickups** are the same: placement is admin-gated with server-read coordinates, and
  collection is fully server-authoritative — the gather timer runs *on the server* (the
  client can't skip it), proximity is checked before and after, the spot is reserved
  during a gather so two players can't double-collect, respawn cooldowns are tracked
  server side, and the payout amount is rolled server side.
- **Drug definitions** from the creator panel are admin-gated (ace/group, checked server
  side), sanitized, and clamped against `Config.EffectLimits` (sprint hard-capped at 1.49×,
  armor at 100, etc.). Effects are applied only from a server-initiated event after the
  item is verifiably consumed.
- All callbacks are rate limited per player.

## Commands

| Command | Who | What |
| --- | --- | --- |
| `/selldrugs` | anyone with sellable stock | toggle street selling |
| `/drugcreator` | admins | open the creator panel (drugs, labs, settings) |

Both command names are configurable in `Config.Commands`. Crafting has no command —
players use a placed lab (third eye or **E**).
