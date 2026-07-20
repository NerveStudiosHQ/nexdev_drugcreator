Config = {}

-- ═══════════════════════════════════════════════════════════════════════════
-- FRAMEWORK
-- ═══════════════════════════════════════════════════════════════════════════
-- 'auto' detects qbx_core > qb-core > es_extended at runtime.
Config.Framework = 'auto' -- 'auto' | 'esx' | 'qb' | 'qbx'

-- How money is paid out when selling.
Config.Payment = {
    Type = 'cash',            -- 'cash' | 'item'
    Item  = 'markedbills',    -- only used when Type = 'item'
}

-- ═══════════════════════════════════════════════════════════════════════════
-- COMMANDS & PERMISSIONS
-- ═══════════════════════════════════════════════════════════════════════════
Config.Commands = {
    Sell    = 'selldrugs',    -- toggles street selling
    Creator = 'drugcreator',  -- opens the admin creator panel (drugs + lab placement)
}

-- Who may open the creator panel / edit drugs. Checked SERVER SIDE only.
Config.AdminPermission = {
    Ace = 'nexdev_drugcreator.admin',            -- ace permission (add_ace group.admin nexdev_drugcreator.admin allow)
    Groups = { 'admin', 'superadmin', 'god' } -- framework groups that also pass
}

-- ═══════════════════════════════════════════════════════════════════════════
-- SELLING
-- ═══════════════════════════════════════════════════════════════════════════
Config.Selling = {
    -- Interaction used when a buyer reaches the player:
    --   'auto'     → hand-to-hand starts automatically once the NPC arrives
    --   'keypress' → player must press the interact key (default E)
    --   'target'   → third-eye option on the buyer ped (ox_target / qb-target)
    Interaction = 'auto',

    -- Default interact key for 'keypress' mode. Must exist in Config.Keys below.
    Key = 'E',

    -- Allow players to switch interaction mode / key from the in-game settings
    -- tab of the panel. Their choice is stored per-player (client KVP).
    AllowPlayerOverride = true,

    Radius            = 50.0,   -- leaving this distance from where /selldrugs was used cancels selling
    ApproachChance    = 55,     -- % chance per tick that a buyer starts walking over
    ApproachInterval  = { 8, 18 },  -- seconds (min, max) between buyer attraction attempts
    BuyerSearchRadius = 25.0,   -- how far away eligible ambient peds may be attracted from
    MaxActiveBuyers   = 1,      -- buyers walking to the player at once

    -- When no eligible ambient ped is nearby, spawn a buyer out of sight
    -- instead so the player never waits long. Spawn distance is meters from
    -- the player (picked at a random angle, snapped to a safe sidewalk spot).
    SpawnBuyers       = true,
    SpawnDistance     = { 12, 20 },
    SpawnModels       = {
        'a_m_y_skater_01', 'a_m_y_stbla_02', 'a_m_y_downtown_01', 'a_m_m_skidrow_01',
        'a_f_y_hipster_02', 'a_f_y_tourist_01', 'a_m_y_soucent_01', 'a_f_y_soucent_02',
    },
    MinSaleInterval   = 6,      -- SERVER enforced seconds between completed sales
    OfferTimeout      = 25,     -- seconds a generated offer stays valid (server enforced)
    RejectChance      = 8,      -- % chance the buyer backs out (rolled server side)
    PoliceAlertChance = 12,     -- % chance a completed sale alerts police (rolled server side)

    -- Amount of the drug a buyer asks for.
    AmountRange = { 1, 3 },

    -- Multiplier applied to a drug's configured price, picked per offer (server side).
    PriceVariance = { 0.9, 1.25 },

    -- Dispatch integration. Fired server side when PoliceAlertChance hits.
    -- 'auto' detects & uses the first running system from: ps-dispatch,
    -- cd_dispatch, qs-dispatch, core_dispatch, rcore_dispatch, tk_dispatch,
    -- lb-tablet, origen_police, aty_dispatch, redutzu-mdt.
    -- Use 'event' for any other MDT (fires Config.Selling.DispatchEvent) or 'none'.
    Dispatch = 'auto',
    -- When Dispatch = 'event' this SERVER event is triggered with (source, coords).
    DispatchEvent = 'nexdev_drugcreator:policeAlert',

    -- Ped models that will never be attracted as buyers.
    BlockedModels = {
        's_m_y_cop_01', 's_f_y_cop_01', 's_m_y_swat_01', 's_m_y_sheriff_01',
        's_f_y_sheriff_01', 's_m_y_ranger_01', 's_f_y_ranger_01', 's_m_m_security_01',
    },

    -- Phone put in the player's hand while selling.
    PhoneProp = 'prop_npc_phone_02',
}

