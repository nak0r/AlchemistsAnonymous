local addonName, NS = ...

local function NormalizeName(raw)
    if type(raw) ~= "string" then return nil end
    local trimmed = raw:match("^%s*(.-)%s*$")
    if not trimmed or trimmed == "" then return nil end
    trimmed = trimmed:match("^([^%-]+)") or trimmed
    if #trimmed == 0 or #trimmed > 24 then return nil end -- bytes; accented letters use 2
    local lower = trimmed:lower()
    return lower:sub(1, 1):upper() .. lower:sub(2)
end

-- WoW character name rules: 2-12 letters (accented letters allowed), no digits,
-- spaces, or symbols, and no letter three times in a row.
-- Returns the normalized name, or nil and a reason.
function NS.ValidateCharacterName(raw)
    local norm = NormalizeName(raw)
    if not norm then return nil, "must be 2-12 letters" end
    local count, prev, run = 0, nil, 0
    for ch in norm:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if #ch == 1 and not ch:match("%a") then
            return nil, "letters only"
        end
        count = count + 1
        local key = ch:lower()
        if key == prev then
            run = run + 1
            if run >= 3 then return nil, "no letter three times in a row" end
        else
            prev, run = key, 1
        end
    end
    if count < 2 or count > 12 then return nil, "must be 2-12 letters" end
    return norm
end

local function PlayerHasProfessionSkill(profName)
    local numSkills = GetNumSkillLines and GetNumSkillLines() or 0
    for i = 1, numSkills do
        local skillName, isHeader, _, skillRank, _, _, skillMaxRank = GetSkillLineInfo(i)
        if not isHeader and skillName == profName then
            if (skillMaxRank and skillMaxRank > 0) or (skillRank and skillRank > 0) then
                return true
            end
        end
    end
    return false
end

function NS.PlayerHasAlchemySkill()
    return PlayerHasProfessionSkill("Alchemy")
end

function NS.PlayerHasJewelcraftingSkill()
    return PlayerHasProfessionSkill("Jewelcrafting")
end

function NS.RecordCurrentCharacter()
    local name, realm, faction, classFile = NS.GetPlayerContext()
    local norm = NormalizeName(name)
    if not norm then return end

    local node = NS.GetRealmData(realm, faction)
    local numSkills = GetNumSkillLines and GetNumSkillLines() or 0
    local hasAlch = NS.PlayerHasAlchemySkill()
    if NS.IsAlchemyOpen and NS.IsAlchemyOpen() then
        hasAlch = true
    end

    local hasJC = NS.PlayerHasJewelcraftingSkill()
    if NS.IsProfessionOpen and NS.IsProfessionOpen("Jewelcrafting") then
        hasJC = true
    end

    -- Migrate any early-login Neutral entry for this character once real faction is known
    local prev = node.knownChars[norm] or {}
    if faction ~= "Neutral" and AlchemistsAnonymousDB and AlchemistsAnonymousDB.realms
       and AlchemistsAnonymousDB.realms[realm] and AlchemistsAnonymousDB.realms[realm]["Neutral"] then
        local neutralChars = AlchemistsAnonymousDB.realms[realm]["Neutral"].knownChars
        local n = neutralChars and neutralChars[norm]
        if n then
            -- Merge rather than replace, so saved cooldowns aren't lost
            for k, v in pairs(n) do
                if k == "transmuteCDUntil" or k == "icyPrismCDUntil" then
                    prev[k] = math.max(tonumber(prev[k]) or 0, tonumber(v) or 0)
                elseif prev[k] == nil then
                    prev[k] = v
                end
            end
            neutralChars[norm] = nil
        end
    end

    local finalAlch = hasAlch
    local finalJC = hasJC
    if numSkills == 0 then
        finalAlch = finalAlch or prev.hasAlchemy or false
        finalJC = finalJC or prev.hasJewelcrafting or false
    end

    -- Update in place so saved cooldowns (transmuteCDUntil etc.) survive
    prev.hasAlchemy       = finalAlch
    prev.hasJewelcrafting = finalJC
    prev.classFile        = classFile or prev.classFile
    prev.lastSeen         = time()
    node.knownChars[norm] = prev
    NS.FireCallback("ROSTER_CHANGED")
end

