local addonName, NS = ...

-- ---------------------------------------------------------------------------
-- Account Sync
-- Shares class and cooldown info for each account's own characters with
-- another of your accounts that's online at the same time. Manual: click Sync
-- beside an alt in Settings (or /aa sync Name). Auto (Settings, on by default):
-- on login, a tiny ping goes to each roster alt that isn't on this account;
-- any that are online answer with a normal two-way sync. After that, a new
-- cooldown on this character is pushed to those online alts automatically.
--
-- Trust: a sync from another character is accepted only if that character is
-- in your roster (Settings lists it with a Sync button per alt). The server
-- stamps each whisper with the real sender, so names can't be faked. A reply
-- to a sync you started is accepted from the character you synced with.
--
-- Data only: a sync never queues or sends mail or triggers any other action.
-- Wire format (addon whispers, prefix "AASync"):
--   D <sess> <rec;rec;...>   data chunk, rec = Name,CLASS,alch,jc,txRem,ipRem,stats
--                            (stats = transmute history, Stats.lua; older
--                            versions send 6 fields and ignore the 7th)
--   K <sess> <rec;rec;...>   kept copy of YOUR characters, rec = Name,txRem,ipRem,stats
--                            (only active cooldowns). Lets a client that crashed
--                            before saving recover them; older versions ignore K
--   F <sess> <rec;rec;...>   copies we hold of OTHER accounts' characters, rec =
--                            Name,stats (transmute history only). Lets every
--                            synced account end up with the same counts. Receiver
--                            max-merges them (counts only grow between resets)
--                            and skips names it owns. Older versions ignore F
--   Y <sess> <rec;rec;...>   proc yields, rec = Name,since,recipe,n1..n5 (own and
--                            synced characters). Max-merged; older versions ignore Y
--   R <sess> <ts>            transmute history reset time; the newer reset wins
--   E <sess> <count> <reply> end of data; reply=1 asks for their data back
--   N <sess>                 "I don't trust you" (so the sender gets a reason)
--   P <sess>                 auto-sync ping: "if you're online, sync with me"
--   E may carry a 5th field: 1 = automatic (chat line says "(auto)", no error messages)
-- ---------------------------------------------------------------------------

local PREFIX = "AASync"
local SEP = "\t"
local MAX_PAYLOAD = 200        -- keep prefix + message under the 255-byte cap
local SEND_INTERVAL = 0.15     -- pace messages so the server doesn't throttle us
local REPLY_TIMEOUT = 12
local MAX_CD = 8 * 24 * 3600   -- sanity cap on incoming cooldowns

local outbox = {}
local pendingOut = {}   -- [lowerName] = { sess, at } syncs we started
local inbound = {}      -- [lowerName .. sess] = { recs = {} }
local recentSend = {}   -- [lowerName] = GetTime() of our last whisper to them
local peers = {}        -- [lowerName] = Name: alts seen online this session (push targets)
local PING_DELAY = 10   -- seconds after login before pinging (chat must be ready)
local PUSH_DELAY = 3    -- debounce before pushing a changed cooldown

local function Norm(name)
    if type(name) ~= "string" then return nil end
    name = name:match("^%s*(.-)%s*$")
    name = name and name:match("^([^%-]+)")
    if not name or name == "" then return nil end
    local lower = name:lower()
    return lower:sub(1, 1):upper() .. lower:sub(2)
end

-- Last successful sync: { name = "Ransid", at = time(), auto = true|false }
function NS.GetLastSync()
    AlchemistsAnonymousDB = AlchemistsAnonymousDB or {}
    return AlchemistsAnonymousDB.syncLast
end

function NS.IsSyncEnabled()
    return NS.GetSettings().syncEnabled ~= false
end

function NS.IsAutoSyncEnabled()
    return NS.IsSyncEnabled() and NS.GetSettings().autoSync ~= false
end

