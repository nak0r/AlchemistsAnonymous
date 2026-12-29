local addonName, NS = ...

-- ---------------------------------------------------------------------------
-- Transmute history: counts what each of this account's characters made, per
-- recipe in NS.TRANSMUTES. Gem and Eternal transmutes count items made (extra
-- items from a transmute proc included); Icy Prism counts crafts.
--
-- Saved per character as knownChars[name].txStats = { since = ts, counts =
-- { [recipeKey] = items made }, crafts = { [recipeKey] = casts } }. Crafts
-- drive the materials-used view (a proc's extra items cost nothing extra). Synced characters from your other accounts carry the
-- same table (Sync.lua), and the totals add both together.
--
-- Reset: node.txStatsResetAt. A reset clears every count and is passed on by
-- sync, so whichever account reset last wins on both.
--
-- Detection: a successful cast of a recipe opens a short window; "You create:"
-- loot lines for that recipe's item during it are added up. Each gem is made
-- by one recipe only, so the created gem decides which recipe gets the count.
-- Both Eternal transmutes make Eternal Fire, so for those the cast decides.
-- If no loot line shows up in time, the craft counts as 1 item.
-- Procs (extra items) = items made - crafts.
--
-- Icy Prism contents: opening a prism is tracked separately in
-- txStats.prism = { opened = n, items = { [itemID] = n } } for the items in
-- NS.ICY_PRISM_LOOT. Detection is anchored on the prism's own loot window
-- (see the prism section below), not on the craft or on timing, so prisms
-- crafted at any time, traded in, or opened after a relog all count, however
-- slowly they are looted. The opener is credited. Prism stats share the
-- transmute since/reset lifecycle.
-- ---------------------------------------------------------------------------

local CREATE_WINDOW = 2.0   -- seconds after a cast to collect "You create" lines
local EARLY_WINDOW = 1.0    -- a create line seen just before the cast event
local PRISM_ITEM_ID = 44943
local PRISM_CLICK_WINDOW = 3.0 -- seconds between using a prism and its loot window appearing
local PRISM_TAIL = 5.0         -- seconds after the loot window closes that late loot lines / the bag update still count

local recipeBySpell = {}    -- [spellName] = recipe (English and localized)
local recipeByItem = {}     -- [itemID] = recipe, for items only one transmute makes (gems)
local prismLootIds = {}     -- [itemID] = true, for items an Icy Prism can contain
if NS.ICY_PRISM_LOOT then
    for i = 1, #NS.ICY_PRISM_LOOT do prismLootIds[NS.ICY_PRISM_LOOT[i].id] = true end
end

local function BuildSpellLookup()
    for i = 1, #NS.TRANSMUTES do
        local r = NS.TRANSMUTES[i]
        if r.spellName then recipeBySpell[r.spellName] = r end
    end
    -- Localized names never replace an English name already mapped
    for i = 1, #NS.TRANSMUTES do
        local r = NS.TRANSMUTES[i]
        local localName = r.spellID and GetSpellInfo and GetSpellInfo(r.spellID)
        if localName and not recipeBySpell[localName] then recipeBySpell[localName] = r end
    end
    local makers = {}
    for i = 1, #NS.TRANSMUTES do
        local r = NS.TRANSMUTES[i]
        if r.resultItemID and r.key ~= "icyprism" then
            makers[r.resultItemID] = (makers[r.resultItemID] or 0) + 1
        end
    end
    for i = 1, #NS.TRANSMUTES do
        local r = NS.TRANSMUTES[i]
        if r.resultItemID and makers[r.resultItemID] == 1 then recipeByItem[r.resultItemID] = r end
    end
end

local function MyName()
    local n = UnitName("player")
    if not n then return nil end
    local lower = n:lower()
    return lower:sub(1, 1):upper() .. lower:sub(2)
end

local function NewStats(since)
    return { since = since or time(), counts = {}, crafts = {}, yields = {},
        prism = { opened = 0, items = {} } }
end

-- Prism-opening stats, created on old saves that predate prism tracking.
local function EnsurePrism(st)
    if type(st.prism) ~= "table" then st.prism = { opened = 0, items = {} } end
    st.prism.opened = tonumber(st.prism.opened) or 0
    if type(st.prism.items) ~= "table" then st.prism.items = {} end
    return st.prism
end

-- Stats saved before crafts were tracked: assume one item per craft.
local function EnsureCrafts(st)
    if type(st.crafts) ~= "table" then
        st.crafts = {}
        for k, n in pairs(st.counts or {}) do st.crafts[k] = n end
    end
end

-- This character's stats table, created on first use.
local function MyStats()
    local name = MyName()
    if not name then return nil end
    local node = NS.GetRealmData()
    local info = node.knownChars[name]
    if not info then
        info = {}
        node.knownChars[name] = info
    end
    if type(info.txStats) ~= "table" then
        info.txStats = NewStats(node.txStatsResetAt)
    end
    info.txStats.counts = info.txStats.counts or {}
    EnsureCrafts(info.txStats)
    EnsurePrism(info.txStats)
    return info.txStats
end

local function AddCount(recipe, amount, crafts)
    local st = MyStats()
    if not st or not recipe then return end
    st.counts[recipe.key] = (st.counts[recipe.key] or 0) + amount
    if crafts and crafts > 0 then
        st.crafts[recipe.key] = (st.crafts[recipe.key] or 0) + crafts
    end
    NS.FireCallback("TX_STATS_CHANGED")
    NS.FireCallback("OWN_COOLDOWNS_CHANGED") -- pushes the new count to online alts
end

local function FireStatsChanged()
    NS.FireCallback("TX_STATS_CHANGED")
    NS.FireCallback("OWN_COOLDOWNS_CHANGED") -- pushes the new count to online alts
end

-- One confirmed prism opening by this character.
local function AddPrismOpened()
    local st = MyStats()
    if not st then return end
    local p = EnsurePrism(st)
    p.opened = p.opened + 1
    FireStatsChanged()
end

-- Contents items looted from a prism: list of { id = itemID, amount = n }.
local function CreditPrismItems(list)
    if not list or #list == 0 then return end
    local st = MyStats()
    if not st then return end
    local items = EnsurePrism(st).items
    local credited = false
    for i = 1, #list do
        local e = list[i]
        if e and prismLootIds[e.id] and (tonumber(e.amount) or 0) > 0 then
            items[e.id] = (items[e.id] or 0) + math.floor(tonumber(e.amount))
            credited = true
        end
    end
    if credited then FireStatsChanged() end
end

-- ---- yields ----------------------------------------------------------------
-- txStats.yields[recipeKey] = { [1..MAX_YIELD] = crafts that made that many }.
-- Only crafts since 0.4.55 are in here; older totals can't be split up.
local MAX_YIELD = 5
NS.MAX_YIELD = MAX_YIELD

local function AddYield(recipe, made)
    local st = MyStats()
    if not st or not recipe then return end
    if type(st.yields) ~= "table" then st.yields = {} end
    local y = st.yields[recipe.key]
    if not y then
        y = {}
        for n = 1, MAX_YIELD do y[n] = 0 end
        st.yields[recipe.key] = y
    end
    local n = math.max(1, math.min(MAX_YIELD, made))
    y[n] = (y[n] or 0) + 1
    FireStatsChanged()
end

-- ---- totals ----------------------------------------------------------------
-- Returns { since = ts, total = n, counts = { [key] = n }, crafts = { [key] = n },
-- yields = { [key] = { n1..n5 } } } over this account's
-- characters plus synced characters from your other accounts.
function NS.GetTransmuteTotals()
    local node = NS.GetRealmData()
    local out = { counts = {}, crafts = {}, yields = {}, total = 0,
        prismOpened = 0, prismItems = {}, prismTotal = 0 }
    local since
    local function add(st)
        if type(st) ~= "table" or type(st.counts) ~= "table" then return end
        if st.since and (not since or st.since < since) then since = st.since end
        for key, n in pairs(st.counts) do
            n = tonumber(n) or 0
            out.counts[key] = (out.counts[key] or 0) + n
            out.total = out.total + n
        end
        for key, n in pairs(type(st.crafts) == "table" and st.crafts or st.counts) do
            out.crafts[key] = (out.crafts[key] or 0) + (tonumber(n) or 0)
        end
        for key, y in pairs(type(st.yields) == "table" and st.yields or {}) do
            local sum = out.yields[key] or {}
            out.yields[key] = sum
            for n = 1, MAX_YIELD do sum[n] = (sum[n] or 0) + (tonumber(y[n]) or 0) end
        end
        if type(st.prism) == "table" then
            out.prismOpened = out.prismOpened + math.max(0, tonumber(st.prism.opened) or 0)
            for rawId, rawN in pairs(type(st.prism.items) == "table" and st.prism.items or {}) do
                local id = tonumber(rawId)
                local n = tonumber(rawN) or 0
                if id and n > 0 then
                    out.prismItems[id] = (out.prismItems[id] or 0) + n
                    out.prismTotal = out.prismTotal + n
                end
            end
        end
    end
    for _, info in pairs(node.knownChars or {}) do
        if type(info) == "table" then add(info.txStats) end
    end
    for name, info in pairs(node.syncedChars or {}) do
        if type(info) == "table" and not node.knownChars[name] then add(info.txStats) end
    end
    out.since = since or node.txStatsResetAt
    return out
end

function NS.ResetTransmuteStats(at)
    local node = NS.GetRealmData()
    at = at or time()
    node.txStatsResetAt = at
    for _, info in pairs(node.knownChars or {}) do
        if type(info) == "table" and info.txStats then info.txStats = NewStats(at) end
    end
    for _, info in pairs(node.syncedChars or {}) do
        if type(info) == "table" and info.txStats then info.txStats = NewStats(at) end
    end
    NS.FireCallback("TX_STATS_CHANGED")
end

-- ---- sync helpers (Sync.lua) -----------------------------------------------
-- Wire form: "since:i1-...-i9:c1-...-c9-p1-...-p14" (items made, then crafts),
-- in NS.TRANSMUTES order. The prism numbers ride at the end of the crafts
-- list: prisms opened, then one count per item in NS.ICY_PRISM_LOOT order.
-- Older decoders stop after the 9 recipe crafts and ignore the rest, so the
-- transmute stats still decode cleanly on un-updated accounts.
local function EncodeList(t)
    local parts = {}
    for i = 1, #NS.TRANSMUTES do
        parts[i] = tostring(math.floor(tonumber(t and t[NS.TRANSMUTES[i].key]) or 0))
    end
    return table.concat(parts, "-")
end

local function EncodePrismNumbers(st)
    local p = type(st.prism) == "table" and st.prism or {}
    local parts = { tostring(math.max(0, math.floor(tonumber(p.opened) or 0))) }
    if NS.ICY_PRISM_LOOT then
        for i = 1, #NS.ICY_PRISM_LOOT do
            local id = NS.ICY_PRISM_LOOT[i].id
            local n = type(p.items) == "table" and (tonumber(p.items[id]) or tonumber(p.items[tostring(id)])) or 0
            parts[#parts + 1] = tostring(math.max(0, math.floor(n or 0)))
        end
    end
    return parts
end

function NS.EncodeTxStats(st)
    if type(st) ~= "table" then return "" end
    local crafts = EncodeList(type(st.crafts) == "table" and st.crafts or st.counts)
    return string.format("%d:%s:%s-%s", math.floor(tonumber(st.since) or time()),
        EncodeList(st.counts), crafts, table.concat(EncodePrismNumbers(st), "-"))
end

local MAX_COUNT = 100000
function NS.DecodeTxStats(s)
    if type(s) ~= "string" then return nil end
    local since, list, craftList = s:match("^(%d+):([%d%-]+):?([%d%-]*)$")
    since = tonumber(since)
    if not since then return nil end
    local st = NewStats(since)
    local function fill(str, into)
        local i = 0
        for n in str:gmatch("%d+") do
            i = i + 1
            local r = NS.TRANSMUTES[i]
            if not r then break end
            n = math.min(MAX_COUNT, tonumber(n) or 0)
            if n > 0 then into[r.key] = n end
        end
    end
    fill(list, st.counts)
    if craftList ~= "" then
        -- Numbers 1..#TRANSMUTES are crafts; the trailing prism numbers
        -- (opened, then items in NS.ICY_PRISM_LOOT order) follow them.
        local idx = 0
        local nPrismItems = NS.ICY_PRISM_LOOT and #NS.ICY_PRISM_LOOT or 0
        for numStr in craftList:gmatch("%d+") do
            idx = idx + 1
            local n = math.min(MAX_COUNT, tonumber(numStr) or 0)
            if idx <= #NS.TRANSMUTES then
                if n > 0 then st.crafts[NS.TRANSMUTES[idx].key] = n end
            elseif idx == #NS.TRANSMUTES + 1 then
                st.prism.opened = n
            elseif idx - #NS.TRANSMUTES - 1 <= nPrismItems then
                local entry = NS.ICY_PRISM_LOOT[idx - #NS.TRANSMUTES - 1]
                if entry and n > 0 then st.prism.items[entry.id] = n end
            end
        end
    else
        st.crafts = nil; EnsureCrafts(st)
    end
    return st
end

-- Yields travel in their own messages (Sync.lua "Y"): adding them to the stats
-- string would overflow the addon message limit. One record per character and
-- recipe: "Name,since,recipeIndex,n1,n2,n3,n4,n5".
function NS.EncodeYieldRecords(into, name, st)
    if type(st) ~= "table" or type(st.yields) ~= "table" then return end
    for i = 1, #NS.TRANSMUTES do
        local y = st.yields[NS.TRANSMUTES[i].key]
        if y then
            local parts = { name, tostring(math.floor(tonumber(st.since) or 0)), tostring(i) }
            for n = 1, MAX_YIELD do
                parts[#parts + 1] = tostring(math.floor(tonumber(y[n]) or 0))
            end
            into[#into + 1] = table.concat(parts, ",")
        end
    end
end

-- Max-merge, like the other counts: they only grow between resets. A record
-- from a different reset period than ours is ignored.
function NS.ApplyYieldRecords(recs)
    local node = NS.GetRealmData()
    for i = 1, #recs do
        local f = { strsplit(",", recs[i]) }
        local name = f[1]
        if NS.ValidateCharacterName then name = NS.ValidateCharacterName(name) end
        local recipe = NS.TRANSMUTES[tonumber(f[3]) or 0]
        local info = name and ((node.knownChars or {})[name] or (node.syncedChars or {})[name])
        local st = info and info.txStats
        if recipe and type(st) == "table" and st.since == tonumber(f[2]) then
            if type(st.yields) ~= "table" then st.yields = {} end
            local y = st.yields[recipe.key] or {}
            st.yields[recipe.key] = y
            for n = 1, MAX_YIELD do
                y[n] = math.max(tonumber(y[n]) or 0, math.min(MAX_COUNT, tonumber(f[3 + n]) or 0))
            end
        end
    end
end

-- ---- detection -------------------------------------------------------------
local pending          -- { recipe, at, got }
local recentCreates = {} -- { itemID, amount, at } seen with no open cast

local function FinishPending()
    if not pending then return end
    if pending.got == 0 then AddCount(pending.recipe, 1, 1) end
    -- The whole cast is in now; no loot line counts as x1, matching "made"
    AddYield(pending.credited or pending.recipe, math.max(1, pending.got))
    pending = nil
end

-- Does a created item belong to the open cast? Gem casts accept any gem a
-- transmute makes (the gem then decides the recipe).
local function MatchesPending(p, itemID)
    if itemID == p.recipe.resultItemID then return true end
    return p.recipe.category == "Gem" and recipeByItem[itemID] ~= nil
end

-- Adds created items to the open cast; the first line also adds the craft.
local function Credit(p, itemID, amount)
    local r = recipeByItem[itemID] or p.recipe
    AddCount(r, amount, p.got == 0 and 1 or 0)
    p.got = p.got + amount
    p.credited = r
end

local function EscapePattern(fmt)
    -- "You create: %sx%d." -> "^You create: (.+)x(%d+)%.$"
    local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%s", "(.+)")
    p = p:gsub("%%d", "(%%d+)")
    return "^" .. p .. "$"
end

local createPatterns = {}
if LOOT_ITEM_CREATED_SELF_MULTIPLE then
    table.insert(createPatterns, EscapePattern(LOOT_ITEM_CREATED_SELF_MULTIPLE))
end
if LOOT_ITEM_CREATED_SELF then
    table.insert(createPatterns, EscapePattern(LOOT_ITEM_CREATED_SELF))
end

local function ParseWithPatterns(patterns, msg)
    for i = 1, #patterns do
        local link, amount = msg:match(patterns[i])
        if link then
            local id = tonumber(link:match("item:(%d+)"))
            if id then return id, tonumber(amount) or 1 end
        end
    end
end

local function ParseCreate(msg)
    return ParseWithPatterns(createPatterns, msg)
end

local function OnCastSucceeded(spellName)
    local recipe = recipeBySpell[spellName]
    if not recipe then return end
    FinishPending()
    if recipe.key == "icyprism" then
        AddCount(recipe, 1, 1) -- crafts, not items
        return
    end
    pending = { recipe = recipe, at = GetTime(), got = 0 }
    -- A create line that arrived just before the cast event
    local now = GetTime()
    for i = #recentCreates, 1, -1 do
        local c = recentCreates[i]
        if now - c.at <= EARLY_WINDOW and MatchesPending(pending, c.itemID) then
            Credit(pending, c.itemID, c.amount)
            table.remove(recentCreates, i)
        end
    end
end

local function OnCreate(itemID, amount)
    if pending and MatchesPending(pending, itemID) then
        Credit(pending, itemID, amount)
        return
    end
    local now = GetTime()
    for i = #recentCreates, 1, -1 do
        if now - recentCreates[i].at > EARLY_WINDOW then table.remove(recentCreates, i) end
    end
    table.insert(recentCreates, { itemID = itemID, amount = amount, at = now })
end

-- ---- Icy Prism opening detection -------------------------------------------
-- A loot window is a prism opening when it follows a use of the prism item
-- (UseContainerItem hook, up to PRISM_CLICK_WINDOW seconds earlier) or when
-- every slot in it is a prism contents item while a prism is in the bags
-- (macro / other addon). While that window is open, each contents item looted
-- is credited, however long that takes. Chat loot lines may trail the window
-- closing, so PRISM_TAIL keeps crediting briefly. "Opened" is counted once per
-- window when the prism leaves the bags, so closing a window without taking
-- everything and reopening it later never counts the prism twice.
local receivePatterns = {}
if LOOT_ITEM_SELF_MULTIPLE then
    table.insert(receivePatterns, EscapePattern(LOOT_ITEM_SELF_MULTIPLE))
end
if LOOT_ITEM_SELF then
    table.insert(receivePatterns, EscapePattern(LOOT_ITEM_SELF))
end

local function ParseReceive(msg)
    return ParseWithPatterns(receivePatterns, msg)
end

local prismBagCount            -- last seen count of PRISM_ITEM_ID in bags (nil = no baseline yet)
local prismClickAt = -1000     -- GetTime() the prism item was last used
local prismWin                 -- { open = bool, closedAt = t, counted = bool } for the current prism loot window

local function PrismWinActive(now)
    if not prismWin then return false end
    if prismWin.open then return true end
    return prismWin.closedAt ~= nil and now - prismWin.closedAt <= PRISM_TAIL
end

-- True when the open loot window holds only prism contents items.
local function LootIsPrismContents()
    local n = GetNumLootItems and GetNumLootItems() or 0
    if n == 0 then return false end
    for i = 1, n do
        if not (LootSlotIsItem and LootSlotIsItem(i)) then return false end
        local link = GetLootSlotLink and GetLootSlotLink(i)
        local id = link and tonumber(link:match("item:(%d+)"))
        if not (id and prismLootIds[id]) then return false end
    end
    return true
end

local function ResetPrismState()
    prismBagCount = nil
    prismClickAt = -1000
    prismWin = nil
end

if hooksecurefunc and UseContainerItem then
    hooksecurefunc("UseContainerItem", function(bag, slot)
        local id = GetContainerItemID and GetContainerItemID(bag, slot)
        if id == PRISM_ITEM_ID then prismClickAt = GetTime() end
    end)
end

local function OnPrismLootOpened()
    local now = GetTime()
    if prismWin and prismWin.open then return end
    local n = GetItemCount(PRISM_ITEM_ID, false) or 0
    if now - prismClickAt <= PRISM_CLICK_WINDOW or (n > 0 and LootIsPrismContents()) then
        prismWin = { open = true, counted = false }
        prismClickAt = -1000
        prismBagCount = n
    end
end

local function OnPrismLootClosed()
    if prismWin and prismWin.open then
        prismWin.open = false
        prismWin.closedAt = GetTime()
    end
end

local function OnPrismBagUpdate()
    local now = GetTime()
    local n = GetItemCount(PRISM_ITEM_ID, false) or 0
    if prismBagCount == nil then prismBagCount = n; return end
    if n >= prismBagCount then prismBagCount = n; return end
    prismBagCount = n
    if PrismWinActive(now) and not prismWin.counted then
        prismWin.counted = true
        AddPrismOpened()
    end
end

local function OnPrismLootLine(itemID, amount)
    if not prismLootIds[itemID] then return end
    local now = GetTime()
    -- The click case covers a loot line that beats the loot window event.
    if PrismWinActive(now) or now - prismClickAt <= PRISM_CLICK_WINDOW then
        CreditPrismItems({ { id = itemID, amount = amount } })
    end
end

local function PrunePrismState()
    if prismWin and not prismWin.open and prismWin.closedAt
        and GetTime() - prismWin.closedAt > PRISM_TAIL then
        prismWin = nil
    end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:RegisterEvent("PLAYER_LOGOUT")
watcher:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
watcher:RegisterEvent("CHAT_MSG_LOOT")
watcher:RegisterEvent("BAG_UPDATE")
watcher:RegisterEvent("LOOT_OPENED")
watcher:RegisterEvent("LOOT_CLOSED")
watcher:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event == "PLAYER_LOGIN" then
        BuildSpellLookup()
        ResetPrismState() -- re-baseline the prism bag count on this character
        MyStats() -- starts the count for this character
    elseif event == "PLAYER_LOGOUT" then
        FinishPending() -- don't lose a craft still waiting for its loot line
        ResetPrismState()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if arg1 == "player" then OnCastSucceeded(arg2) end
    elseif event == "CHAT_MSG_LOOT" then
        local id, amount = ParseCreate(arg1 or "")
        if id then
            OnCreate(id, amount)
        else
            local rid, ramount = ParseReceive(arg1 or "")
            if rid then OnPrismLootLine(rid, ramount) end
        end
    elseif event == "BAG_UPDATE" then
        OnPrismBagUpdate()
    elseif event == "LOOT_OPENED" then
        OnPrismLootOpened()
    elseif event == "LOOT_CLOSED" then
        OnPrismLootClosed()
    end
end)
watcher:SetScript("OnUpdate", function()
    if pending and GetTime() - pending.at > CREATE_WINDOW then FinishPending() end
    PrunePrismState()
end)