local function FindRosterIndex(roster, normName)
    local target = normName:lower()
    for i = 1, #roster do
        if roster[i].name and roster[i].name:lower() == target then
            return i
        end
    end
    return nil
end

function NS.AddAltToRoster(rawName, source)
    local norm, why = NS.ValidateCharacterName(rawName)
    if not norm then
        return false, "Invalid name '" .. tostring(rawName) .. "' (" .. why .. ")"
    end
    local playerName = NormalizeName(UnitName("player") or "")
    if playerName and norm:lower() == playerName:lower() then
        return false, "Cannot add active sender character"
    end

    local node = NS.GetRealmData()
    if FindRosterIndex(node.roster, norm) then
        return false, norm .. " is already in roster"
    end

    table.insert(node.roster, {
        name = norm,
        source = source or "Manual",
        enabled = true,
    })
    NS.FireCallback("ROSTER_CHANGED")
    return true, "Added " .. norm
end

function NS.AddMultipleAlts(rawText, source)
    local added, skipped = 0, 0
    for token in tostring(rawText or ""):gmatch("[^,;%s]+") do
        local ok, msg = NS.AddAltToRoster(token, source or "Manual")
        if ok then
            added = added + 1
        else
            skipped = skipped + 1
            if msg and (source or "Manual") == "Manual" then NS.Print(msg) end
        end
    end
    return added, skipped
end

function NS.RemoveAltFromRoster(index)
    local node = NS.GetRealmData()
    if index >= 1 and index <= #node.roster then
        table.remove(node.roster, index)
        NS.FireCallback("ROSTER_CHANGED")
    end
end

function NS.ToggleAltEnabled(index, enabled)
    local node = NS.GetRealmData()
    local entry = node.roster[index]
    if not entry then return end
    if enabled == nil then
        entry.enabled = not entry.enabled
    else
        entry.enabled = enabled and true or false
    end
    NS.FireCallback("ROSTER_CHANGED")
end

function NS.AreAllAltsEnabled()
    local node = NS.GetRealmData()
    if not node.roster or #node.roster == 0 then return false end
    for i = 1, #node.roster do
        if not node.roster[i].enabled then
            return false
        end
    end
    return true
end

function NS.SetAllAltsEnabled(enabled)
    local node = NS.GetRealmData()
    if not node.roster or #node.roster == 0 then return end
    local targetState = enabled and true or false
    for i = 1, #node.roster do
        node.roster[i].enabled = targetState
    end
    NS.FireCallback("ROSTER_CHANGED")
end

function NS.MoveAlt(index, delta)
    local node = NS.GetRealmData()
    local target = index + delta
    if index < 1 or index > #node.roster or target < 1 or target > #node.roster then
        return
    end
    node.roster[index], node.roster[target] = node.roster[target], node.roster[index]
    NS.FireCallback("ROSTER_CHANGED")
end

function NS.SetAltDispatchItem(index, itemID, stackSize)
    local node = NS.GetRealmData()
    local entry = node.roster[index]
    if not entry then return end
    entry.itemID = itemID
    if itemID == nil then
        entry.stackSize = nil
    elseif stackSize ~= nil then
        entry.stackSize = math.max(1, math.min(20, tonumber(stackSize) or 1))
    end
    NS.FireCallback("ROSTER_CHANGED")
end

function NS.SetAltStackSize(index, stackSize)
    local node = NS.GetRealmData()
    local entry = node.roster[index]
    if not entry then return end
    if stackSize == nil then
        entry.stackSize = nil
    else
        entry.stackSize = math.max(1, math.min(20, tonumber(stackSize) or 1))
    end
    NS.FireCallback("ROSTER_CHANGED")
end

-- Returns the alt's custom item override, or nil when overrides are disabled.
function NS.GetAltItemOverride(entry)
    if not NS.ALLOW_ALT_ITEM_OVERRIDE or not entry then return nil end
    return entry.itemID
end

function NS.ClearAllAltOverrides()
    local node = NS.GetRealmData()
    for i = 1, #node.roster do
        node.roster[i].itemID = nil
        node.roster[i].stackSize = nil
    end
    NS.FireCallback("ROSTER_CHANGED")
end

function NS.HasAnyAltOverrides()
    local node = NS.GetRealmData()
    for i = 1, #node.roster do
        if NS.GetAltItemOverride(node.roster[i]) ~= nil or node.roster[i].stackSize ~= nil then
            return true
        end
    end
    return false