-- Keys selectable from the in-game settings tab (label → GTA control id).
Config.Keys = {
    ['E'] = 38, ['G'] = 47, ['H'] = 74, ['J'] = 249, ['K'] = 311,
    ['B'] = 29, ['N'] = 306, ['M'] = 244, ['U'] = 303, ['Y'] = 246,
}

-- ═══════════════════════════════════════════════════════════════════════════
-- CRAFTING
-- ═══════════════════════════════════════════════════════════════════════════
-- Labs (crafting spots) are placed IN GAME from the creator panel's "Labs" tab
-- and persisted to data/labs.json — there are no hardcoded locations.
Config.Crafting = {
    UseTarget = true,       -- use ox_target / qb-target on labs when available;
                            -- falls back to a marker + interact key otherwise
    InteractKey = 38,       -- fallback prompt key (38 = E)
    DefaultRadius = 3.0,    -- suggested radius when placing a lab
    MaxAutoBatches = 100,   -- safety cap on recipe cycles for one auto-craft run

    -- Prop models admins can pick when placing a table lab. Client-submitted
    -- models are validated against this list server side.
    PropModels = {
        { model = 'bkr_prop_weed_table_01a', label = 'Weed Table' },
        { model = 'bkr_prop_meth_table01a',  label = 'Meth Table' },
        { model = 'bkr_prop_coke_table01a',  label = 'Coke Table' },
        { model = 'prop_tool_bench02',       label = 'Work Bench' },
        { model = 'prop_table_03',           label = 'Plastic Table' },
    },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- INGREDIENT PICKUPS
-- ═══════════════════════════════════════════════════════════════════════════
-- Gather spots for recipe ingredients, placed IN GAME from the creator panel's
-- "Pickups" tab and persisted to data/pickups.json. Collection is validated
-- server side (proximity, respawn cooldown, server-paced gather time).
Config.Pickups = {
    UseTarget = true,       -- third eye on pickups when available; marker + E otherwise
    InteractKey = 38,       -- fallback prompt key (38 = E)
    MaxPickups = 200,       -- hard cap on placed pickups

    -- Prop models admins can pick when placing a gather spot. 'none' renders a
    -- marker circle instead of a prop. Validated server side.
    PropModels = {
        { model = 'none',                label = 'Marker only' },
        { model = 'prop_weed_01',        label = 'Weed Plant (large)' },
        { model = 'prop_weed_02',        label = 'Weed Plant (small)' },
        { model = 'prop_cs_package_01',  label = 'Package' },
        { model = 'prop_med_bag_01',     label = 'Duffel Bag' },
        { model = 'prop_barrel_02a',     label = 'Chemical Barrel' },
        { model = 'prop_box_wood02a',    label = 'Wooden Crate' },
    },

    -- Gather animations admins can pick per spot. Validated server side.
    --   type 'scenario' → TaskStartScenarioInPlace(name)
    --   type 'anim'     → looped TaskPlayAnim(dict, anim)
    Animations = {
        { id = 'pick',   label = 'Pick plant (kneel)',   type = 'scenario', name = 'WORLD_HUMAN_GARDENER_PLANT' },
        { id = 'search', label = 'Search / rummage',     type = 'anim', dict = 'anim@gangops@facility@servers@bodysearch@', anim = 'player_search' },
        { id = 'grab',   label = 'Crouch grab',          type = 'anim', dict = 'anim@mp_snowball', anim = 'pickup_snowball' },
        { id = 'clean',  label = 'Work / wipe (kneel)',  type = 'scenario', name = 'WORLD_HUMAN_MAID_CLEAN' },
    },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- EFFECT LIMITS (server clamps every drug definition against these)
-- ═══════════════════════════════════════════════════════════════════════════
Config.EffectLimits = {
    sprint       = { min = 1.0, max = 1.49 }, -- run/sprint multiplier (1.49 = GTA hard cap)
    swim         = { min = 1.0, max = 1.49 }, -- swim speed multiplier
    duration     = { min = 5,   max = 600 },  -- seconds the timed effects last
    stress       = { min = 0,   max = 100 },  -- stress REMOVED
    hunger       = { min = 0,   max = 100 },  -- hunger restored
    thirst       = { min = 0,   max = 100 },  -- thirst restored
    armor        = { min = 0,   max = 100 },  -- armor added (capped at 100 total)
    health       = { min = 0,   max = 100 },  -- health added instantly (capped at max)
    healthRegen  = { min = 0,   max = 10 },   -- HP regenerated per second while active
    damageResist = { min = 0,   max = 50 },   -- % less damage taken while active
    odUses       = { min = 2,   max = 20 },   -- overdose: max uses inside the window
    odWindow     = { min = 30,  max = 600 },  -- overdose: window in seconds
    odDamage     = { min = 10,  max = 90 },   -- overdose: HP lost during the overdose
}

-- Screen effects (AnimPostFX) offered in the creator panel.
Config.ScreenEffects = {
    'none',
    -- Drug trips
    'DrugsMichaelAliensFight', 'DrugsTrevorClownsFight', 'DrugsDrivingIn', 'DrugsDrivingOut',
    'PeyoteIn', 'PeyoteOut', 'PeyoteEndIn', 'PeyoteEndOut', 'DMT_flight_intro', 'DMT_flight',
    'ChopVision', 'Dont_tazeme_bro', 'Rampage', 'RampageOut',
    -- Focus / stims
    'FocusIn', 'FocusOut', 'RaceTurbo', 'MP_race_crash', 'SniperOverlay', 'ExplosionJosh3',
    -- Fades / mood
    'DeathFailOut', 'DeathFailNeutralIn', 'DeathFailMPDark', 'DeathFailMPIn',
    'MP_Celeb_Win', 'MP_Celeb_Win_Out', 'MP_Celeb_Lose', 'MP_Celeb_Lose_Out',
    'MP_Celeb_Preload_Fade', 'HeistCelebPass', 'HeistCelebPassBW', 'HeistCelebEnd',
    'HeistCelebToast', 'HeistLocate', 'HeistTripSkipFade', 'MP_job_load', 'MP_intro_logo',
    'MP_corona_switch',
    -- Character switches
    'SwitchHUDIn', 'SwitchHUDOut', 'SwitchShortNeutralIn', 'SwitchShortFranklinIn',
    'SwitchShortTrevorIn', 'SwitchShortMichaelIn', 'SwitchOpenMichaelIn', 'SwitchOpenFranklinIn',
    'SwitchOpenTrevorIn', 'SwitchOpenNeutralFIB5', 'SwitchHUDMichaelOut', 'SwitchHUDFranklinOut',
    'SwitchHUDTrevorOut', 'SwitchShortFranklinMid', 'SwitchShortMichaelMid', 'SwitchShortTrevorMid',
    'SwitchSceneFranklin', 'SwitchSceneTrevor', 'SwitchSceneMichael', 'SwitchSceneNeutral',
    'CamPushInNeutral', 'CamPushInFranklin', 'CamPushInMichael', 'CamPushInTrevor',
    -- Minigames / success stingers
    'MinigameEndNeutral', 'MinigameEndTrevor', 'MinigameEndFranklin', 'MinigameEndMichael',
    'MinigameTransitionOut', 'MinigameTransitionIn', 'MenuMGHeistIn', 'MenuMGHeistOut',
    'MenuMGTournamentIn', 'MenuMGSelectionIn', 'MenuMGSelectionTint',
    'SuccessNeutral', 'SuccessFranklin', 'SuccessTrevor', 'SuccessMichael',
}

-- Timecycle modifiers (persistent color-grade filters) offered in the panel.
Config.Timecycles = {
    'none',
    'stoned', 'stoned_monkeys', 'stoned_aliens', 'stoned_cutscene',
    'trevorspliff', 'trevorspliff_blend', 'michealspliff', 'michealspliff_blend',
    'drug_flying_base', 'drug_flying_01', 'drug_flying_02', 'drug_wobbly',
    'drug_drive_blend01', 'drug_drive_blend02',
    'spectator5', 'REDMIST', 'damage', 'dying', 'hud_def_blur',
}

-- Use animations selectable per drug in the creator panel. Played on the
-- client when the item is consumed (after server-side validation).
--   dict/anim  → looped upper-body animation
--   prop/bone  → optional prop attached to the ped for the duration
--   duration   → milliseconds the animation (and prop) stays
Config.UseAnimations = {
    { id = 'none',        label = 'None' },
    {
        id = 'smoke_joint', label = 'Smoke (joint prop)',
        dict = 'timetable@gardener@smoking_joint', anim = 'smoke_idle',
        prop = 'p_cs_joint_02', bone = 28422, duration = 6000,
    },
    {
        id = 'eat', label = 'Swallow / eat',
        dict = 'mp_player_inteat@burger', anim = 'mp_player_int_eat_burger',
        duration = 3000,
    },
    {
        id = 'drink', label = 'Drink',
        dict = 'mp_player_intdrink', anim = 'loop_bottle',
        prop = 'prop_ld_flow_bottle', bone = 28422, duration = 3500,
    },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- DEFAULT DRUGS (seeded into data/drugs.json on first start; edit in-game after)
-- ═══════════════════════════════════════════════════════════════════════════
-- item        → inventory item name (must exist in your framework's item list!)
-- price       → base street price per unit
-- sellable    → offered to NPC buyers while /selldrugs is active
-- effects     → applied when the item is USED (values clamped by EffectLimits)
-- recipe      → ingredients consumed by crafting; craftTime in seconds
Config.DefaultDrugs = {
    {
        name = 'nexdev_weed_joint',
        label = 'Joint',
        item = 'weed_joint',
        price = 120,
        sellable = true,
        useAnim = 'smoke_joint',
        effects = {
            sprint = 1.1, swim = 1.0, stamina = true, jump = false, lung = false,
            duration = 90, stress = 30, hunger = 10, thirst = 0,
            armor = 0, health = 0, healthRegen = 1, damageResist = 0,
            nightVision = false, thermal = false, drunk = false,
            screen = 'none', timecycle = 'stoned',
        },
        recipe = {
            craftTime = 8,
            amount = 2,
            ingredients = {
                { item = 'weed_bud',      count = 2 },
                { item = 'rolling_paper', count = 1 },
            },
        },
    },
    {
        name = 'nexdev_coke_bag',
        label = 'Bag of Coke',
        item = 'coke_bag',
        price = 350,
        sellable = true,
        effects = {
            sprint = 1.35, swim = 1.2, stamina = true, jump = false, lung = false,
            duration = 120, stress = 40, hunger = 0, thirst = 0,
            armor = 25, health = 10, healthRegen = 0, damageResist = 15,
            nightVision = false, thermal = false, drunk = false,
            screen = 'FocusIn', timecycle = 'none',
        },
        overdose = { enabled = true, maxUses = 4, window = 180, damage = 40 },
        recipe = {
            craftTime = 15,
            amount = 1,
            ingredients = {
                { item = 'coke_brick',   count = 1 },
                { item = 'plastic_bag',  count = 1 },
            },
        },
    },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- STATUS INTEGRATION
-- ═══════════════════════════════════════════════════════════════════════════
-- QB/QBX use hud metadata events automatically. For ESX, esx_status handles
-- hunger/thirst; stress needs an addon — set the event your HUD listens to,
-- or leave as-is if you don't run stress on ESX.
Config.Status = {
    EsxStressRelieveEvent = nil, -- e.g. 'esx_status:remove' payload handled client side by your hud
}

Config.Debug = false
