local addonName, NS = ...

function NS.IsAlchemyOpen()
    if not TradeSkillFrame or not TradeSkillFrame:IsShown() then
        return false
    end
    if IsTradeSkillLinked and IsTradeSkillLinked() then
        return false
    end
    local title = GetTradeSkillLine and GetTradeSkillLine()
    return title == "Alchemy"
end

function NS.GetSharedTransmuteCooldown()
    -- Check spell cooldowns for known transmute spells (ignoring 1.5s GCD)
    for i = 1, #NS.TRANSMUTES do
        local start, duration = GetSpellCooldown(NS.TRANSMUTES[i].spellName)
        if start and duration and start > 0 and duration > 1.5 then
            local remaining = (start + duration) - GetTime()
            if remaining > 0 then
                return true, remaining
            end
        end
    end
    return false, 0
end

function NS.FormatCooldown(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local hrs = math.floor(seconds / 3600)
    local mins = math.floor((seconds % 3600) / 60)
    if hrs > 0 then
        return string.format("%dh %02dm", hrs, mins)
    end
    return string.format("%dm", mins)
end

local function FindSkillIndexByName(spellName)
    if not NS.IsAlchemyOpen() then
        return nil
    end
    local numSkills = GetNumTradeSkills() or 0
    for i = 1, numSkills do
        local skillName, skillType = GetTradeSkillInfo(i)
        if skillType ~= "header" and skillName == spellName then
            return i
        end
    end
    return nil
end

function NS.GetTransmuteCraftableCount(recipe)
    local skillIndex = FindSkillIndexByName(recipe.spellName)
    if skillIndex then
        local numReagents = GetTradeSkillNumReagents(skillIndex) or 0
        if numReagents == 0 then return 0 end
        local minCrafts = nil
        for r = 1, numReagents do
            local _, _, reagentCount, playerReagentCount = GetTradeSkillReagentInfo(skillIndex, r)
            if not reagentCount or reagentCount <= 0 then
                return 0
            end
            local possible = math.floor((playerReagentCount or 0) / reagentCount)
            if not minCrafts or possible < minCrafts then
                minCrafts = possible
            end
        end
        return minCrafts or 0
    end

    -- Fallback bag count for primary reagent when trade skill window isn't open
    local total = 0
    for i = 1, #(recipe.reagentIDs or {}) do
        local itemID = recipe.reagentIDs[i]
        for bag = 0, 4 do
            local slots = GetContainerNumSlots(bag) or 0
            for slot = 1, slots do
                if GetContainerItemID(bag, slot) == itemID then
                    local _, count = GetContainerItemInfo(bag, slot)
                    total = total + (count or 0)
                end
            end
        end
    end
    return total
end

function NS.TriggerTransmute(recipe)
    if not recipe then return false end
    local onCD, rem = NS.GetSharedTransmuteCooldown()
    if onCD then
        NS.Print(recipe.spellName .. " is on cooldown (" .. NS.FormatCooldown(rem) .. " remaining).")
        return false
    end

    if not NS.IsAlchemyOpen() then
        NS.Print("Open Alchemy first to craft " .. recipe.spellName .. ".")
        return false
    end

    local skillIndex = FindSkillIndexByName(recipe.spellName)
    if not skillIndex then
        NS.Print("Recipe not found in open Alchemy list: " .. recipe.spellName)
        return false
    end

    local count = NS.GetTransmuteCraftableCount(recipe)
    if count <= 0 then
        NS.Print("Insufficient reagents for " .. recipe.spellName .. ".")
        return false
    end

    DoTradeSkill(skillIndex, 1)
    NS.PrintVerbose("Crafted 1x " .. recipe.spellName)
    return true
end
