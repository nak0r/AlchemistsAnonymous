local addonName, NS = ...

local function NormalizeName(raw)
    if type(raw) ~= "string" then return nil end
    local trimmed = raw:match("^%s*(.-)%s*$")
    if not trimmed or trimmed == "" then return nil end
    -- Strip realm suffix if present on same-realm setups
    trimmed = trimmed:match("^([^%-]+)") or trimmed
    if #trimmed == 0 or #trimmed > 12 then return nil end
    local lower = trimmed:lower()
    return lower:sub(1, 1):upper() .. lower:sub(2)
end

function NS.PlayerHasAlchemySkill()
    local numSkills = GetNumSkillLines and GetNumSkillLines() or 0
    for i = 1, numSkills do
        local skillName, isHeader = GetSkillLineInfo(i)
        if not isHeader and skillName == "Alchemy" then
            return true
        end
    end
    return false
end

function NS.RecordCurrentCharacter()
    local name, realm, faction, classFile = NS.GetPlayerContext()
    local norm = NormalizeName(name)
    if not norm then return end

    local node = NS.GetRealmData(realm, faction)
    local hasAlch = NS.PlayerHasAlchemySkill()
    if NS.IsAlchemyOpen and NS.IsAlchemyOpen() then
        hasAlch = true
    end

    local prev = node.knownChars[norm] or {}
    node.knownChars[norm] = {
        hasAlchemy = hasAlch or prev.hasAlchemy or false,
        classFile  = classFile or prev.classFile,
        lastSeen   = time(),
    }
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
    local norm = NormalizeName(rawName)
    if not norm then
        return false, "Invalid character name"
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
        local ok = NS.AddAltToRoster(token, source or "Manual")
        if ok then
            added = added + 1
        else
            skipped = skipped + 1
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

function NS.MoveAlt(index, delta)
    local node = NS.GetRealmData()
    local target = index + delta
    if index < 1 or index > #node.roster or target < 1 or target > #node.roster then
        return
    end
    node.roster[index], node.roster[target] = node.roster[target], node.roster[index]
    NS.FireCallback("ROSTER_CHANGED")
end

function NS.GetActiveAlts()
    local node = NS.GetRealmData()
    local active = {}
    for i = 1, #node.roster do
        local entry = node.roster[i]
        if entry.enabled and entry.name and entry.name ~= "" then
            table.insert(active, { index = i, name = entry.name, source = entry.source })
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

    -- Include known chars from this account matching filter
    for charName, info in pairs(node.knownChars) do
        local norm = NormalizeName(charName)
        if norm and not seen[norm:lower()] then
            if (not alchemistsOnly) or (info and info.hasAlchemy) then
                seen[norm:lower()] = true
                table.insert(names, norm)
            end
        end
    end

    -- Also include existing roster entries when exporting unfiltered or manual/alt entries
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