end

function NS.GetOrderedRosterView()
    local node = NS.GetRealmData()
    local roster = (node and node.roster) or {}
    local enabledEntries = {}
    local disabledEntries = {}

    for i = 1, #roster do
        local entry = roster[i]
        if entry then
            local wrapped = {
                rosterIndex = i,
                entry = entry,
            }
            if entry.enabled then
                table.insert(enabledEntries, wrapped)
            else
                table.insert(disabledEntries, wrapped)
            end
        end
    end

    local ordered = {}
    for i = 1, #enabledEntries do
        table.insert(ordered, enabledEntries[i])
    end
    for i = 1, #disabledEntries do
        table.insert(ordered, disabledEntries[i])
    end
    return ordered
end

function NS.GetActiveAlts()
    local node = NS.GetRealmData()
    local settings = NS.GetSettings()
    local defaultItemID = settings.dispatchItemID or NS.SCARLET_RUBY_ID
    local defaultStack = tonumber(settings.stackSize) or 5
    local active = {}
    for i = 1, #node.roster do
        local entry = node.roster[i]
        if entry.enabled and entry.name and entry.name ~= "" then
            table.insert(active, {
                index = i,
                name = entry.name,
                source = entry.source,
                itemID = NS.GetAltItemOverride(entry) or defaultItemID,
                stackSize = entry.stackSize or defaultStack,
                isCustom = (NS.GetAltItemOverride(entry) ~= nil or entry.stackSize ~= nil),
            })
        end
    end
    return active
end

function NS.ImportCurrentAccount(alchemistsOnly)
    local playerName, realm, faction = NS.GetPlayerContext()
    local selfNorm = NormalizeName(playerName) or ""
    local node = NS.GetRealmData(realm, faction)

    local added, skipped = 0, 0
    for charName, info in pairs(node.knownChars) do
        local norm = NormalizeName(charName)
        if norm and norm:lower() ~= selfNorm:lower() then
            local passesFilter = (not alchemistsOnly) or (info and info.hasAlchemy)
            if passesFilter then
                local ok = NS.AddAltToRoster(norm, "Local")
                if ok then
                    added = added + 1
                else
                    skipped = skipped + 1
                end
            end
        end
    end
    return added, skipped
end

function NS.ExportAltsString(alchemistsOnly)
    local _, realm, faction = NS.GetPlayerContext()
    local node = NS.GetRealmData(realm, faction)
    local names = {}
    local seen = {}

    for charName, info in pairs(node.knownChars) do
        local norm = NormalizeName(charName)
        if norm and not seen[norm:lower()] then
            if (not alchemistsOnly) or (info and info.hasAlchemy) then
                seen[norm:lower()] = true
                table.insert(names, norm)
            end
        end
    end

    if not alchemistsOnly then
        for i = 1, #node.roster do
            local norm = NormalizeName(node.roster[i].name)
            if norm and not seen[norm:lower()] then
                seen[norm:lower()] = true
                table.insert(names, norm)
            end
        end
    end

    table.sort(names)
    return string.format("AA1:%s:%s:%s", realm, faction, table.concat(names, ","))
end

function NS.ImportAltsString(rawString)
    if type(rawString) ~= "string" then
        return false, "Invalid import string"
    end
    local cleaned = rawString:match("^%s*(.-)%s*$")
    local prefix, realm, faction, listPart = cleaned:match("^(AA1):([^:]+):([^:]+):(.*)$")
    if prefix ~= "AA1" or not realm or not faction then
        return false, "Expected format AA1:<Realm>:<Faction>:<Name1,Name2,...>"
    end

    local _, curRealm, curFaction = NS.GetPlayerContext()
    if realm:lower() ~= curRealm:lower() or faction:lower() ~= curFaction:lower() then
        return false, string.format("Mismatch: string is %s/%s, current is %s/%s", realm, faction, curRealm, curFaction)
    end

    local added, skipped = NS.AddMultipleAlts(listPart, "AltAcct")
    return true, string.format("Imported %d alt(s) (%d skipped/existing)", added, skipped)
end

-- Character info from this account, or from another account via Sync
function NS.GetCharInfo(charName)
    if not charName then return nil end
    local node = NS.GetRealmData()
    local norm = NormalizeName(charName) or charName
    local own = node.knownChars and (node.knownChars[norm] or node.knownChars[charName])
    if own then return own end
    return node.syncedChars and (node.syncedChars[norm] or node.syncedChars[charName])
