local addonName, NS = ...

local jcOpenedThisSession = false

-- Longest cooldown we trust from the client or saved data (matches the sync cap)
NS.MAX_LIVE_CD = 8 * 24 * 3600

-- Saved cooldown end time, or 0 when it is missing or implausibly far away
function NS.SaneUntil(ts)
    ts = tonumber(ts) or 0
    if ts <= 0 or ts - time() > NS.MAX_LIVE_CD then return 0 end
    return ts
end

function NS.IsProfessionOpen(profName)
    if not TradeSkillFrame or not TradeSkillFrame:IsShown() then
        return false
    end
    if IsTradeSkillLinked and IsTradeSkillLinked() then
        return false
    end
    local title = GetTradeSkillLine and GetTradeSkillLine()
    if title == "Jewelcrafting" then
        jcOpenedThisSession = true
    end
    return title == (profName or "Alchemy")
end

function NS.IsAlchemyOpen()
    return NS.IsProfessionOpen("Alchemy")
end

function NS.HasJewelcraftingBeenOpened()
    if jcOpenedThisSession then
        return true
    end
    if NS.IsProfessionOpen("Jewelcrafting") then
        return true
    end
    return false
end

local function SpellCooldownRemaining(recipe)
    local start, duration = GetSpellCooldown(recipe.spellName)
    if (not start or start == 0) and recipe.spellID then
        start, duration = GetSpellCooldown(recipe.spellID)
    end
    if start and duration and start > 0 and duration > 1.5 then
        local remaining = (start + duration) - GetTime()
        if remaining > 0 and remaining <= NS.MAX_LIVE_CD then return remaining end
    end
    return 0
end

local FindSkillIndexForRecipe -- defined below

-- Reads a recipe's cooldown from the open tradeskill window. Returns nil when
-- that profession's window isn't open or the recipe isn't listed.
local function TradeSkillCooldownRemaining(recipe)
    if not GetTradeSkillCooldown or not FindSkillIndexForRecipe then return nil end
    local idx = FindSkillIndexForRecipe(recipe)
    if not idx then return nil end
    local v = tonumber(GetTradeSkillCooldown(idx)) or 0
    if v > NS.MAX_LIVE_CD then return nil end
    return v
end

-- Live cooldown from the client. Returns onCD, remaining, authoritative.
-- authoritative = true when the tradeskill window confirmed the state, so a
-- "ready" result may clear a saved cooldown; spell lookups alone can't.
function NS.GetLiveRecipeCooldown(recipe)
    if not recipe then return false, 0, false end
    local isAlch = (recipe.profession or "Alchemy") == "Alchemy"
    local list = isAlch and NS.TRANSMUTES or { recipe }
    for i = 1, #list do
        local r = list[i]
        if (r.profession or "Alchemy") == (recipe.profession or "Alchemy") then
            -- Transmutes share one cooldown, so the first listed recipe settles it
            local ts = TradeSkillCooldownRemaining(r)
            if ts then return ts > 0, ts, true end
            local sp = SpellCooldownRemaining(r)
            if sp > 0 then return true, sp, true end
        end
    end
    return false, 0, false
end

-- Saved cooldown for the current character (persists across sessions).
local function SavedCooldownRemaining(field)
    local info = NS.GetCharInfo and NS.GetCharInfo(UnitName("player") or "")
    local untilTs = info and tonumber(info[field]) or 0
    if untilTs - time() > NS.MAX_LIVE_CD then return 0 end
    return math.max(0, untilTs - time())
end

local function CooldownWithSaved(recipe, field)
    local onCD, rem, auth = NS.GetLiveRecipeCooldown(recipe)
    if onCD then return true, rem end
    if auth then return false, 0 end
    local saved = SavedCooldownRemaining(field)
    if saved > 0 then return true, saved end
    return false, 0
end

function NS.GetSharedTransmuteCooldown()
    for i = 1, #NS.TRANSMUTES do
        if (NS.TRANSMUTES[i].profession or "Alchemy") == "Alchemy" then
            return CooldownWithSaved(NS.TRANSMUTES[i], "transmuteCDUntil")
        end
    end
    return false, 0
end

function NS.GetRecipeCooldown(recipe)
    if not recipe then return false, 0 end
    if (recipe.profession or "Alchemy") == "Alchemy" then
        return NS.GetSharedTransmuteCooldown()
    end
    if recipe.key == "icyprism" then
        return CooldownWithSaved(recipe, "icyPrismCDUntil")
    end
    local onCD, rem = NS.GetLiveRecipeCooldown(recipe)
    return onCD, rem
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

local function ExpandAllTradeSkillHeaders()
    if not GetNumTradeSkills or not ExpandTradeSkillSubClass then return end
    local num = GetNumTradeSkills() or 0
    for i = num, 1, -1 do
        local _, skillType, _, isExpanded = GetTradeSkillInfo(i)
        if skillType == "header" and not isExpanded then
            ExpandTradeSkillSubClass(i)
        end
    end
end

FindSkillIndexForRecipe = function(recipe)
    local prof = recipe and (recipe.profession or "Alchemy") or "Alchemy"
    if not NS.IsProfessionOpen(prof) or not recipe then
        return nil
    end
    ExpandAllTradeSkillHeaders()
    local numSkills = GetNumTradeSkills() or 0
    local targetLower = (recipe.spellName or ""):lower()

    -- Pass 1: exact lowercase recipe name match (immune to DBC spellID differences)
    if targetLower ~= "" then
        for i = 1, numSkills do
            local skillName, skillType = GetTradeSkillInfo(i)
            if skillType ~= "header" and skillName then
                if skillName:lower() == targetLower then
                    return i
                end
            end
        end
    end

    -- Pass 2: exact recipe spellID match
    if recipe.spellID and GetTradeSkillRecipeLink then
        for i = 1, numSkills do
            local skillName, skillType = GetTradeSkillInfo(i)
            if skillType ~= "header" and skillName then
                local link = GetTradeSkillRecipeLink(i)
                if link then
                    local linkSpellID = tonumber(link:match("enchant:(%d+)") or link:match("spell:(%d+)"))
                    if linkSpellID == recipe.spellID then
                        return i
                    end
                end
            end
        end
    end

    return nil