function NS.IsSyncTrusted(name)
    local lname = (Norm(name) or ""):lower()
    if lname == "" then return false end
    local roster = NS.GetRealmData().roster or {}
    for i = 1, #roster do
        if (Norm(roster[i].name) or ""):lower() == lname then return true end
    end
    return false
end

-- ---- sending ---------------------------------------------------------------
local sender = CreateFrame("Frame")
sender:Hide()
local elapsedSinceSend = 0
sender:SetScript("OnUpdate", function(self, elapsed)
    elapsedSinceSend = elapsedSinceSend + elapsed
    if elapsedSinceSend < SEND_INTERVAL then return end
    elapsedSinceSend = 0
    local m = table.remove(outbox, 1)
    if m then
        SendAddonMessage(PREFIX, m.text, "WHISPER", m.target)
        recentSend[m.target:lower()] = GetTime()
    end
    if #outbox == 0 then self:Hide() end
end)

local function Queue(target, ...)
    table.insert(outbox, { target = target, text = table.concat({ ... }, SEP) })
    sender:Show()
end

local function BuildOwnRecords()
    if NS.SyncCurrentCharacterCooldowns then NS.SyncCurrentCharacterCooldowns() end
    local node = NS.GetRealmData()
    local now = time()
    local recs = {}
    for name, info in pairs(node.knownChars or {}) do
        if type(info) == "table" then
            local tx = math.max(0, (tonumber(info.transmuteCDUntil) or 0) - now)
            local ip = math.max(0, (tonumber(info.icyPrismCDUntil) or 0) - now)
            table.insert(recs, string.format("%s,%s,%d,%d,%d,%d,%s",
                name, info.classFile or "",
                info.hasAlchemy and 1 or 0, info.hasJewelcrafting and 1 or 0,
                math.floor(tx), math.floor(ip),
                NS.EncodeTxStats and NS.EncodeTxStats(info.txStats) or ""))
        end
    end
    return recs
end

-- Our copy of other accounts' characters that still have a cooldown running.
-- Sent back so an account whose client crashed before saving can recover them.
local function BuildKeptRecords()
    local node = NS.GetRealmData()
    local now = time()
    local recs = {}
    for name, info in pairs(node.syncedChars or {}) do
        if type(info) == "table" then
            local tx = math.max(0, (tonumber(info.transmuteCDUntil) or 0) - now)
            local ip = math.max(0, (tonumber(info.icyPrismCDUntil) or 0) - now)
            if tx > 0 or ip > 0 then
                table.insert(recs, string.format("%s,%d,%d,%s", name, math.floor(tx), math.floor(ip),
                    NS.EncodeTxStats and NS.EncodeTxStats(info.txStats) or ""))
            end
        end
    end
    return recs
end

-- Copies of other accounts' characters (transmute history only), passed on so
-- an account that never synced with that account still gets its counts.
local function BuildForwardRecords()
    local node = NS.GetRealmData()
    local recs = {}
    for name, info in pairs(node.syncedChars or {}) do
        if type(info) == "table" and not (node.knownChars or {})[name] and type(info.txStats) == "table" then
            local stats = NS.EncodeTxStats and NS.EncodeTxStats(info.txStats) or ""
            if stats ~= "" then
                table.insert(recs, name .. "," .. stats)
            end
        end
    end
    return recs
end

-- Proc yields for every character we know of, ours and synced
local function BuildYieldRecords()
    local node = NS.GetRealmData()
    local recs = {}
    for name, info in pairs(node.knownChars or {}) do
        if type(info) == "table" then NS.EncodeYieldRecords(recs, name, info.txStats) end
    end
    for name, info in pairs(node.syncedChars or {}) do
        if type(info) == "table" and not (node.knownChars or {})[name] then
            NS.EncodeYieldRecords(recs, name, info.txStats)
        end
    end
    return recs
end