end

-- True when a saved cooldown has run out but the addon hasn't seen the
-- character since, so "ready" is a guess (it may have crafted unseen).
local function IsUnverifiedReady(info, untilTs, isCurrent)
    if isCurrent or not info or untilTs <= 0 or untilTs > time() then return false end
    local seen = math.max(tonumber(info.lastSeen) or 0, tonumber(info.cdUpdatedAt) or 0)
    return seen < untilTs
end
NS.IsUnverifiedReady = IsUnverifiedReady

function NS.GetCharacterCooldowns(charName)
    if not charName or charName == "" then
        return {
            transmuteOnCD = false,
            transmuteRem = 0,
            icyPrismOnCD = false,
            icyPrismRem = 0,
            hasAlchemy = false,
            hasJewelcrafting = false,
            hasData = false,
        }
    end
    local norm = NormalizeName(charName) or charName
    local info = NS.GetCharInfo(charName)
    if not info then
        return {
            transmuteOnCD = false,
            transmuteRem = 0,
            icyPrismOnCD = false,
            icyPrismRem = 0,
            hasAlchemy = false,
            hasJewelcrafting = false,
            hasData = false,
        }
    end
    local now = time()
    local playerNorm = NormalizeName((NS.GetPlayerContext and select(1, NS.GetPlayerContext())) or UnitName("player") or "")
    local isCurrentPlayer = (playerNorm ~= nil and norm:lower() == playerNorm:lower())

    local txUntil = NS.SaneUntil(info.transmuteCDUntil)
    local ipUntil = NS.SaneUntil(info.icyPrismCDUntil)
    local txRem = math.max(0, txUntil - now)
    local ipRem = math.max(0, ipUntil - now)
    local hasAlch = info.hasAlchemy and true or false
    local hasJC = info.hasJewelcrafting and true or false

    if isCurrentPlayer then
        local numSkills = GetNumSkillLines and GetNumSkillLines() or 0
        local liveAlch = (NS.PlayerHasAlchemySkill and NS.PlayerHasAlchemySkill()) or (NS.IsAlchemyOpen and NS.IsAlchemyOpen()) or false
        local liveJC = (NS.PlayerHasJewelcraftingSkill and NS.PlayerHasJewelcraftingSkill())
            or (NS.IsProfessionOpen and NS.IsProfessionOpen("Jewelcrafting"))
            or (NS.HasJewelcraftingBeenOpened and NS.HasJewelcraftingBeenOpened())
            or false
        if numSkills > 0 or liveAlch then
            hasAlch = liveAlch
        end
        if numSkills > 0 or liveJC then
            hasJC = liveJC
        end
        if NS.GetSharedTransmuteCooldown then
            local liveTxOnCD, liveTxRem = NS.GetSharedTransmuteCooldown()
            if liveTxOnCD and liveTxRem and liveTxRem > 0 then
                hasAlch = true
                txRem = liveTxRem
            end
        end
        if NS.GetRecipeCooldown and NS.TRANSMUTES then
            for i = 1, #NS.TRANSMUTES do
                if NS.TRANSMUTES[i].key == "icyprism" then
                    local liveIpOnCD, liveIpRem = NS.GetRecipeCooldown(NS.TRANSMUTES[i])
                    if liveIpOnCD and liveIpRem and liveIpRem > 0 then
                        hasJC = true
                        ipRem = liveIpRem
                    end
                    break
                end
            end
        end
    end
    return {
        transmuteOnCD = hasAlch and (txRem > 0),
        transmuteRem = hasAlch and txRem or 0,
        icyPrismOnCD = hasJC and (ipRem > 0),
        icyPrismRem = hasJC and ipRem or 0,
        transmuteUnverified = hasAlch and txRem <= 0 and IsUnverifiedReady(info, txUntil, isCurrentPlayer),
        icyPrismUnverified = hasJC and ipRem <= 0 and IsUnverifiedReady(info, ipUntil, isCurrentPlayer),
        hasAlchemy = hasAlch,
        hasJewelcrafting = hasJC,
        hasData = (info.cdUpdatedAt ~= nil or txUntil > 0 or ipUntil > 0 or hasAlch or hasJC),
        lastSeen = info.lastSeen,
        classFile = info.classFile,
    }
