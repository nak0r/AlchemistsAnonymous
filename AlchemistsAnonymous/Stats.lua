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
-- ---------------------------------------------------------------------------

local CREATE_WINDOW = 2.0   -- seconds after a cast to collect "You create" lines
local EARLY_WINDOW = 1.0    -- a create line seen just before the cast event

local recipeBySpell = {}    -- [spellName] = recipe (English and localized)
local recipeByItem = {}     -- [itemID] = recipe, for items only one transmute makes (gems)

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
    return { since = since or time(), counts = {}, crafts = {} }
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

-- ---- totals ----------------------------------------------------------------
-- Returns { since = ts, total = n, counts = { [key] = n }, crafts = { [key] = n } } over this account's
-- characters plus synced characters from your other accounts.
function NS.GetTransmuteTotals()
    local node = NS.GetRealmData()
    local out = { counts = {}, crafts = {}, total = 0 }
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
-- Wire form: "since:i1-...-i9:c1-...-c9" (items made, then crafts), in
-- NS.TRANSMUTES order.
local function EncodeList(t)
    local parts = {}
    for i = 1, #NS.TRANSMUTES do
        parts[i] = tostring(math.floor(tonumber(t and t[NS.TRANSMUTES[i].key]) or 0))
    end
    return table.concat(parts, "-")
end

function NS.EncodeTxStats(st)
    if type(st) ~= "table" then return "" end
    return string.format("%d:%s:%s", math.floor(tonumber(st.since) or time()),
        EncodeList(st.counts), EncodeList(type(st.crafts) == "table" and st.crafts or st.counts))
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
    if craftList ~= "" then fill(craftList, st.crafts) else st.crafts = nil; EnsureCrafts(st) end
    return st
end

-- ---- detection -------------------------------------------------------------
local pending          -- { recipe, at, got }
local recentCreates = {} -- { itemID, amount, at } seen with no open cast

local function FinishPending()
    if not pending then return end
    if pending.got == 0 then AddCount(pending.recipe, 1, 1) end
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

local function ParseCreate(msg)
    for i = 1, #createPatterns do
        local link, amount = msg:match(createPatterns[i])
        if link then
            local id = tonumber(link:match("item:(%d+)"))
            if id then return id, tonumber(amount) or 1 end
        end
    end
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

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:RegisterEvent("PLAYER_LOGOUT")
watcher:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
watcher:RegisterEvent("CHAT_MSG_LOOT")
watcher:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event == "PLAYER_LOGIN" then
        BuildSpellLookup()
        MyStats() -- starts the count for this character
    elseif event == "PLAYER_LOGOUT" then
        FinishPending() -- don't lose a craft still waiting for its loot line
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if arg1 == "player" then OnCastSucceeded(arg2) end
    elseif event == "CHAT_MSG_LOOT" then
        local id, amount = ParseCreate(arg1 or "")
        if id then OnCreate(id, amount) end
    end
end)
watcher:SetScript("OnUpdate", function()
    if pending and GetTime() - pending.at > CREATE_WINDOW then FinishPending() end
end)