end

-- Saved full reagent lists read from the tradeskill window, keyed by recipe key.
-- Used for counts while that profession's window is closed, since the static
-- lists in Init.lua may not include every reagent.
local function GetReagentCache()
    AlchemistsAnonymousDB = AlchemistsAnonymousDB or {}
    AlchemistsAnonymousDB.reagentCache = AlchemistsAnonymousDB.reagentCache or {}
    return AlchemistsAnonymousDB.reagentCache
end

local function CacheRecipeReagents(recipe, skillIndex, numReagents)
    if not recipe.key or not GetTradeSkillReagentItemLink then return end
    local list = {}
    for r = 1, numReagents do
        local _, _, reagentCount = GetTradeSkillReagentInfo(skillIndex, r)
        local link = GetTradeSkillReagentItemLink(skillIndex, r)
        local id = link and tonumber(link:match("item:(%d+)"))
        if not id or not reagentCount or reagentCount <= 0 then
            return -- item data not loaded yet; try again next refresh
        end
        list[r] = { id = id, count = reagentCount }
    end
    GetReagentCache()[recipe.key] = list
end

function NS.GetTransmuteCraftableCount(recipe)
    if not recipe then return 0 end
    local prof = recipe.profession or "Alchemy"

    if NS.IsProfessionOpen(prof) then
        local skillIndex = FindSkillIndexForRecipe(recipe)
        if skillIndex then
            local numReagents = GetTradeSkillNumReagents(skillIndex) or 0
            if numReagents > 0 then
                CacheRecipeReagents(recipe, skillIndex, numReagents)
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
        end
    end

    local reqList = (recipe.key and GetReagentCache()[recipe.key]) or recipe.reagents or {}
    if #reqList == 0 then return 0 end

    local minCrafts = nil
    for i = 1, #reqList do
        local req = reqList[i]
        local have = GetItemCount(req.id, false) or 0
        local possible = math.floor(have / (req.count or 1))
        if not minCrafts or possible < minCrafts then
            minCrafts = possible
        end
    end
    return minCrafts or 0
end

local pendingRecipe = nil
local pendingAttempts = 0
local pendingExpires = 0

local function ExecuteRecipeAtIndex(recipe, skillIndex)
    local actualName = select(1, GetTradeSkillInfo(skillIndex)) or recipe.spellName
    SelectTradeSkill(skillIndex)
    if TradeSkillFrame_SetSelection then
        TradeSkillFrame_SetSelection(skillIndex)
    end
    if GetTradeSkillSelectionIndex and GetTradeSkillSelectionIndex() ~= skillIndex then
        SelectTradeSkill(skillIndex)
    end
    DoTradeSkill(skillIndex, 1)
    NS.PrintVerbose(string.format("Crafting 1x %s [index %d]", actualName, skillIndex))
end

function NS.ProcessPendingRecipe()
    if not pendingRecipe then return end
    if GetTime() > pendingExpires then
        pendingRecipe = nil
        return
    end
    local recipe = pendingRecipe
    local prof = recipe.profession or "Alchemy"
    if not NS.IsProfessionOpen(prof) then
        pendingAttempts = pendingAttempts + 1
        if pendingAttempts > 8 then
            pendingRecipe = nil
        end
        return
    end

    local skillIndex = FindSkillIndexForRecipe(recipe)
    if not skillIndex then
        pendingAttempts = pendingAttempts + 1
        if pendingAttempts > 8 then
            pendingRecipe = nil
            NS.Print(recipe.spellName .. " not found in " .. prof .. ".")
        end
        return
    end

    pendingRecipe = nil
    pendingAttempts = 0
    -- DoTradeSkill only works during the click. If the window took too long
    -- to load (e.g. Skillet's scan), select the recipe and ask for a second click.
    if NS._inClick then
        ExecuteRecipeAtIndex(recipe, skillIndex)
    else
        SelectTradeSkill(skillIndex)
        if TradeSkillFrame_SetSelection then
            TradeSkillFrame_SetSelection(skillIndex)
        end
        NS.Print(recipe.spellName .. " selected. Click again to craft.")
    end
end

function NS.TriggerTransmute(recipe)
    if not recipe then return false end
    local prof = recipe.profession or "Alchemy"

    local onCD, rem = NS.GetRecipeCooldown(recipe)
    if onCD then
        NS.Print(recipe.spellName .. " is on cooldown (" .. NS.FormatCooldown(rem) .. " remaining).")
        return false
    end

    local count = NS.GetTransmuteCraftableCount(recipe)
    if count <= 0 then
        NS.Print("Missing reagents for " .. recipe.spellName .. ".")
        return false
    end

    if not NS.IsProfessionOpen(prof) then
        pendingRecipe = recipe
        pendingAttempts = 0
        pendingExpires = GetTime() + 5
        NS._inClick = true
        CastSpellByName(prof)
        NS._inClick = false
        return true
    end

    local skillIndex = FindSkillIndexForRecipe(recipe)
    if not skillIndex then
        NS.Print(recipe.spellName .. " not found in " .. prof .. ".")
        return false
    end

    ExecuteRecipeAtIndex(recipe, skillIndex)
    return true
end