end

function NS.GetAccountCooldownSummary()
    if NS.SyncCurrentCharacterCooldowns then
        NS.SyncCurrentCharacterCooldowns()
    end
    local node = NS.GetRealmData()
    local now = time()
    local playerNorm = NormalizeName((NS.GetPlayerContext and select(1, NS.GetPlayerContext())) or UnitName("player") or "")
    local liveTxOnCD, liveTxRem = false, 0
    if NS.GetSharedTransmuteCooldown then
        liveTxOnCD, liveTxRem = NS.GetSharedTransmuteCooldown()
    end
    local liveIpOnCD, liveIpRem = false, 0
    if NS.GetRecipeCooldown and NS.TRANSMUTES then
        for i = 1, #NS.TRANSMUTES do
            if NS.TRANSMUTES[i].key == "icyprism" then
                liveIpOnCD, liveIpRem = NS.GetRecipeCooldown(NS.TRANSMUTES[i])
                break
            end
        end
    end

    local txReadyCount, txTotalTracked = 0, 0
    local ipReadyCount, ipTotalTracked = 0, 0
    local txAlts, ipAlts = {}, {}

    -- This account's characters plus any synced from your other accounts
    local allChars = {}
    for n, i in pairs(node.knownChars or {}) do allChars[n] = i end
    for n, i in pairs(node.syncedChars or {}) do
        if allChars[n] == nil then allChars[n] = i end
    end

    if node.knownChars then
        for charName, info in pairs(allChars) do
            if type(info) == "table" then
                local normChar = NormalizeName(charName) or charName
                local isCurrent = (playerNorm ~= nil and normChar:lower() == playerNorm:lower())

                local numSkills = isCurrent and (GetNumSkillLines and GetNumSkillLines() or 0) or 0
                local hasAlch = info.hasAlchemy and true or false
                local txUntil = NS.SaneUntil(info.transmuteCDUntil)
                local txRem = math.max(0, txUntil - now)
                if isCurrent then
                    local liveAlch = (NS.PlayerHasAlchemySkill and NS.PlayerHasAlchemySkill()) or (NS.IsAlchemyOpen and NS.IsAlchemyOpen()) or false
                    if numSkills > 0 or liveAlch then
                        hasAlch = liveAlch
                    end
                    if liveTxOnCD and liveTxRem and liveTxRem > 0 then
                        hasAlch = true
                        txRem = liveTxRem
                    end
                end
                if not hasAlch then
                    txRem = 0
                end
                if hasAlch then
                    txTotalTracked = txTotalTracked + 1
                    local onCD = (txRem > 0)
                    if not onCD then
                        txReadyCount = txReadyCount + 1
                    end
                    table.insert(txAlts, {
                        name = charName,
                        classFile = info.classFile,
                        hasProf = true,
                        onCD = onCD,
                        rem = txRem,
                        unverified = (not onCD) and IsUnverifiedReady(info, txUntil, isCurrent),
                    })
                end

                local hasJC = info.hasJewelcrafting and true or false
                local ipUntil = NS.SaneUntil(info.icyPrismCDUntil)
                local ipRem = math.max(0, ipUntil - now)
                if isCurrent then
                    local liveJC = (NS.PlayerHasJewelcraftingSkill and NS.PlayerHasJewelcraftingSkill())
                        or (NS.IsProfessionOpen and NS.IsProfessionOpen("Jewelcrafting"))
                        or (NS.HasJewelcraftingBeenOpened and NS.HasJewelcraftingBeenOpened())
                        or false
                    if numSkills > 0 or liveJC then
                        hasJC = liveJC
                    end
                    if liveIpOnCD and liveIpRem and liveIpRem > 0 then
                        hasJC = true
                        ipRem = liveIpRem
                    end
                end
                if not hasJC then
                    ipRem = 0
                end
                if hasJC then
                    ipTotalTracked = ipTotalTracked + 1
                    local ipOnCD = (ipRem > 0)
                    if not ipOnCD then
                        ipReadyCount = ipReadyCount + 1
                    end
                    table.insert(ipAlts, {
                        name = charName,
                        classFile = info.classFile,
                        hasProf = true,
                        onCD = ipOnCD,
                        rem = ipRem,
                        unverified = (not ipOnCD) and IsUnverifiedReady(info, ipUntil, isCurrent),
                    })
                end
            end
        end
    end

    -- Ready alts first, then least cooldown remaining; ties alphabetical
    -- (confirmed Ready before unconfirmed "Ready?")
    local function ByCooldown(a, b)
        local ra, rb = a.onCD and a.rem or 0, b.onCD and b.rem or 0
        if ra ~= rb then return ra < rb end
        if (a.unverified and true or false) ~= (b.unverified and true or false) then return not a.unverified end
        return a.name:lower() < b.name:lower()
    end
    table.sort(txAlts, ByCooldown)
    table.sort(ipAlts, ByCooldown)

    return {
        txReady = txReadyCount,
        txTracked = txTotalTracked,
        ipReady = ipReadyCount,
        ipTracked = ipTotalTracked,
        txAlts = txAlts,
        ipAlts = ipAlts,
    }