local function SendChunks(target, kind, sess, recs)
    local chunk = {}
    local len = 0
    for i = 1, #recs do
        if len + #recs[i] + 1 > MAX_PAYLOAD and #chunk > 0 then
            Queue(target, kind, sess, table.concat(chunk, ";"))
            chunk, len = {}, 0
        end
        table.insert(chunk, recs[i])
        len = len + #recs[i] + 1
    end
    if #chunk > 0 then
        Queue(target, kind, sess, table.concat(chunk, ";"))
    end
end

local function SendOwnData(target, sess, wantReply, quiet)
    local recs = BuildOwnRecords()
    SendChunks(target, "D", sess, recs)
    SendChunks(target, "K", sess, BuildKeptRecords())
    SendChunks(target, "F", sess, BuildForwardRecords())
    SendChunks(target, "Y", sess, BuildYieldRecords())
    local resetAt = NS.GetRealmData().txStatsResetAt
    if resetAt then Queue(target, "R", sess, tostring(resetAt)) end
    Queue(target, "E", sess, tostring(#recs), wantReply and "1" or "0", quiet and "1" or "0")
end

local function NewSess()
    return tostring(math.random(100000, 999999))
end

-- Ping every roster alt that isn't on this account. Offline ones just fail
-- (the server's "No player named" reply is hidden below).
function NS.AutoSyncPing()
    if not NS.IsAutoSyncEnabled() then return 0 end
    local node = NS.GetRealmData()
    local me = (Norm(UnitName("player")) or ""):lower()
    local sess = NewSess()
    local count = 0
    for i = 1, #(node.roster or {}) do
        local name = Norm(node.roster[i].name)
        local lname = name and name:lower()
        if lname and lname ~= me and not node.knownChars[name] then
            Queue(name, "P", sess)
            count = count + 1
        end
    end
    return count
end

-- Push this character's changed cooldown to alts already seen online
local function PushToPeers()
    if not NS.IsAutoSyncEnabled() then return end
    local sess = NewSess()
    for _, name in pairs(peers) do
        SendOwnData(name, sess, false, true)
    end
end

local timer = CreateFrame("Frame")
timer:Hide()
local pingAt, pushAt
timer:SetScript("OnUpdate", function(self)
    local now = GetTime()
    if pingAt and now >= pingAt then pingAt = nil; NS.AutoSyncPing() end
    if pushAt and now >= pushAt then pushAt = nil; PushToPeers() end
    if not pingAt and not pushAt then self:Hide() end
end)
timer:RegisterEvent("PLAYER_LOGIN")
timer:SetScript("OnEvent", function(self)
    pingAt = GetTime() + PING_DELAY
    self:Show()
end)
NS.RegisterCallback("OWN_COOLDOWNS_CHANGED", function()
    if not next(peers) then return end
    pushAt = GetTime() + PUSH_DELAY
    timer:Show()
end)

function NS.StartSync(targetRaw)
    if not NS.IsSyncEnabled() then
        NS.Print("Account sync is turned off (Settings).")
        return false
    end
    local target = Norm(targetRaw)
    if not target then
        NS.Print("Enter the name of a character on your other account to sync with.")
        return false
    end
    if target:lower() == (Norm(UnitName("player")) or ""):lower() then
        NS.Print("That's this character. Enter a character on your other account.")
        return false
    end
    local sess = NewSess()
    pendingOut[target:lower()] = { sess = sess, at = GetTime(), name = target }
    NS.GetSettings().syncLastTarget = target
    SendOwnData(target, sess, true)
    NS.Print("Syncing with " .. target .. "...")
    return true
end

-- ---- receiving -------------------------------------------------------------
local function ApplyRecords(recs, fromName)
    local node = NS.GetRealmData()
    node.syncedChars = node.syncedChars or {}
    local now = time()
    local applied = 0
    for i = 1, #recs do
        local name, cls, a, j, tx, ip, stats = strsplit(",", recs[i])
        if NS.ValidateCharacterName then name = NS.ValidateCharacterName(name) else name = Norm(name) end
        -- Your own account's data always wins over synced data
        if name and not node.knownChars[name] then
            tx = math.min(MAX_CD, math.max(0, tonumber(tx) or 0))
            ip = math.min(MAX_CD, math.max(0, tonumber(ip) or 0))
            -- Counts from before our last reset don't count
            local st = NS.DecodeTxStats and NS.DecodeTxStats(stats)
            if st and node.txStatsResetAt and st.since < node.txStatsResetAt then
                st = { since = node.txStatsResetAt, counts = {}, crafts = {},
                    prism = { opened = 0, items = {} } }
            end
            -- Yields arrive separately; keep the ones we have for this period
            local old = node.syncedChars[name] and node.syncedChars[name].txStats
            if st and old and old.since == st.since then st.yields = old.yields end
            node.syncedChars[name] = {
                classFile        = NS.CLASS_COLORS[cls or ""] and cls or nil,
                hasAlchemy       = a == "1",
                hasJewelcrafting = j == "1",
                transmuteCDUntil = (tx > 0) and (now + tx) or 0,
                icyPrismCDUntil  = (ip > 0) and (now + ip) or 0,
                cdUpdatedAt      = now,
                syncedFrom       = fromName,
                txStats          = st,
            }
            applied = applied + 1
        end
    end
    return applied
end

-- Raise each count to the higher of ours and theirs. Counts only grow between
-- resets, so the higher one is never wrong. Different start dates: left alone.
local function MergeStatsMax(info, st, node)
    if not st or (node.txStatsResetAt and st.since < node.txStatsResetAt) then return false end
    local function prismHasData(p)
        return type(p) == "table" and ((tonumber(p.opened) or 0) > 0 or next(p.items or {}))
    end
    local mine = info.txStats
    if type(mine) ~= "table" then
        if not next(st.counts) and not prismHasData(st.prism) then return false end
        info.txStats = st
        return true
    end
    if (tonumber(mine.since) or 0) ~= st.since then return false end
    mine.counts = mine.counts or {}
    mine.crafts = mine.crafts or {}
    if type(mine.prism) ~= "table" then mine.prism = { opened = 0, items = {} } end
    mine.prism.items = mine.prism.items or {}
    local changed = false
    for _, field in ipairs({ "counts", "crafts" }) do
        for k, n in pairs(st[field] or {}) do
            if n > (tonumber(mine[field][k]) or 0) then
                mine[field][k] = n
                changed = true
            end
        end
    end
    local sp = type(st.prism) == "table" and st.prism or {}
    local sOpened = tonumber(sp.opened) or 0
    if sOpened > (tonumber(mine.prism.opened) or 0) then
        mine.prism.opened = sOpened
        changed = true
    end
    for id, n in pairs(type(sp.items) == "table" and sp.items or {}) do
        n = tonumber(n) or 0
        if n > (tonumber(mine.prism.items[id]) or 0) then
            mine.prism.items[id] = n
            changed = true
        end
    end
    return changed
end

-- F records: another account's copy of a character we don't own. Max-merge it
-- into our copy, or keep it as a new entry if we had none. Returns how many
-- characters changed.
local function ApplyForwarded(recs, fromName)
    local node = NS.GetRealmData()
    node.syncedChars = node.syncedChars or {}
    local changed = 0
    for i = 1, #recs do
        local name, stats = strsplit(",", recs[i])
        if NS.ValidateCharacterName then name = NS.ValidateCharacterName(name) else name = Norm(name) end
        if name and not (node.knownChars or {})[name] then
            local st = NS.DecodeTxStats and NS.DecodeTxStats(stats)
            local info = node.syncedChars[name]
            local existed = type(info) == "table"
            if not existed then
                info = { hasAlchemy = false, hasJewelcrafting = false, transmuteCDUntil = 0,
                    icyPrismCDUntil = 0, cdUpdatedAt = 0, syncedFrom = fromName }
            end
            if MergeStatsMax(info, st, node) then
                if not existed then node.syncedChars[name] = info end
                changed = changed + 1
            end
        end
    end
    return changed
end

local RECOVER_MIN = 120 -- ignore differences that are just timing drift

-- K records: another account's copy of OUR characters. A later cooldown than
-- ours means this client lost it (crashed before saving), so take theirs.
-- The open tradeskill window still has the final say for the current character.
local function RecoverOwnRecords(payload)
    local node = NS.GetRealmData()
    local now = time()
    local names = {}
    for rec in (payload or ""):gmatch("[^;]+") do
        local name, tx, ip, stats = strsplit(",", rec)
        if NS.ValidateCharacterName then name = NS.ValidateCharacterName(name) else name = Norm(name) end
        local info = name and node.knownChars[name]
        if type(info) == "table" then
            tx = math.min(MAX_CD, math.max(0, tonumber(tx) or 0))
            ip = math.min(MAX_CD, math.max(0, tonumber(ip) or 0))
            local got = false
            if tx > 0 and now + tx > (tonumber(info.transmuteCDUntil) or 0) + RECOVER_MIN then
                info.transmuteCDUntil = now + tx
                info.hasAlchemy = true
                got = true
            end
            if ip > 0 and now + ip > (tonumber(info.icyPrismCDUntil) or 0) + RECOVER_MIN then
                info.icyPrismCDUntil = now + ip
                info.hasJewelcrafting = true
                got = true
            end
            if MergeStatsMax(info, NS.DecodeTxStats and NS.DecodeTxStats(stats), node) then
                got = true
            end
            if got then table.insert(names, name) end
        end
    end
    return names
end

local receiver = CreateFrame("Frame")
receiver:RegisterEvent("CHAT_MSG_ADDON")
receiver:SetScript("OnEvent", function(self, event, prefix, message, channel, from)
    if prefix ~= PREFIX or channel ~= "WHISPER" then return end
    if not NS.IsSyncEnabled() then return end
    local fromName = Norm(from)
    if not fromName or fromName:lower() == (Norm(UnitName("player")) or ""):lower() then return end
    local lname = fromName:lower()

    local kind, sess, a1, a2, a3 = strsplit(SEP, message)
    if not kind or not sess then return end

    local pend = pendingOut[lname]
    local isReply = pend and pend.sess == sess

    if kind == "N" then
        if isReply then
            pendingOut[lname] = nil
            NS.Print(fromName .. " doesn't trust this character. On that account, add "
                .. (Norm(UnitName("player")) or "this character") .. " to its roster.")
        end
        return
    end

    if not isReply and not NS.IsSyncTrusted(fromName) then
        if kind == "E" and a3 ~= "1" then Queue(fromName, "N", sess) end
        return
    end

    if kind == "P" then
        -- A trusted alt just logged in: start a quiet two-way sync with it
        if not NS.IsAutoSyncEnabled() then return end
        peers[lname] = fromName
        local s = NewSess()
        pendingOut[lname] = { sess = s, at = GetTime(), name = fromName, quiet = true }
        SendOwnData(fromName, s, true, true)
        return
    end

    local key = lname .. sess
    if kind == "R" then
        local ts = tonumber(a1)
        local node = NS.GetRealmData()
        if ts and ts > (node.txStatsResetAt or 0) and ts <= time() + 86400 then
            NS.ResetTransmuteStats(ts)
        end
    elseif kind == "K" then
        local names = RecoverOwnRecords(a1)
        if #names > 0 then
            NS.Print(string.format("Recovered unsaved data for %s from %s.", table.concat(names, ", "), fromName))
            NS.FireCallback("ROSTER_CHANGED")
            NS.FireCallback("COOLDOWNS_UPDATED")
            NS.FireCallback("TX_STATS_CHANGED")
        end
    elseif kind == "D" then
        local buf = inbound[key] or { recs = {}, fwd = {} }
        inbound[key] = buf
        for rec in (a1 or ""):gmatch("[^;]+") do
            table.insert(buf.recs, rec)
        end
    elseif kind == "F" then
        local buf = inbound[key] or { recs = {}, fwd = {} }
        inbound[key] = buf
        for rec in (a1 or ""):gmatch("[^;]+") do
            table.insert(buf.fwd, rec)
        end
    elseif kind == "Y" then
        local buf = inbound[key] or { recs = {}, fwd = {} }
        inbound[key] = buf
        buf.yields = buf.yields or {}
        for rec in (a1 or ""):gmatch("[^;]+") do
            table.insert(buf.yields, rec)
        end
    elseif kind == "E" then
        local buf = inbound[key] or { recs = {}, fwd = {} }
        inbound[key] = nil
        local applied = ApplyRecords(buf.recs, fromName)
        ApplyForwarded(buf.fwd or {}, fromName)
        NS.ApplyYieldRecords(buf.yields or {}) -- after the characters exist
        local quiet = (a3 == "1") or (isReply and pend.quiet)
        if isReply then pendingOut[lname] = nil end
        peers[lname] = fromName
        NS.Print(string.format("Synced %d character%s from %s%s.", applied, applied == 1 and "" or "s", fromName, quiet and " (auto)" or ""))
        AlchemistsAnonymousDB.syncLast = { name = fromName, at = time(), auto = quiet and true or false }
        NS.FireCallback("SETTINGS_CHANGED")
        NS.FireCallback("ROSTER_CHANGED")
        NS.FireCallback("COOLDOWNS_UPDATED")
        NS.FireCallback("TX_STATS_CHANGED")
        if a2 == "1" then
            SendOwnData(fromName, sess, false, quiet)
        end
    end
end)

-- Report syncs that got no answer
local watchdog = CreateFrame("Frame")
local watchElapsed = 0
watchdog:SetScript("OnUpdate", function(self, elapsed)
    watchElapsed = watchElapsed + elapsed
    if watchElapsed < 1 then return end
    watchElapsed = 0
    local now = GetTime()
    for lname, p in pairs(pendingOut) do
        if now - p.at > REPLY_TIMEOUT + #outbox * SEND_INTERVAL then
            pendingOut[lname] = nil
            if not p.quiet then NS.Print("No sync reply from " .. p.name .. ". Check they're online on your other account (same realm and faction) with sync turned on.") end
        end
    end
end)

-- A whisper to an offline character makes the server reply "No player named
-- 'X' is currently playing." once per message. Swallow those for our sync
-- targets, drop what's still queued for them, and say it once.
local notFoundPattern
if ERR_CHAT_PLAYER_NOT_FOUND_S then
    -- "No player named '%s' is currently playing." -> "^No player named '(.+)' ..."
    local p = ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%s", "(.+)")
    notFoundPattern = "^" .. p .. "$"
end

local function IsSyncTarget(lname)
    if pendingOut[lname] then return true end
    -- Only right after we whispered them, so your own whispers still get the error
    if recentSend[lname] and GetTime() - recentSend[lname] < 10 then return true end
    for i = 1, #outbox do
        if outbox[i].target:lower() == lname then return true end
    end
    return false
end

if notFoundPattern and ChatFrame_AddMessageEventFilter then
    ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", function(self, event, msg)
        local who = msg and msg:match(notFoundPattern)
        local lname = who and (Norm(who) or ""):lower()
        if not lname or lname == "" or not IsSyncTarget(lname) then return false end
        for i = #outbox, 1, -1 do
            if outbox[i].target:lower() == lname then table.remove(outbox, i) end
        end
        peers[lname] = nil
        local p = pendingOut[lname]
        if p then
            pendingOut[lname] = nil
            if not p.quiet then
                NS.Print(p.name .. " isn't online. Log in on that character first, then sync.")
            end
        end
        return true
    end)
end
