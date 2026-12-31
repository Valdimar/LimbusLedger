--[[
    LimbusLedger
    Tracks the four treasure chests in Apollyon and Temenos (Limbus) and shows
    which one gave the bonus units (5,000 instead of 3,000), with a ledger of
    every run (//lim stats, //lim history).

    Author: Valdimar @ Phoenix. Started as Kaius @ Bahamut's LimbusHelper 1.06
    (github.com/djlabbe/LimbusHelper); called LimbusHelper up to 2.0.
    Drawn with nui (github.com/jintawk/nui) as one of the game's own windows;
    the plain text overlay is the fallback (//lim ui).

    History
      1.10  ??? rewards no longer block a real chest; bonus logged by hand;
            bonus results saved; gold bonus colour; likely-bonus hint; live
            distances; safer auto-reset; saved overlay position; debug to file;
            run history with stats
      1.11  stats and history per character, or all of them
      1.12  fixed-width font, //lh undo, history capped at 20, fewer redraws
      2.0   the nui game window, hides while zoning and in cutscenes, //lh scale
      2.1   renamed LimbusLedger, commands //ll; imports LimbusHelper's data once
      2.2   window settings per character (position, scale, text or window,
            text overlay font); re-applied when you log in on another character
      2.3   works with Nexus (nexus_client.lua)
      2.4   short command //lim instead of //ll (LightLuggage uses //ll)
      2.5   //lim lock / unlock
      2.6   no gauge beside "Opened n/4": the rows show which chests are open
      2.7   no "Opened n/4" row either: the chest rows start at the top
      2.8   floor cards: a square per card on each sector's row, filled as the
            card lands in the Temporary bag; "Code" while you hold the zone's
            Temenos / Apollyon Code
      2.9   cards and Code shown by default, hidden with //lim cards off /
            //lim code off; "Code" always shown: grey without one, green with
      3.0   no distances to the chests (the nearest chest is still marked)
      3.1   shorter bottom-line messages, so the window is about a fifth narrower
      3.2   on GitHub (github.com/Valdimar/LimbusLedger); says in chat when a
            newer version is out (update_check.lua)
      3.3   the repo has the addon's files at the top level; the update check
            reads main/LimbusLedger.lua
      3.4   stays up during events in Apollyon and Temenos, so it shows while
            the Limbus menus are open (status 4 hid it before)
      3.5   a sector's name turns green once all its cards are in; //lim cards
            list prints the Temporary bag by sector; //lim debug logs every
            change to the Temporary bag
      3.6   all four chests opened with no bonus: the run is logged as "no
            bonus" and tracking resets 5 s later, like after a bonus (the game
            doesn't always give one in four); Temenos towers have 7 floor cards
            and Central 4 (25 in all, as the game needs to open a chest)
      3.7   in the both-zones view "Code" starts at the box column, in line
            with the card squares, not at the window's right edge

    Apollyon chests: NW (-211, 542, 0)   NE (214, 542, 0)
                     SW (-109, -429, 0)  SE (112, -430, 0)
    Temenos chests:  N (-598, 457, 84)   W (-596, 177, 4)
                     E (-596, -102, 84)  C (-281, -423, -162)
]]

_addon.name     = 'LimbusLedger'
_addon.author   = 'Valdimar @ Phoenix'
_addon.version  = '3.7'
_addon.commands = {'limbusledger', 'lim'}   -- (2.4) //lim: LightLuggage is //ll too

-- (3.2) Says in chat when a newer version is on GitHub (once per load; see update_check.lua)
require('update_check').start({
    name    = 'LimbusLedger',
    version = _addon.version,
    url     = 'https://raw.githubusercontent.com/Valdimar/LimbusLedger/main/LimbusLedger.lua',
    page    = 'github.com/Valdimar/LimbusLedger',
})

config = require('config')
texts  = require('texts')
require('logger')
require('coroutine')

-- ---------------------------------------------------------------------------
-- Constants
-- ---------------------------------------------------------------------------
local APOLLYON = 38
local TEMENOS  = 37
local ZONES    = {APOLLYON, TEMENOS}

local zone_name = {
    [APOLLYON] = 'Apollyon',
    [TEMENOS]  = 'Temenos',
}

local zone_key = {           -- prefix used in the saved state file
    [APOLLYON] = 'apollyon',
    [TEMENOS]  = 'temenos',
}

-- Per-zone ordered sector lists (order controls display)
local zone_sectors = {
    [APOLLYON] = {'NW', 'SW', 'NE', 'SE'},
    [TEMENOS]  = {'N', 'W', 'E', 'C'},
}

-- Known chest positions
local CHESTS = {
    [APOLLYON] = {
        NW = {x = -211, y =  542, z = 0},
        NE = {x =  214, y =  542, z = 0},
        SW = {x = -109, y = -429, z = 0},
        SE = {x =  112, y = -430, z = 0},
    },
    [TEMENOS] = {
        N = {x = -598, y =  457, z =  84},
        W = {x = -596, y =  177, z =   4},
        E = {x = -596, y = -102, z =  84},
        C = {x = -281, y = -423, z = -162},
    },
}

local STANDARD_AMT    = 3000
local BONUS_AMT       = 5000
local CHEST_DIST      = 7     -- yalms; must be this close to a chest for a reward to count
local RECORD_COOLDOWN = 10    -- seconds between automatic recordings (duplicate-line guard)
local RESET_DELAY     = 5     -- seconds after a bonus before tracking resets
local REFRESH_FRAMES  = 15    -- frames between live distance updates (about 0.5s)

-- ---------------------------------------------------------------------------
-- Colours
-- ---------------------------------------------------------------------------
local C_STD   = '\\cs(80,255,128)'   -- green  : opened (standard)
local C_BONUS = '\\cs(255,215,0)'    -- gold   : bonus chest
local C_PRED  = '\\cs(255,160,40)'   -- orange : likely bonus (last one left)
local C_UNK   = '\\cs(255,80,80)'    -- red    : not yet opened
local C_HEAD  = '\\cs(200,220,255)'  -- light blue : header
local C_DIM   = '\\cs(170,170,170)'  -- grey   : distances
local C_END   = '\\cr'

-- ---------------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------------
local function msg(text, color)
    windower.add_to_chat(color or 207, '[LimbusLedger] '..text)
end

local function commas(n)
    local s = tostring(math.floor(n + 0.5))
    local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
    return (out:gsub('^,', ''))
end

local function dist2(me, pos)
    local dx, dy, dz = me.x - pos.x, me.y - pos.y, me.z - pos.z
    return dx*dx + dy*dy + dz*dz
end

-- Nearest chest in a zone: returns sector, squared distance
local function nearest_chest(zone_id, me)
    local best, best_d2 = nil, math.huge
    for sector, pos in pairs(CHESTS[zone_id]) do
        local d2 = dist2(me, pos)
        if d2 < best_d2 then best, best_d2 = sector, d2 end
    end
    return best, best_d2
end

local function data_dir()
    local dir = windower.addon_path..'data/'
    if not windower.dir_exists(dir) then windower.create_dir(dir) end
    return dir
end

local function player_name()
    local player = windower.ffxi.get_player()
    return player and player.name or nil
end

-- ---------------------------------------------------------------------------
-- First load after the rename: copy LimbusHelper's data (settings, saved
-- chests, run history) from addons/LimbusHelper/data/. Runs once; the old
-- files are left as they are.
-- ---------------------------------------------------------------------------
local IMPORT_MARK = 'imported_from_limbushelper.txt'

local function import_old_data()
    local dir = data_dir()
    if windower.file_exists(dir..IMPORT_MARK) then return nil end
    local addons = windower.addon_path:gsub('[^/\\]+[/\\]$', '')
    local old = addons..'LimbusHelper/data/'
    local copied = 0
    if windower.dir_exists(old) then
        for _, name in ipairs(windower.get_dir(old) or {}) do
            local wanted = name == 'settings.xml' or name:match('^state_.+%.xml$')
                or name:match('^history_.+%.tsv$')
            if wanted and not windower.file_exists(dir..name) then
                local fin = io.open(old..name, 'rb')
                if fin then
                    local body = fin:read('*a')
                    fin:close()
                    local fout = io.open(dir..name, 'wb')
                    if fout then
                        fout:write(body)
                        fout:close()
                        copied = copied + 1
                    end
                end
            end
        end
    end
    local mark = io.open(dir..IMPORT_MARK, 'w')
    if mark then
        mark:write('LimbusHelper data checked on ', os.date('%Y-%m-%d %H:%M'), ': ', copied, ' files copied.\n')
        mark:close()
    end
    return copied
end

local imported = import_old_data()

-- ---------------------------------------------------------------------------
-- Display settings (data/settings.xml). Saved per character: Windower's config
-- library keeps a section for each character on top of <global>, so a
-- character that hasn't saved anything yet uses the global values, and the
-- right section is loaded again at login.
-- ---------------------------------------------------------------------------
local display_defaults = T{}
display_defaults.pos_x     = 8
display_defaults.pos_y     = 8
display_defaults.font_size = 11
display_defaults.font      = 'Consolas'   -- fixed width, so the columns line up
display_defaults.bg_alpha  = 200
display_defaults.ui        = 'nui'        -- 'nui': the game's window art; 'text': plain text overlay
display_defaults.scale     = 'ui'         -- nui window size: 'ui', 'one' or a number
display_defaults.win_x     = -1           -- nui window position (-1: start at pos_x / pos_y)
display_defaults.win_y     = -1
display_defaults.locked    = false   -- (2.5) //lim lock: the window can't be dragged
display_defaults.show_cards = true   -- (2.9) //lim cards on|off: the floor card squares
display_defaults.show_code  = true   -- (2.9) //lim code on|off: the Code marker

settings = config.load(display_defaults)

local disp = texts.new('', {
    pos   = {x = settings.pos_x, y = settings.pos_y},
    text  = {size = settings.font_size, font = settings.font},
    bg    = {alpha = settings.bg_alpha},
    flags = {draggable = true},
})
disp:color(255, 255, 255)

local loaded_ui = tostring(settings.ui)   -- the mode this load started in

-- Saves to the logged-in character's section (to <global> before login)
local function save_settings()
    if windower.ffxi.get_player() then
        settings:save()
    else
        settings:save('all')
    end
end

-- ---------------------------------------------------------------------------
-- Runtime state
-- ---------------------------------------------------------------------------
-- tracking[zone_id][sector]  = nil | 'std' | 'bonus'
-- run_order[zone_id]         = { {sector = 'NW', amount = 3000}, ... } in opening order
local tracking  = {[APOLLYON] = {}, [TEMENOS] = {}}
local run_order = {[APOLLYON] = {}, [TEMENOS] = {}}

-- Auto-reset bookkeeping: bumping reset_token[zone] cancels a pending reset
local reset_token   = {[APOLLYON] = 0, [TEMENOS] = 0}
local pending_reset = {[APOLLYON] = false, [TEMENOS] = false}

local active_zone      = nil
local manual_show      = false
local last_record_time = 0
local frame_count      = 0
local last_temp_text   = nil    -- (3.5) the Temporary bag last logged by //lim debug
local shown_text       = nil    -- last text put on the overlay
local user_hidden      = false  -- //lim hide
local zoning           = false  -- between leaving a zone and the next one loading
local in_cutscene      = false

local debug_mode = false
local debug_file = nil

-- ---------------------------------------------------------------------------
-- Sector state (per character, data/state_<Name>.xml)
-- ---------------------------------------------------------------------------
local state_defaults = T{}
for _, zone_id in ipairs(ZONES) do
    for _, s in ipairs(zone_sectors[zone_id]) do
        state_defaults[zone_key[zone_id]..'_'..s] = 'none'
    end
    state_defaults[zone_key[zone_id]..'_order'] = 'none'
end

local function init_player_state()
    if state then return end
    local name = player_name()
    if not name then return end   -- defer; login event will handle it
    state = config.load('data/state_'..name..'.xml', state_defaults)
end

-- Old (1.06) state files stored true/false; new ones store none/std/bonus
local function read_sector_value(v)
    if v == true or v == 'true' or v == 'std' then return 'std' end
    if v == 'bonus' then return 'bonus' end
    return nil
end

local function order_to_string(zone_id)
    local parts = {}
    for _, e in ipairs(run_order[zone_id]) do
        parts[#parts+1] = e.sector..e.amount
    end
    return #parts > 0 and table.concat(parts, '-') or 'none'
end

local function save_state()
    if not state then return end
    for _, zone_id in ipairs(ZONES) do
        local key = zone_key[zone_id]
        for _, s in ipairs(zone_sectors[zone_id]) do
            state[key..'_'..s] = tracking[zone_id][s] or 'none'
        end
        state[key..'_order'] = order_to_string(zone_id)
    end
    state:save()
end

local function load_state()
    if not state then return end
    for _, zone_id in ipairs(ZONES) do
        local key = zone_key[zone_id]
        tracking[zone_id]  = {}
        run_order[zone_id] = {}

        for _, s in ipairs(zone_sectors[zone_id]) do
            tracking[zone_id][s] = read_sector_value(state[key..'_'..s])
        end

        local seen = {}
        local order = state[key..'_order']
        if type(order) == 'string' then
            for sec, amt in order:gmatch('(%a+)(%d+)') do
                if tracking[zone_id][sec] and not seen[sec] then
                    run_order[zone_id][#run_order[zone_id]+1] = {sector = sec, amount = tonumber(amt)}
                    seen[sec] = true
                end
            end
        end
        -- Sectors marked opened but missing from the order (e.g. a 1.06 state file)
        for _, s in ipairs(zone_sectors[zone_id]) do
            local st = tracking[zone_id][s]
            if st and not seen[s] then
                run_order[zone_id][#run_order[zone_id]+1] =
                    {sector = s, amount = st == 'bonus' and BONUS_AMT or STANDARD_AMT}
            end
        end

        pending_reset[zone_id] = false   -- no live countdown after a reload
    end
end

local function remove_from_order(zone_id, sector)
    local list = run_order[zone_id]
    for i = #list, 1, -1 do
        if list[i].sector == sector then table.remove(list, i) end
    end
end

local function zone_has_bonus(zone_id)
    for _, s in ipairs(zone_sectors[zone_id]) do
        if tracking[zone_id][s] == 'bonus' then return true end
    end
    return false
end

-- If three sectors are standard and one is unopened, the unopened one is the likely bonus
local function predicted_bonus(zone_id)
    local unopened, std = nil, 0
    for _, s in ipairs(zone_sectors[zone_id]) do
        local st = tracking[zone_id][s]
        if st == 'bonus' then return nil end
        if st == 'std' then
            std = std + 1
        elseif unopened then
            return nil       -- more than one unopened
        else
            unopened = s
        end
    end
    if std == 3 then return unopened end
    return nil
end

-- ---------------------------------------------------------------------------
-- History (per character, data/history_<Name>.tsv)
-- One line per run: time, zone, chests in order, bonus sector, chest count, units
-- ---------------------------------------------------------------------------
local function history_path(name)
    name = name or player_name()
    if not name then return nil end
    return data_dir()..'history_'..name..'.tsv'
end

-- Names of every character with a history file, sorted
local function history_characters()
    local names = {}
    for _, file in ipairs(windower.get_dir(data_dir()) or {}) do
        local name = file:match('^history_(.+)%.tsv$')
        if name then names[#names+1] = name end
    end
    table.sort(names)
    return names
end

local function log_run(zone_id, bonus_sector)
    local path = history_path()
    if not path then return end
    local list  = run_order[zone_id]
    if #list == 0 then return end

    local seq, units = {}, 0
    for _, e in ipairs(list) do
        seq[#seq+1] = e.sector..':'..e.amount
        units = units + e.amount
    end
    local line = table.concat({
        os.date('%Y-%m-%d %H:%M:%S'),
        zone_name[zone_id],
        table.concat(seq, ','),
        bonus_sector or '-',
        tostring(#list),
        tostring(units),
    }, '\t')

    local f = io.open(path, 'a')
    if f then
        f:write(line, '\n')
        f:close()
    else
        msg('Could not write to '..path, 167)
    end
end

local function read_history(name)
    name = name or player_name()
    local runs = {}
    local path = history_path(name)
    if not path then return runs end
    local f = io.open(path, 'r')
    if not f then return runs end
    for line in f:lines() do
        local fields = {}
        for fld in line:gmatch('[^\t]+') do fields[#fields+1] = fld end
        if #fields >= 6 then
            local seq = {}
            for sec, amt in fields[3]:gmatch('(%a+):(%d+)') do
                seq[#seq+1] = {sector = sec, amount = tonumber(amt)}
            end
            runs[#runs+1] = {
                char  = name,
                time  = fields[1],
                zone  = fields[2],
                seq   = seq,
                bonus = fields[4] ~= '-' and fields[4] or nil,
                units = tonumber(fields[6]) or 0,
            }
        end
    end
    f:close()
    return runs
end

-- ---------------------------------------------------------------------------
-- Debug log (data/debug_YYYY-MM-DD.log)
-- ---------------------------------------------------------------------------
local function debug_close()
    if debug_file then debug_file:close() end
    debug_file = nil
end

local function debug_open()
    debug_close()
    local path = data_dir()..'debug_'..os.date('%Y-%m-%d')..'.log'
    debug_file = io.open(path, 'a')
    return path
end

local function debug_write(mode, text)
    if not debug_file then return end
    debug_file:write(os.date('%H:%M:%S'), ' [mode ', tostring(mode), '] ', text, '\n')
    debug_file:flush()
end

-- ---------------------------------------------------------------------------
-- (2.8) Floor cards and Codes: Temporary items (bag 3), read live each refresh.
-- Each sector's cards are consecutive item ids, floor 1 first. The counts are
-- the floors each part has as played; the game's items go higher (towers to F7,
-- Central F4), and a held card past the count widens that sector's row.
-- ---------------------------------------------------------------------------
local function setting_on(v) return v == true or v == 'true' end

local TEMP_BAG = 3
local CARDS = {
    [TEMENOS]  = {N  = {first = 9956, n = 7, max = 7}, W  = {first = 9963, n = 7, max = 7},
                  E  = {first = 9970, n = 7, max = 7}, C  = {first = 9977, n = 4, max = 4}},
    [APOLLYON] = {NW = {first = 9981, n = 5, max = 5}, SW = {first = 9986, n = 4, max = 4},
                  NE = {first = 9990, n = 5, max = 5}, SE = {first = 9995, n = 4, max = 4}},
}
local CODE_ITEM = {[TEMENOS] = 10044, [APOLLYON] = 10045}

-- The ids in the Temporary bag right now: id -> true
local function temp_items()
    local held = {}
    local ok, bag = pcall(windower.ffxi.get_items, TEMP_BAG)
    if ok and type(bag) == 'table' then
        for _, it in ipairs(bag) do
            if type(it) == 'table' and it.id and it.id > 0 then held[it.id] = true end
        end
    end
    return held
end

-- One sector's cards: a list of true/false, floor 1 first
local function sector_cards(zone_id, sector, held)
    local c = CARDS[zone_id] and CARDS[zone_id][sector]
    if not c then return {} end
    local n = c.n
    for k = c.max, c.n + 1, -1 do
        if held[c.first + k - 1] then n = k break end
    end
    local list = {}
    for k = 1, n do list[k] = held[c.first + k - 1] or false end
    return list
end

-- (3.5) What a Temporary item id is, if it's one of ours: 'Temenos N F2', 'Apollyon Code'
local function temp_item_label(id)
    for zone_id, secs in pairs(CARDS) do
        if CODE_ITEM[zone_id] == id then return zone_name[zone_id]..' Code' end
        for sec, c in pairs(secs) do
            if id >= c.first and id < c.first + c.max then
                return zone_name[zone_id]..' '..sec..' F'..(id - c.first + 1)
            end
        end
    end
    return nil
end

-- (3.5) The Temporary bag as text: our cards and Codes named, anything else by id
local function temp_items_text(held)
    local ids = {}
    for id in pairs(held) do ids[#ids+1] = id end
    table.sort(ids)
    local parts = {}
    for _, id in ipairs(ids) do
        parts[#parts+1] = id..(temp_item_label(id) and (' ('..temp_item_label(id)..')') or '')
    end
    return #parts > 0 and table.concat(parts, ', ') or 'empty'
end

-- ---------------------------------------------------------------------------
-- What the window shows. Built once per refresh and drawn either as the
-- nui game window or as the plain text overlay.
--
-- view = { title, sections = { section, ... }, footer, footer_kind, code }
-- section = { zone_id, name, opened, bonus, code, rows = { row, row, row, row } }
-- row = { label, tag, kind ('std'|'bonus'|'pred'|'unk'), nearest,
--         cards = { true/false per floor } }
-- ---------------------------------------------------------------------------
local function build_section(zone_id, me, held)
    local data      = tracking[zone_id]
    local predicted = predicted_bonus(zone_id)

    local dists, nearest = {}, nil
    if me then
        local best = math.huge
        for _, s in ipairs(zone_sectors[zone_id]) do
            local d2 = dist2(me, CHESTS[zone_id][s])
            dists[s] = math.sqrt(d2)
            if d2 < best then best, nearest = d2, s end
        end
    end

    local sec = {zone_id = zone_id, name = zone_name[zone_id], opened = 0,
                 bonus = zone_has_bonus(zone_id), code = held[CODE_ITEM[zone_id]] or false, rows = {}}
    for _, s in ipairs(zone_sectors[zone_id]) do
        local st = data[s]
        local kind, tag
        if st == 'bonus' then
            kind, tag = 'bonus', 'BONUS!'
        elseif st == 'std' then
            kind, tag = 'std', 'Opened'
        elseif s == predicted then
            kind, tag = 'pred', 'Bonus?'
        else
            kind, tag = 'unk', 'Unopened'
        end
        if st then sec.opened = sec.opened + 1 end
        sec.rows[#sec.rows+1] = {label = s, tag = tag, kind = kind,
                                 nearest = (s == nearest),
                                 cards = setting_on(settings.show_cards) and sector_cards(zone_id, s, held) or {}}
        -- (3.5) every card of this sector is in: the sector's name turns green
        local row = sec.rows[#sec.rows]
        row.complete = #row.cards > 0
        for _, have in ipairs(row.cards) do
            if not have then row.complete = false end
        end
    end
    return sec
end

local function build_view()
    local view = {sections = {}}
    local held = temp_items()
    if active_zone then
        local sec = build_section(active_zone, windower.ffxi.get_mob_by_target('me'), held)
        local predicted = predicted_bonus(active_zone)
        view.title = zone_name[active_zone]
        view.sections[1] = sec
        view.code = sec.code
        view.show_code = setting_on(settings.show_code)
        if sec.bonus then
            view.footer_kind = 'bonus'
            view.footer = pending_reset[active_zone]
                and ('Bonus! Resets in '..RESET_DELAY..'s')
                or 'Bonus! //lim reset'
        elseif sec.opened == 4 then
            -- (3.6) all four open, none was the bonus
            view.footer_kind = 'dim'
            view.footer = pending_reset[active_zone]
                and ('No bonus, resets '..RESET_DELAY..'s')
                or 'No bonus. //lim reset'
        elseif predicted then
            view.footer_kind = 'pred'
            view.footer = predicted..' is the bonus?'
        elseif sec.opened == 0 then
            view.footer_kind = 'dim'
            view.footer = 'Open a chest to start'
        else
            view.footer_kind = 'dim'
            view.footer = (4 - sec.opened)..' chests left'
        end
    else
        view.title = 'Limbus'
        view.sections[1] = build_section(APOLLYON, nil, held)
        view.sections[2] = build_section(TEMENOS, nil, held)
        view.show_code = setting_on(settings.show_code)
    end
    return view
end

-- Every footer the window can show, so its width never changes
local function footer_candidates()
    local longest = 'NW'
    return {
        'Bonus! Resets in '..RESET_DELAY..'s',
        'No bonus, resets '..RESET_DELAY..'s',
        'No bonus. //lim reset',
        'Bonus! //lim reset',
        longest..' is the bonus?',
        'Open a chest to start',
        '3 chests left',
    }
end

-- ---------------------------------------------------------------------------
-- Plain text overlay (the fallback, and //lim ui text)
-- ---------------------------------------------------------------------------
local TEXT_COLOR = {std = C_STD, bonus = C_BONUS, pred = C_PRED, unk = C_UNK, dim = C_DIM}

local function view_to_text(view)
    local lines = {}
    for i, sec in ipairs(view.sections) do
        if i > 1 then lines[#lines+1] = '' end
        lines[#lines+1] = C_HEAD..'=== '..sec.name..' ==='..C_END
        for _, r in ipairs(sec.rows) do
            local row = (r.complete and (C_STD..r.label..C_END) or r.label)..string.rep(' ', 3 - #r.label)..': '
                ..TEXT_COLOR[r.kind]..r.tag..string.rep(' ', 9 - #r.tag)..C_END
            if #(r.cards or {}) > 0 then
                local got = ''
                for _, have in ipairs(r.cards) do got = got..(have and '#' or '-') end
                row = row..C_STD..got..C_END..string.rep(' ', 6 - #got)
            end
            if r.nearest then row = row..' <' end
            lines[#lines+1] = row
        end
    end
    local codes = {}
    if view.show_code then
        for _, sec in ipairs(view.sections) do
            codes[#codes+1] = (sec.code and C_STD or C_DIM)..sec.name..' Code'..C_END
        end
    end
    if (view.footer and view.footer_kind ~= 'dim') or #codes > 0 then lines[#lines+1] = '' end
    if view.footer and view.footer_kind ~= 'dim' then
        lines[#lines+1] = TEXT_COLOR[view.footer_kind]..view.footer..'.'..C_END
    end
    if #codes > 0 then
        lines[#lines+1] = table.concat(codes, '   ')
    end
    return table.concat(lines, '\n')
end

local function text_show(view)
    local text = view_to_text(view)
    if text ~= shown_text then
        disp:text(text)
        shown_text = text
    end
    disp:show()
end

-- ---------------------------------------------------------------------------
-- nui: the window drawn with the game's own art (libs/_limbusledger.dll)
-- ---------------------------------------------------------------------------
local nui          = nil     -- the module, once loaded
local nui_state    = 'off'   -- off (text by choice) | waiting (retrying start) | live | failed
local nui_note     = nil     -- why it isn't drawing, for //lim ui
local nui_retry_at = 0
local nui_tries    = 0
local NUI_LAYER    = 1
local cur_style    = nil
local moji         = nil     -- the game font's advance widths, ASCII 0x20-0x7F
local view_f       = 1       -- one Lua unit, in window px
local uiscale      = 1       -- window px per UI px (mouse events are in UI px)
local screen_w, screen_h = 1920, 1080   -- the screen, in Lua units

-- what's on screen: position and size in Lua units, the layer text sent
local win  = {x = 0, y = 0, w = 0, h = 0, shown = false, sent = nil, px = nil, py = nil}
local drag = nil             -- {dx, dy} while the window is being dragged

-- Layout, in Lua units (UI px at scale 'ui')
local PAD_X, PAD_TOP, PAD_BOTTOM = 14, 13, 11
local LINE, GAP = 17, 7

local NUI_COLOR = {
    std   = '50FF80FF',  -- green  : opened
    bonus = 'FFD700FF',  -- gold   : bonus
    pred  = 'FFA028FF',  -- orange : likely bonus
    unk   = 'FF6060FF',  -- red    : unopened
    dim   = 'A8B0BCFF',  -- grey   : distances, notes
    head  = 'C8DCFFFF',  -- light blue : section names
    text  = 'E8E8E8FF',
    rule  = 'FFFFFF28',  -- thin separator lines
    near  = 'FFFFFF16',  -- highlight behind the nearest chest's row
    nocard = 'FFFFFF26', -- (2.8) an empty card square
    nocode = '6E7480FF', -- (2.9) "Code" when you don't hold one
}
local CARD_SQ, CARD_GAP = 9, 3   -- (2.8) card squares and the gap between them
local CODE_TXT = 'Code'

local function nui_load()
    if tostring(settings.ui) == 'text' then
        nui_state, nui_note = 'off', 'plain text overlay, by choice (//lim ui nui for the game window)'
        return
    end
    local dll = windower.addon_path..'libs/_limbusledger.dll'
    if not windower.file_exists(dll) then
        nui_state, nui_note = 'failed', 'libs/_limbusledger.dll is missing: build it (see the README)'
        msg('libs/_limbusledger.dll is missing, so the plain text overlay is used. See the README to build it.', 167)
        return
    end
    package.cpath = windower.addon_path:gsub('\\', '/')..'libs/?.dll;'..package.cpath
    local ok, mod = pcall(require, '_limbusledger')
    if not ok or type(mod) ~= 'table' then
        nui_state, nui_note = 'failed', 'could not load the DLL: '..tostring(mod)
        msg('Could not load libs/_limbusledger.dll ('..tostring(mod)..'). Using the plain text overlay.', 167)
        return
    end
    nui, nui_state, nui_retry_at = mod, 'waiting', 0
end

-- The coordinate space: one Lua unit is view_f window px
local function nui_screen()
    local ws = windower.get_windower_settings()
    local xr, yr = ws.x_res or 1920, ws.y_res or 1080
    local uxr = ws.ui_x_res or xr
    uiscale = (uxr > 0) and xr / uxr or 1
    local s = tostring(settings.scale)
    if s == 'ui' then
        view_f = uiscale
    elseif s == 'one' then
        view_f = 1
    else
        view_f = tonumber(s) or uiscale
    end
    view_f = math.min(math.max(view_f, 0.25), 4)
    nui.screen(xr, yr, true, view_f)
    screen_w, screen_h = xr / view_f, yr / view_f
end

local function text_w(str)
    local w = 0
    for i = 1, #str do
        local b = str:byte(i)
        if b < 32 or b > 127 then b = 63 end
        w = w + ((moji and moji[b - 31]) or 7)
    end
    return w
end

local function fx(n) return tostring(math.floor(n + 0.5)) end

local function cmd_line(t, ...)
    local parts = {...}
    for i = 1, #parts do parts[i] = tostring(parts[i]) end
    t[#t+1] = table.concat(parts, '\t')
end

-- Column widths, from the game font's own advances
local function layout_columns(view)
    local col = {}
    col.marker = text_w('>') + 5
    local label_w = 0
    for _, sec in ipairs(view.sections) do
        for _, r in ipairs(sec.rows) do label_w = math.max(label_w, text_w(r.label)) end
    end
    col.label = label_w + 12
    col.tag = math.max(text_w('Unopened'), text_w('Opened'), text_w('BONUS!'), text_w('Bonus?')) + 16
    -- (2.8) room for the widest sector's card squares, then a gap before the distance
    local most = 0
    for _, sec in ipairs(view.sections) do
        for _, r in ipairs(sec.rows) do
            local c = CARDS[sec.zone_id] and CARDS[sec.zone_id][r.label]
            local base = setting_on(settings.show_cards) and c and c.n or 0
            most = math.max(most, base, #(r.cards or {}))
        end
    end
    col.cards = most > 0 and (most * (CARD_SQ + CARD_GAP) - CARD_GAP) or 0
    local content = col.marker + col.label + col.tag + col.cards
    local code_w = view.show_code and (12 + text_w(CODE_TXT)) or 0
    for _, f in ipairs(footer_candidates()) do
        content = math.max(content, text_w(f) + code_w)
    end
    for _, sec in ipairs(view.sections) do
        content = math.max(content, text_w(sec.name) + code_w)
    end
    col.content = content
    return col
end

-- Builds the layer (at 0,0; placed with layer_pos) and returns it with its size
local function nui_layout(view)
    local col = layout_columns(view)
    local W = col.content + 2 * PAD_X
    local body = {}
    local y = PAD_TOP
    local x_label = PAD_X + col.marker
    local x_tag   = x_label + col.label
    local x_cards = x_tag + col.tag
    local right   = W - PAD_X

    for i, sec in ipairs(view.sections) do
        if i > 1 then y = y + GAP end
        if #view.sections > 1 then
            cmd_line(body, 'T', fx(PAD_X), fx(y), NUI_COLOR.head, sec.name)
            if view.show_code then
                -- (3.7) in line with the card squares; at the right edge when they're hidden
                local cx = (col.cards >= text_w(CODE_TXT)) and x_cards or (right - text_w(CODE_TXT))
                cmd_line(body, 'T', fx(cx), fx(y),
                         sec.code and NUI_COLOR.std or NUI_COLOR.nocode, CODE_TXT)
            end
            y = y + LINE
        end

        -- (2.6-2.7) no "Opened n/4" row or gauge: the rows show which chests are open

        for _, r in ipairs(sec.rows) do
            if r.nearest then
                cmd_line(body, 'R', fx(PAD_X - 5), fx(y - 1), fx(right + 5), fx(y + LINE - 1), NUI_COLOR.near)
                cmd_line(body, 'T', fx(PAD_X), fx(y), NUI_COLOR.text, '>')
            end
            cmd_line(body, 'T', fx(x_label), fx(y), r.complete and NUI_COLOR.std or NUI_COLOR.text, r.label)
            cmd_line(body, 'T', fx(x_tag), fx(y), NUI_COLOR[r.kind], r.tag)
            -- (2.8) one square per floor card, green once it's in the Temporary bag
            local sy = y + math.floor((16 - CARD_SQ) / 2 + 0.5)
            for k, have in ipairs(r.cards or {}) do
                local sx = x_cards + (k - 1) * (CARD_SQ + CARD_GAP)
                cmd_line(body, 'R', fx(sx), fx(sy), fx(sx + CARD_SQ), fx(sy + CARD_SQ),
                         have and NUI_COLOR.std or NUI_COLOR.nocard)
            end
            y = y + LINE
        end
    end

    if view.footer then
        y = y + 2
        cmd_line(body, 'R', fx(PAD_X), fx(y), fx(right), fx(y + 1), NUI_COLOR.rule)
        y = y + 5
        cmd_line(body, 'T', fx(PAD_X), fx(y), NUI_COLOR[view.footer_kind], view.footer)
        if view.show_code then
            cmd_line(body, 'T', fx(right - text_w(CODE_TXT)), fx(y),
                     view.code and NUI_COLOR.std or NUI_COLOR.nocode, CODE_TXT)
        end
        y = y + LINE
    end

    local H = y + PAD_BOTTOM
    local out = {}
    cmd_line(out, 'W', 0, 0, fx(W), fx(H), view.title or '')
    for _, line in ipairs(body) do out[#out+1] = line end
    return table.concat(out, '\n'), math.floor(W + 0.5), math.floor(H + 0.5)
end

local function nui_clamp()
    win.x = math.max(0, math.min(win.x, screen_w - win.w))
    win.y = math.max(0, math.min(win.y, screen_h - win.h))
end

local function nui_place()
    nui_clamp()
    local px, py = math.floor(win.x + 0.5), math.floor(win.y + 0.5)
    if px ~= win.px or py ~= win.py then
        nui.layer_pos(NUI_LAYER, px, py)
        win.px, win.py = px, py
    end
end

local function nui_hide()
    if nui and win.shown then
        nui.layer(NUI_LAYER)
        win.shown, win.sent, win.px, win.py = false, nil, nil, nil
    end
    drag = nil
end

local function nui_show(view)
    local text, W, H = nui_layout(view)
    win.w, win.h = W, H
    if text ~= win.sent then
        local ok, err = nui.layer(NUI_LAYER, 0, text)
        if not ok then nui_note = 'layer refused: '..tostring(err) end
        win.sent, win.shown = text, true
        win.px, win.py = nil, nil        -- place it again after a new layer
    end
    nui_place()
end

local function win_from_settings()
    win.x = (tonumber(settings.win_x) or -1) >= 0 and tonumber(settings.win_x) or tonumber(settings.pos_x) or 8
    win.y = (tonumber(settings.win_y) or -1) >= 0 and tonumber(settings.win_y) or tonumber(settings.pos_y) or 8
    win.px, win.py = nil, nil
end

local function nui_try_start()
    nui_tries = nui_tries + 1
    nui_screen()
    local ok, m, retry = nui.start()
    if ok then
        nui_state, nui_note = 'live', nil
        local wt = nui.wtread()
        if wt then nui.wintype(wt) cur_style = wt end
        local okm, mt = pcall(nui.metrics)
        moji = (okm and type(mt) == 'table' and type(mt.moji) == 'table') and mt.moji or nil
        win_from_settings()
        win.sent = nil
        disp:hide()
    elseif retry then
        nui_state, nui_note = 'waiting', tostring(m)
        nui_retry_at = os.time() + 5
        if nui_tries == 3 then
            msg('Waiting for the game window drawing to start ('..tostring(m)..'); the text overlay is used meanwhile.', 8)
        end
    else
        nui_state, nui_note = 'failed', tostring(m)
        msg('The game window can\'t be drawn ('..tostring(m)..'). Using the plain text overlay; //lim ui says more.', 167)
        pcall(nui.stop)
    end
end

-- ---------------------------------------------------------------------------
-- Refresh: draw the view the current way, or hide everything
-- ---------------------------------------------------------------------------
local function hide_display()
    disp:hide()
    nui_hide()
end

local function refresh_display()
    -- (3.4) In Apollyon / Temenos an event (status 4: the Limbus NPC menus) doesn't hide it
    if user_hidden or zoning or (in_cutscene and not active_zone) or not (active_zone or manual_show) then
        hide_display()
        return
    end
    local view = build_view()
    if nui_state == 'live' then
        disp:hide()
        nui_show(view)
    else
        nui_hide()
        text_show(view)
    end
end

-- ---------------------------------------------------------------------------
-- Reset / record
-- ---------------------------------------------------------------------------
local function cancel_reset(zone_id)
    reset_token[zone_id]   = reset_token[zone_id] + 1
    pending_reset[zone_id] = false
end

-- log_unfinished: write a no-bonus run to history (manual reset of a partial run)
local function reset_zone(zone_id, log_unfinished)
    -- (3.6) a run of all four is logged when the fourth opens, so not again here
    if log_unfinished and #run_order[zone_id] > 0 and #run_order[zone_id] < 4 and not zone_has_bonus(zone_id) then
        log_run(zone_id, nil)
    end
    cancel_reset(zone_id)
    tracking[zone_id]  = {}
    run_order[zone_id] = {}
    save_state()
    refresh_display()
end

local function schedule_reset(zone_id)
    cancel_reset(zone_id)
    local token = reset_token[zone_id]
    pending_reset[zone_id] = true
    coroutine.schedule(function()
        if reset_token[zone_id] ~= token then return end   -- cancelled
        if active_zone ~= zone_id then
            pending_reset[zone_id] = false
            return
        end
        reset_zone(zone_id, false)
        msg('Tracking reset. Find the next bonus!', 167)
    end, RESET_DELAY)
end

local function record_chest(zone_id, sector, amount)
    local is_bonus = amount > STANDARD_AMT

    remove_from_order(zone_id, sector)
    tracking[zone_id][sector] = is_bonus and 'bonus' or 'std'
    run_order[zone_id][#run_order[zone_id]+1] = {sector = sector, amount = amount}
    save_state()

    local where = zone_name[zone_id]..' '..sector
    if is_bonus then
        log_run(zone_id, sector)
        msg('BONUS ('..commas(amount)..') at '..where..'!  Tracking resets in '..RESET_DELAY..' seconds...', 158)
        schedule_reset(zone_id)
    else
        msg('Standard ('..commas(amount)..') at '..where..'.', 167)
        -- (3.6) all four opened and none was the bonus: log it and start over
        local all = true
        for _, s in ipairs(zone_sectors[zone_id]) do
            if not tracking[zone_id][s] then all = false end
        end
        if all then
            log_run(zone_id, nil)
            msg('All four '..zone_name[zone_id]..' chests opened, no bonus this time. Tracking resets in '
                ..RESET_DELAY..' seconds...', 167)
            schedule_reset(zone_id)
        end
    end

    refresh_display()
end

-- ---------------------------------------------------------------------------
-- Sector name helpers
-- ---------------------------------------------------------------------------
local function valid_sector(s, zone_id)
    for _, v in ipairs(zone_sectors[zone_id]) do
        if v == s then return true end
    end
    return false
end

local function zone_for_sector(s)
    for _, zone_id in ipairs(ZONES) do
        if valid_sector(s, zone_id) then return zone_id end
    end
    return nil
end

local function sector_list_str(zone_id)
    return table.concat(zone_sectors[zone_id], '|')
end

-- ---------------------------------------------------------------------------
-- Incoming text: detect chest reward messages
-- ---------------------------------------------------------------------------
windower.register_event('incoming text', function(original, modified, mode)
    if debug_mode then debug_write(mode, original) end
    if not active_zone then return end

    -- "Acquired Temenos Units: 3000" / "Acquired Apollyon Units: 5000"
    local zone_str, amt_str = original:match('Acquired (%a+) Units: (%d+)')
    if not zone_str then return end

    local amount = tonumber(amt_str)
    if amount < STANDARD_AMT or amount > BONUS_AMT then return end

    if (zone_str == 'Apollyon') ~= (active_zone == APOLLYON) then
        msg('Units message zone ('..zone_str..') does not match the current zone; ignored.', 8)
        return
    end

    local me = windower.ffxi.get_mob_by_target('me')
    if not me then
        msg('Chest reward ('..amount..') seen but could not read your position. '
            ..'Use //lim sector <'..sector_list_str(active_zone)..'> '..amount..' to log it.', 8)
        return
    end

    -- Distance first: a ??? far from any chest must not start the cooldown
    local sector, d2 = nearest_chest(active_zone, me)
    if d2 > CHEST_DIST * CHEST_DIST then return end

    -- Cooldown: guard against duplicate lines from the same opening
    local now = os.time()
    if now - last_record_time < RECORD_COOLDOWN then return end
    last_record_time = now

    record_chest(active_zone, sector, amount)
end)

-- ---------------------------------------------------------------------------
-- Live distance updates
-- ---------------------------------------------------------------------------
local style_count = 0

-- (2.3) Nexus, the manager for the nui addons, decides which window is drawn on top where two
-- overlap; this tells it where the window is (nexus_client.lua finds Nexus by itself).
local nexus = require('nexus_client')
nexus.setup{
    command = 'lim',
    nui = function() return nui_state == 'live' and nui or nil end,
    rects = function()
        if nui_state ~= 'live' or not win.shown then return {} end
        return {nexus.box(win.x, win.y, win.w, win.h, view_f)}
    end,
    state = function() return {shown = win.shown and true or false, locked = settings.locked and true or false} end,
    verbs = {show = 'show', hide = 'hide', lock = 'lock', unlock = 'unlock'},
}

windower.register_event('prerender', function()
    nexus.tick()
    if nui_state == 'waiting' and os.time() >= nui_retry_at then
        nui_try_start()
        if nui_state ~= 'waiting' then refresh_display() end
    end

    frame_count = frame_count + 1
    if frame_count < REFRESH_FRAMES then return end
    frame_count = 0

    -- (3.5) //lim debug: log the Temporary bag whenever it changes
    if debug_mode then
        local text = temp_items_text(temp_items())
        if text ~= last_temp_text then
            debug_write('temp', 'Temporary bag: '..text)
            last_temp_text = text
        end
    end

    -- cutscenes (status 4): hide, like the game's own windows
    local player = windower.ffxi.get_player()
    local cut = player and player.status == 4 or false
    local changed = cut ~= in_cutscene
    in_cutscene = cut

    -- follow the window style chosen in the game's config, every ~5s
    if nui_state == 'live' then
        style_count = style_count + 1
        if style_count >= 10 then
            style_count = 0
            local wt = nui.wtread()
            if wt and wt ~= cur_style then
                nui.wintype(wt)
                cur_style, win.sent = wt, nil
                changed = true
            end
        end
    end

    if active_zone or manual_show or changed then refresh_display() end
end)

-- ---------------------------------------------------------------------------
-- Zoning: hide from leaving a zone until the next one loads
-- ---------------------------------------------------------------------------
windower.register_event('outgoing chunk', function(id)
    if id == 0x00D and not zoning then      -- the game asks to zone out
        zoning = true
        refresh_display()
    end
end)

windower.register_event('incoming chunk', function(id)
    if id == 0x00B and not zoning then      -- the server zones you out
        zoning = true
        refresh_display()
    end
end)

-- ---------------------------------------------------------------------------
-- Remember where the overlay was dragged to
-- ---------------------------------------------------------------------------
-- Mouse event types: 0 move, 1 left down, 2 left up, 3 right down, 4 right up
windower.register_event('mouse', function(type, mx, my, delta, blocked)
    if nui_state == 'live' then
        if not win.shown then drag = nil return end
        local x, y = mx * uiscale / view_f, my * uiscale / view_f
        local inside = x >= win.x and x < win.x + win.w and y >= win.y and y < win.y + win.h
        if type == 0 then
            if drag then
                win.x, win.y = x - drag.dx, y - drag.dy
                nui_place()
                return true
            end
        elseif type == 1 then
            if inside and not blocked then
                if not settings.locked then drag = {dx = x - win.x, dy = y - win.y} end
                return true                 -- locked: the click still doesn't reach the game
            end
        elseif type == 2 then
            if drag then
                drag = nil
                settings.win_x, settings.win_y = math.floor(win.x + 0.5), math.floor(win.y + 0.5)
                save_settings()
                return true
            end
        elseif (type == 3 or type == 4) and inside then
            return true                     -- clicks on the window don't reach the game
        end
        return
    end

    -- text overlay: remember where it was dragged
    if type ~= 2 then return end
    local x, y = disp:pos()
    if x and y and (x ~= settings.pos_x or y ~= settings.pos_y) then
        settings.pos_x, settings.pos_y = x, y
        save_settings()
    end
end)

-- ---------------------------------------------------------------------------
-- Zone change / load / login
-- ---------------------------------------------------------------------------
local function enter_zone(zone)
    if zone_name[zone] then
        active_zone = zone
        manual_show = false
        refresh_display()
    else
        active_zone = nil
        refresh_display()
    end
end

windower.register_event('zone change', function(new_zone, old_zone)
    if zone_name[old_zone] and pending_reset[old_zone] then
        cancel_reset(old_zone)      -- left during the countdown: keep the bonus showing
    end
    zoning = false
    enter_zone(new_zone)
end)

local function start_up()
    init_player_state()
    if not state then return end
    load_state()
    enter_zone(windower.ffxi.get_info().zone)
end

windower.register_event('load', start_up)

-- Put this character's window settings on screen (config has reloaded them at login)
local function apply_settings()
    if tostring(settings.ui) ~= loaded_ui then
        local name = player_name() or 'this character'
        msg(name..' uses '..(tostring(settings.ui) == 'text' and 'the plain text overlay' or 'the game window')..'; reloading.')
        windower.send_command('lua r limbusledger')
        return
    end
    disp:pos(settings.pos_x, settings.pos_y)
    disp:font(settings.font)
    disp:size(settings.font_size)
    disp:bg_alpha(settings.bg_alpha)
    if nui_state == 'live' then
        nui_screen()
        win_from_settings()
        win.sent = nil
    end
    refresh_display()
end

windower.register_event('login', function()
    state = nil       -- a different character may have logged in
    start_up()
    -- config reloads this character's settings in its own login handler; apply them just after
    coroutine.schedule(apply_settings, 1)
end)

windower.register_event('logout', function()
    active_zone = nil
    hide_display()
end)

windower.register_event('unload', function()
    nexus.unload()
    if nui then pcall(nui.stop) end
    debug_close()
end)

-- ---------------------------------------------------------------------------
-- Stats / history output
-- ---------------------------------------------------------------------------
local function zone_from_arg(arg)
    if not arg or arg == '' then return nil end
    arg = arg:lower()
    if ('apollyon'):sub(1, #arg) == arg then return APOLLYON end
    if ('temenos'):sub(1, #arg) == arg then return TEMENOS end
    return false
end

-- Work out who/what a stats or history command is about.
-- Arguments can come in any order: a character name, "all", a zone, a number.
-- Returns who ('all' or a character name), zone_id or nil, number or nil; or nil + error.
local function parse_view_args(args)
    local who, zone_id, n = player_name(), nil, nil
    local chars = history_characters()
    for _, arg in ipairs(args) do
        local low = arg:lower()
        local char_match = nil
        for _, c in ipairs(chars) do
            if c:lower() == low then char_match = c end
        end
        if low == 'all' then
            who = 'all'
        elseif char_match then
            who = char_match
        elseif tonumber(arg) then
            n = tonumber(arg)
        else
            local z = zone_from_arg(arg)
            if not z then
                return nil, 'No character or zone called "'..arg..'". Characters with runs: '
                    ..(#chars > 0 and table.concat(chars, ', ') or 'none yet')..'.'
            end
            zone_id = z
        end
    end
    if not who then return nil, 'No character logged in; use //lim stats <name> or all.' end
    return who, zone_id, n
end

local function runs_for(who)
    if who ~= 'all' then return read_history(who) end
    local runs = {}
    for _, name in ipairs(history_characters()) do
        for _, r in ipairs(read_history(name)) do runs[#runs+1] = r end
    end
    table.sort(runs, function(a, b) return a.time < b.time end)
    return runs
end

local function zone_stats(runs, zone_id)
    local st = {runs = 0, bonus = 0, units = 0, pos_sum = 0, by_sector = {}, by_pos = {0, 0, 0, 0}}
    for _, s in ipairs(zone_sectors[zone_id]) do st.by_sector[s] = 0 end
    for _, r in ipairs(runs) do
        if r.zone == zone_name[zone_id] then
            st.runs  = st.runs + 1
            st.units = st.units + r.units
            if r.bonus then
                st.bonus = st.bonus + 1
                st.by_sector[r.bonus] = (st.by_sector[r.bonus] or 0) + 1
                for i, e in ipairs(r.seq) do
                    if e.sector == r.bonus then
                        st.pos_sum = st.pos_sum + i
                        if st.by_pos[i] then st.by_pos[i] = st.by_pos[i] + 1 end
                        break
                    end
                end
            end
        end
    end
    return st
end

local function print_zone_detail(label, st, zone_id)
    windower.add_to_chat(207, '=== '..zone_name[zone_id]..' - '..label..': '
        ..st.runs..' runs ('..st.bonus..' with a bonus) ===')
    if st.runs == 0 then return end
    if st.bonus > 0 then
        local parts = {}
        for _, s in ipairs(zone_sectors[zone_id]) do
            parts[#parts+1] = s..' '..st.by_sector[s]
        end
        windower.add_to_chat(207, '  Bonus by sector: '..table.concat(parts, '  |  '))
        windower.add_to_chat(207, ('  Chests to find the bonus: avg %.1f  (1st %d, 2nd %d, 3rd %d, 4th %d)')
            :format(st.pos_sum / st.bonus, st.by_pos[1], st.by_pos[2], st.by_pos[3], st.by_pos[4]))
    end
    windower.add_to_chat(207, '  Units: '..commas(st.units)..' total, '..commas(st.units / st.runs)..' per run')
end

local function character_line(name, st)
    local avg = st.bonus > 0 and ('%.1f'):format(st.pos_sum / st.bonus) or '-'
    local per = st.runs > 0 and commas(st.units / st.runs) or '-'
    return ('  %-12s %3d runs  %3d bonus  avg %s chests  %s units/run'):format(
        name, st.runs, st.bonus, avg, per)
end

local function show_stats(args)
    local who, zone_id, err = parse_view_args(args)
    if not who then msg(zone_id, 8) return end

    local zones = (zone_id and {zone_id}) or (active_zone and {active_zone}) or ZONES

    if who ~= 'all' then
        local runs = read_history(who)
        if #runs == 0 then msg('No runs logged yet for '..who..'.') return end
        for _, z in ipairs(zones) do
            print_zone_detail(who, zone_stats(runs, z), z)
        end
        return
    end

    local chars = history_characters()
    if #chars == 0 then msg('No runs logged yet.') return end
    local per_char = {}
    for _, name in ipairs(chars) do per_char[name] = read_history(name) end
    local all_runs = runs_for('all')

    for _, z in ipairs(zones) do
        windower.add_to_chat(207, '=== '..zone_name[z]..' by character ===')
        for _, name in ipairs(chars) do
            local st = zone_stats(per_char[name], z)
            if st.runs > 0 then windower.add_to_chat(207, character_line(name, st)) end
        end
        print_zone_detail('all characters', zone_stats(all_runs, z), z)
    end
end

local function show_history(args)
    local who, zone_id, n = parse_view_args(args)
    if not who then msg(zone_id, 8) return end

    local runs = {}
    for _, r in ipairs(runs_for(who)) do
        if not zone_id or r.zone == zone_name[zone_id] then runs[#runs+1] = r end
    end
    if #runs == 0 then
        msg('No runs logged yet'..(who == 'all' and '' or ' for '..who)..'.')
        return
    end

    n = math.min(math.max(math.floor(n or 5), 1), 20)
    local first = math.max(1, #runs - n + 1)
    windower.add_to_chat(207, '=== Last '..(#runs - first + 1)..' runs ('
        ..(who == 'all' and 'all characters' or who)..') ===')
    for i = first, #runs do
        local r = runs[i]
        local seq = {}
        for _, e in ipairs(r.seq) do
            seq[#seq+1] = e.sector..(e.sector == r.bonus and '*' or '')
        end
        local who_col = who == 'all' and ('%-12s '):format(r.char) or ''
        windower.add_to_chat(207, ('  %s  %s%-8s  %-16s %s'):format(
            r.time:sub(6, 16), who_col, r.zone, table.concat(seq, ' > '),
            r.bonus and ('('..commas(r.units)..')') or '(no bonus)'))
    end
end

-- Take the last run out of this character's history and put it back on the
-- overlay, so a wrong result can be fixed (//lim sector) or cleared (//lim reset).
local function undo_last_run(force)
    local name = player_name()
    local path = name and history_path(name)
    local f = path and io.open(path, 'r')
    if not f then msg('No runs logged yet.') return end
    local lines = {}
    for line in f:lines() do
        if line:match('%S') then lines[#lines+1] = line end
    end
    f:close()
    if #lines == 0 then msg('No runs logged yet.') return end

    local fields = {}
    for fld in lines[#lines]:gmatch('[^\t]+') do fields[#fields+1] = fld end
    local zone_id = nil
    for _, z in ipairs(ZONES) do
        if zone_name[z] == fields[2] then zone_id = z end
    end
    if not zone_id or not fields[3] then
        msg('The last line of '..path..' is not a run this addon wrote; nothing changed.', 167)
        return
    end

    if #run_order[zone_id] > 0 and not force then
        msg(zone_name[zone_id]..' has chests logged in the current run. '
            ..'//lim undo force replaces them with the undone run.', 8)
        return
    end

    table.remove(lines)
    local out = io.open(path, 'w')
    if not out then msg('Could not write to '..path, 167) return end
    for _, line in ipairs(lines) do out:write(line, '\n') end
    out:close()

    cancel_reset(zone_id)
    tracking[zone_id]  = {}
    run_order[zone_id] = {}
    for sec, amt in fields[3]:gmatch('(%a+):(%d+)') do
        amt = tonumber(amt)
        if valid_sector(sec, zone_id) then
            remove_from_order(zone_id, sec)
            tracking[zone_id][sec] = amt > STANDARD_AMT and 'bonus' or 'std'
            run_order[zone_id][#run_order[zone_id]+1] = {sector = sec, amount = amt}
        end
    end
    save_state()
    refresh_display()

    msg('Removed the run from '..fields[1]..' ('..zone_name[zone_id]..': '
        ..fields[3]:gsub(':%d+', ''):gsub(',', ' > ')..') from history and put it back on the window.')
    msg('Fix a chest with //lim sector <sector> <amount>, or clear it with //lim reset.')
end

-- ---------------------------------------------------------------------------
-- Addon commands
-- ---------------------------------------------------------------------------
windower.register_event('addon command', function(cmd, ...)
    if nexus.command(cmd, ...) then return end
    local args = {...}
    cmd = cmd and cmd:lower() or 'help'

    if cmd == 'reset' then
        local zone_id = zone_from_arg(args[1])
        if zone_id == false then
            msg('Unknown zone "'..args[1]..'". Use apollyon or temenos.', 8)
        else
            zone_id = zone_id or active_zone
            if zone_id then
                reset_zone(zone_id, true)
                msg('Chest tracking reset for '..zone_name[zone_id]..'.')
            else
                msg('Not in Apollyon or Temenos. Use //lim reset apollyon|temenos.')
            end
        end

    elseif cmd == 'debug' then
        debug_mode = not debug_mode
        if debug_mode then
            local path = debug_open()
            if debug_file then
                msg('Debug ON: logging all incoming text to '..path)
            else
                debug_mode = false
                msg('Could not open '..path..' for writing.', 167)
            end
        else
            debug_close()
            msg('Debug OFF.')
        end

    elseif cmd == 'pos' then
        local x, y = tonumber(args[1]), tonumber(args[2])
        if x and y then
            if nui_state == 'live' then
                win.x, win.y = x, y
                nui_place()
                settings.win_x, settings.win_y = math.floor(win.x + 0.5), math.floor(win.y + 0.5)
                msg(('Window moved to %d, %d.'):format(settings.win_x, settings.win_y))
            else
                disp:pos(x, y)
                settings.pos_x, settings.pos_y = x, y
                msg(('Overlay moved to %d, %d.'):format(x, y))
            end
            save_settings()
        else
            local me = windower.ffxi.get_mob_by_target('me')
            if not me then
                msg('Cannot read your position.')
            else
                msg(('Position  x=%.2f  y=%.2f  z=%.2f'):format(me.x, me.y, me.z))
                if active_zone then
                    local s, d2 = nearest_chest(active_zone, me)
                    msg(('Nearest chest: %s (%.1f yalms)'):format(s, math.sqrt(d2)))
                end
            end
        end

    elseif cmd == 'font' then
        local name = table.concat(args, ' ')
        if name ~= '' then
            disp:font(name)
            settings.font = name
            save_settings()
            msg('Font set to '..name..' for the plain text overlay. Use a fixed-width font (Consolas, Courier New, Lucida Console) so the columns line up.')
        else
            msg('Usage: //lim font <name>  (now '..settings.font..')')
        end

    elseif cmd == 'size' then
        local n = tonumber(args[1])
        if n and n >= 6 and n <= 40 then
            disp:size(n)
            settings.font_size = n
            save_settings()
            msg('Font size set to '..n..' for the plain text overlay'..(nui_state == 'live' and ' (the game window uses //lim scale).' or '.'))
        else
            msg('Usage: //lim size <6-40>  (now '..settings.font_size..')')
        end

    elseif cmd == 'sector' then
        local s      = (args[1] or ''):upper()
        local amount = args[2] and tonumber(args[2]) or nil
        local zone_id = active_zone or zone_for_sector(s)

        if not zone_id then
            msg('Unknown sector "'..s..'". Apollyon: NW NE SW SE  |  Temenos: N E W C')
        elseif not valid_sector(s, zone_id) then
            msg('Valid sectors for '..zone_name[zone_id]..': '..sector_list_str(zone_id))
        elseif args[2] and (not amount or amount < 1) then
            msg('Usage: //lim sector <sector> [3000|5000]')
        elseif amount then
            record_chest(zone_id, s, amount)
        elseif tracking[zone_id][s] then
            if tracking[zone_id][s] == 'bonus' then cancel_reset(zone_id) end
            tracking[zone_id][s] = nil
            remove_from_order(zone_id, s)
            save_state()
            msg(zone_name[zone_id]..' '..s..' marked Unopened.')
            refresh_display()
        else
            record_chest(zone_id, s, STANDARD_AMT)
        end

    elseif cmd == 'stats' then
        show_stats(args)

    elseif cmd == 'history' then
        show_history(args)

    elseif cmd == 'undo' then
        undo_last_run(args[1] and args[1]:lower() == 'force')

    elseif cmd == 'ui' then
        local a = args[1] and args[1]:lower()
        if a == 'text' or a == 'nui' then
            settings.ui = a
            save_settings()
            msg('Switching to '..(a == 'nui' and 'the game window' or 'the plain text overlay')..'; reloading.')
            windower.send_command('lua r limbusledger')
        else
            local mode = (nui_state == 'live') and 'the game window (nui)' or 'the plain text overlay'
            msg('Drawing with '..mode..'.')
            if nui_note then msg('  '..nui_note) end
            if nui then
                local ok, st = pcall(nui.status)
                if ok and type(st) == 'table' then
                    msg('  nui: '..tostring(st.describe or st.message or st.hook_state))
                end
            end
            msg('  //lim ui text  or  //lim ui nui  to switch (reloads).')
        end

    elseif cmd == 'scale' then
        local a = args[1] and args[1]:lower()
        local n = tonumber(a)
        if a == 'ui' or a == 'one' or (n and n >= 0.5 and n <= 4) then
            settings.scale = a
            save_settings()
            if nui_state == 'live' then
                nui_screen()
                win.sent = nil
                refresh_display()
            end
            msg('Window scale: '..a..(a == 'ui' and ' (the same size as the game\'s own windows)' or a == 'one' and ' (1:1 screen pixels)' or '')..'.')
        else
            msg('Usage: //lim scale ui|one|<0.5-4>  (now '..tostring(settings.scale)..')')
        end

    elseif cmd == 'show' then
        manual_show, user_hidden = true, false
        refresh_display()

    elseif cmd == 'hide' then
        manual_show, user_hidden = false, true
        refresh_display()
        msg('Hidden until //lim show.')

    elseif cmd == 'cards' and args[1] and args[1]:lower() == 'list' then
        -- (3.5) what the Temporary bag holds now, by zone and sector
        local held = temp_items()
        for _, zone_id in ipairs(ZONES) do
            local parts = {}
            for _, sec in ipairs(zone_sectors[zone_id]) do
                local got = {}
                for k, have in ipairs(sector_cards(zone_id, sec, held)) do
                    got[#got+1] = have and ('F'..k) or '-'
                end
                parts[#parts+1] = sec..' '..table.concat(got, ' ')
            end
            msg(zone_name[zone_id]..': '..table.concat(parts, '  |  ')
                ..'  |  Code '..(held[CODE_ITEM[zone_id]] and 'yes' or 'no'))
        end
        msg('Temporary bag: '..temp_items_text(held))

    elseif cmd == 'cards' or cmd == 'code' then
        local key = (cmd == 'cards') and 'show_cards' or 'show_code'
        local what = (cmd == 'cards') and 'Floor card squares' or 'The Code marker'
        local a = args[1] and args[1]:lower()
        local on
        if a == 'on' or a == 'show' then on = true
        elseif a == 'off' or a == 'hide' then on = false
        else on = not setting_on(settings[key]) end
        settings[key] = on
        save_settings()
        win.sent = nil
        refresh_display()
        msg(what..(on and ' shown.' or ' hidden.')..' (//lim '..cmd..' '..(on and 'off' or 'on')..' to '..(on and 'hide' or 'show')..')')

    elseif cmd == 'lock' or cmd == 'unlock' then
        settings.locked = (cmd == 'lock')
        save_settings()
        msg(settings.locked and 'Window locked: it can\'t be dragged (//lim unlock).' or 'Window unlocked: drag it anywhere.')

    elseif cmd == 'help' or cmd == '' then
        local c = 167
        windower.add_to_chat(c, 'LimbusLedger v'.._addon.version..'  (//lim or //limbusledger)')
        windower.add_to_chat(c, '  //lim reset [zone]          - Reset tracking (auto-resets '..RESET_DELAY..'s after a bonus)')
        windower.add_to_chat(c, '  //lim sector <sector>       - Toggle a sector Opened/Unopened')
        windower.add_to_chat(c, '  //lim sector <sector> <amt>  - Log a chest by hand (5000 = bonus)')
        windower.add_to_chat(c, '    Apollyon: NW NE SW SE   Temenos: N W E C')
        windower.add_to_chat(c, '  //lim stats [name|all] [zone] - Stats for this character, another, or all')
        windower.add_to_chat(c, '  //lim history [name|all] [zone] [n] - Last n runs (default 5, max 20)')
        windower.add_to_chat(c, '  //lim undo                  - Take the last run out of history to fix it')
        windower.add_to_chat(c, '  //lim pos                   - Your position and nearest chest')
        windower.add_to_chat(c, '  //lim pos <x> <y>           - Move the window (or just drag it)')
        windower.add_to_chat(c, '  //lim scale ui|one|<n>      - Size of the game window (ui = like the game\'s)')
        windower.add_to_chat(c, '  //lim ui [text|nui]         - How it\'s drawn, or switch')
        windower.add_to_chat(c, '  //lim size <n> / font <name> - Text overlay font size / font')
        windower.add_to_chat(c, '  //lim debug                 - Toggle logging all chat to data/debug_<date>.log')
        windower.add_to_chat(c, '  //lim show / hide           - Show (both zones outside Limbus) / hide')
        windower.add_to_chat(c, '  //lim lock / unlock         - Stop the window being dragged / allow it')
        windower.add_to_chat(c, '  //lim cards [on|off]        - Floor card squares (shown by default)')
        windower.add_to_chat(c, '  //lim cards list            - What your Temporary bag holds, by sector')
        windower.add_to_chat(c, '  //lim code [on|off]         - The Code marker (shown by default)')

    else
        msg('Unknown command "'..cmd..'". Type //lim help for usage.', 8)
    end
end)

-- ---------------------------------------------------------------------------
-- Initialise if loaded while already logged in
-- ---------------------------------------------------------------------------
windower.add_to_chat(207, '[LimbusLedger] Author: Valdimar @ Phoenix v'.._addon.version..'  -  //lim help for commands')
if imported and imported > 0 then
    msg('Brought over '..imported..' files from LimbusHelper (settings, saved chests, run history). '
        ..'You can delete the old addons/LimbusHelper folder.')
end
nui_load()
start_up()