end

function NS.SyncCurrentCharacterCooldowns()
    local name, realm, faction, classFile = NS.GetPlayerContext and NS.GetPlayerContext()
    local norm = NormalizeName(name)
    if not norm then return end

    local node = NS.GetRealmData and NS.GetRealmData(realm, faction)
    if not node or not node.knownChars then return end

    local prev = node.knownChars[norm] or {}
    local numSkills = GetNumSkillLines and GetNumSkillLines() or 0
    local liveAlch = (NS.PlayerHasAlchemySkill and NS.PlayerHasAlchemySkill()) or (NS.IsAlchemyOpen and NS.IsAlchemyOpen()) or false
    local liveJC = (NS.PlayerHasJewelcraftingSkill and NS.PlayerHasJewelcraftingSkill())
        or (NS.IsProfessionOpen and NS.IsProfessionOpen("Jewelcrafting"))
        or (NS.HasJewelcraftingBeenOpened and NS.HasJewelcraftingBeenOpened())
        or false
    local hasAlch = (numSkills > 0) and liveAlch or (liveAlch or prev.hasAlchemy or false)
    local hasJC = (numSkills > 0) and liveJC or (liveJC or prev.hasJewelcrafting or false)

    local now = time()
    local txUntil = NS.SaneUntil(prev.transmuteCDUntil)
    local ipUntil = NS.SaneUntil(prev.icyPrismCDUntil)

    local ipRecipe, txRecipe = nil, nil
    for i = 1, #(NS.TRANSMUTES or {}) do
        local r = NS.TRANSMUTES[i]
        if r.key == "icyprism" then
            ipRecipe = r
        elseif not txRecipe and (r.profession or "Alchemy") == "Alchemy" then
            txRecipe = r
        end
    end

    -- Live state wins; a confirmed "ready" (tradeskill window open) clears the
    -- saved time; otherwise the saved time is kept until it expires.
    local function Resolve(recipe, untilTs)
        untilTs = NS.SaneUntil(untilTs)
        if not recipe or not NS.GetLiveRecipeCooldown then return untilTs, false end
        local onCD, rem, auth = NS.GetLiveRecipeCooldown(recipe)
        if onCD and rem > 0 then return now + rem, true end
        if auth or untilTs <= now then return 0, false end
        return untilTs, false
    end

    local txLive, ipLive
    txUntil, txLive = Resolve(txRecipe, txUntil)
    ipUntil, ipLive = Resolve(ipRecipe, ipUntil)
    if txLive then hasAlch = true end
    if ipLive then hasJC = true end

    prev.hasAlchemy       = hasAlch
    prev.hasJewelcrafting = hasJC
    prev.classFile        = classFile or prev.classFile
    -- A new cooldown (not just read drift) gets pushed to online alts (Sync.lua)
    local oldTx = NS.SaneUntil(prev.transmuteCDUntil)
    local oldIp = NS.SaneUntil(prev.icyPrismCDUntil)
    local changed = (txUntil > now and math.abs(txUntil - oldTx) > 120)
        or (ipUntil > now and math.abs(ipUntil - oldIp) > 120)
    prev.transmuteCDUntil = txUntil
    prev.icyPrismCDUntil  = ipUntil
    prev.cdUpdatedAt      = now
    prev.lastSeen         = now
    node.knownChars[norm] = prev
    if changed then NS.FireCallback("OWN_COOLDOWNS_CHANGED") end
end
