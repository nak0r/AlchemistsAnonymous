local addonName, NS = ...

-- ---------------------------------------------------------------------------
-- Account Sync
-- Shares class and cooldown info for each account's own characters with
-- another of your accounts that's online at the same time. Manual: nothing is
-- sent until you click Sync beside an alt in Settings (or /aa sync Name).
--
-- Trust: a sync from another character is accepted only if that character is
-- in your roster (Settings lists it with a Sync button per alt). The server
-- stamps each whisper with the real sender, so names can't be faked. A reply
-- to a sync you started is accepted from the character you synced with.
--
-- Data only: a sync never queues or sends mail or triggers any other action.
-- Wire format (addon whispers, prefix "AASync"):
--   D <sess> <rec;rec;...>   data chunk, rec = Name,CLASS,alch,jc,txRem,ipRem
--   E <sess> <count> <reply> end of data; reply=1 asks for their data back
--   N <sess>                 "I don't trust you" (so the sender gets a reason)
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

local function Norm(name)
    if type(name) ~= "string" then return nil end
    name = name:match("^%s*(.-)%s*$")
    name = name and name:match("^([^%-]+)")
    if not name or name == "" then return nil end
    local lower = name:lower()
    return lower:sub(1, 1):upper() .. lower:sub(2)
end

-- Last successful sync: { name = "Ransid", at = time() }
function NS.GetLastSync()
    AlchemistsAnonymousDB = AlchemistsAnonymousDB or {}
    return AlchemistsAnonymousDB.syncLast
end

function NS.IsSyncEnabled()
    return NS.GetSettings().syncEnabled ~= false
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
            table.insert(recs, string.format("%s,%s,%d,%d,%d,%d",
                name, info.classFile or "",
                info.hasAlchemy and 1 or 0, info.hasJewelcrafting and 1 or 0,
                math.floor(tx), math.floor(ip)))
        end
    end
    return recs
end

local function SendOwnData(target, sess, wantReply)
    local recs = BuildOwnRecords()
    local chunk = {}
    local len = 0
    for i = 1, #recs do
        if len + #recs[i] + 1 > MAX_PAYLOAD and #chunk > 0 then
            Queue(target, "D", sess, table.concat(chunk, ";"))
            chunk, len = {}, 0
        end
        table.insert(chunk, recs[i])
        len = len + #recs[i] + 1
    end
    if #chunk > 0 then
        Queue(target, "D", sess, table.concat(chunk, ";"))
    end
    Queue(target, "E", sess, tostring(#recs), wantReply and "1" or "0")
end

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
    local sess = tostring(math.random(100000, 999999))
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
        local name, cls, a, j, tx, ip = strsplit(",", recs[i])
        if NS.ValidateCharacterName then name = NS.ValidateCharacterName(name) else name = Norm(name) end
        -- Your own account's data always wins over synced data
        if name and not node.knownChars[name] then
            tx = math.min(MAX_CD, math.max(0, tonumber(tx) or 0))
            ip = math.min(MAX_CD, math.max(0, tonumber(ip) or 0))
            node.syncedChars[name] = {
                classFile        = NS.CLASS_COLORS[cls or ""] and cls or nil,
                hasAlchemy       = a == "1",
                hasJewelcrafting = j == "1",
                transmuteCDUntil = (tx > 0) and (now + tx) or 0,
                icyPrismCDUntil  = (ip > 0) and (now + ip) or 0,
                cdUpdatedAt      = now,
                syncedFrom       = fromName,
            }
            applied = applied + 1
        end
    end
    return applied
end

local receiver = CreateFrame("Frame")
receiver:RegisterEvent("CHAT_MSG_ADDON")
receiver:SetScript("OnEvent", function(self, event, prefix, message, channel, from)
    if prefix ~= PREFIX or channel ~= "WHISPER" then return end
    if not NS.IsSyncEnabled() then return end
    local fromName = Norm(from)
    if not fromName or fromName:lower() == (Norm(UnitName("player")) or ""):lower() then return end
    local lname = fromName:lower()

    local kind, sess, a1, a2 = strsplit(SEP, message)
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
        if kind == "E" then Queue(fromName, "N", sess) end
        return
    end

    local key = lname .. sess
    if kind == "D" then
        local buf = inbound[key] or { recs = {} }
        inbound[key] = buf
        for rec in (a1 or ""):gmatch("[^;]+") do
            table.insert(buf.recs, rec)
        end
    elseif kind == "E" then
        local buf = inbound[key] or { recs = {} }
        inbound[key] = nil
        local applied = ApplyRecords(buf.recs, fromName)
        if isReply then pendingOut[lname] = nil end
        NS.Print(string.format("Synced %d character%s from %s.", applied, applied == 1 and "" or "s", fromName))
        AlchemistsAnonymousDB.syncLast = { name = fromName, at = time() }
        NS.FireCallback("SETTINGS_CHANGED")
        NS.FireCallback("ROSTER_CHANGED")
        NS.FireCallback("COOLDOWNS_UPDATED")
        if a2 == "1" then
            SendOwnData(fromName, sess, false)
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
            NS.Print("No sync reply from " .. p.name .. ". Check they're online on your other account (same realm and faction) with sync turned on.")
        end
    end
end)

-- A whisper to an offline character makes the server reply "No player named
-- 'X' is currently playing." once per message. Swallow those for our sync
-- targets, drop what's still queued for them, and say it once.
local notFoundPattern
if ERR_CHAT_PLAYER_NOT_FOUND_S then
    notFoundPattern = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
end

local function IsSyncTarget(lname)
    if pendingOut[lname] then return true end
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
        local p = pendingOut[lname]
        if p then
            pendingOut[lname] = nil
            NS.Print(p.name .. " isn't online. Log in on that character first, then sync.")
        end
        return true
    end)
end
