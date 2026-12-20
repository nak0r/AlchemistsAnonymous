local addonName, NS = ...

local qtFrame, qtTitleFS, qtCdFS, qtDivider, qtFooterFS
local qtButtons = {}
local shownOnceThisSession = false

local function ResolveRecipeIcon(recipe)
    if recipe.resultItemID then
        local _, _, _, _, _, _, _, _, _, infoTex = GetItemInfo(recipe.resultItemID)
        local itemTex = GetItemIcon(recipe.resultItemID)
        if itemTex then return itemTex end
        if infoTex then return infoTex end
    end
    if recipe.fallbackIcon then
        return recipe.fallbackIcon
    end
    if recipe.spellID then
        local _, _, spellTex = GetSpellInfo(recipe.spellID)
        if spellTex then return spellTex end
    end
    return "Interface\\Icons\\INV_Misc_Gem_01"
end

local function ApplyQuickTransmutePosition()
    if not qtFrame then return end
    local s = NS.GetSettings()
    local pos = s.quickTransmutePos or { point = "CENTER", relativePoint = "CENTER", x = 0, y = 140 }
    qtFrame:ClearAllPoints()
    qtFrame:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or "CENTER", pos.x or 0, pos.y or 140)
end

-- Which of the panel's professions this character has (Alchemy, Jewelcrafting)
local function PlayerProfessionFlags()
    local hasAlch = (NS.PlayerHasAlchemySkill and NS.PlayerHasAlchemySkill())
        or (NS.IsAlchemyOpen and NS.IsAlchemyOpen()) or false
    local hasJC = (NS.PlayerHasJewelcraftingSkill and NS.PlayerHasJewelcraftingSkill())
        or (NS.IsProfessionOpen and NS.IsProfessionOpen("Jewelcrafting"))
        or (NS.HasJewelcraftingBeenOpened and NS.HasJewelcraftingBeenOpened())
        or false
    -- Skill list not available yet: fall back to what the roster saved for this character
    if (GetNumSkillLines and GetNumSkillLines() or 0) == 0 and NS.GetCharInfo then
        local info = NS.GetCharInfo(UnitName("player") or "")
        if info then
            hasAlch = hasAlch or info.hasAlchemy or false
            hasJC = hasJC or info.hasJewelcrafting or false
        end
    end
    return hasAlch, hasJC
end

local function FindIcyPrismRecipe()
    for i = 1, #NS.TRANSMUTES do
        if NS.TRANSMUTES[i].key == "icyprism" then
            return NS.TRANSMUTES[i]
        end
    end
    return nil
end

-- Startup popup gate (PLAYER_READY). Each option is off by default.
local function ShouldShowOnStartup(s)
    local hasAlch, hasJC = PlayerProfessionFlags()

    if s.quickTransmuteOnlyIfProfession and not (hasAlch or hasJC) then
        return false
    end

    if s.quickTransmuteOnlyIfReady then
        if NS.SyncCurrentCharacterCooldowns then
            NS.SyncCurrentCharacterCooldowns()
        end
        -- With no Alchemy or Jewelcrafting there is no cooldown to be ready
        if not (hasAlch or hasJC) then
            return false
        end
        if hasAlch and NS.GetSharedTransmuteCooldown() then
            return false
        end
        local ipRecipe = FindIcyPrismRecipe()
        if hasJC and ipRecipe and NS.GetRecipeCooldown(ipRecipe) then
            return false
        end
    end

    return true
end

local function RefreshQuickTransmute()
    if not qtFrame or not qtFrame:IsShown() then return end
    if NS.SyncCurrentCharacterCooldowns then
        NS.SyncCurrentCharacterCooldowns()
    end
    local t = NS.GetActiveTheme()

    if qtTitleFS then
        qtTitleFS:SetText("|cff" .. t.headerGold .. "QUICK TRANSMUTE|r")
    end
    if qtDivider then
        qtDivider:SetTexture(t.borderColor[1], t.borderColor[2], t.borderColor[3], 0.90)
    end

    local hasAlch, hasJC = PlayerProfessionFlags()
    local txOnCD, txRem = NS.GetSharedTransmuteCooldown()
    if not hasAlch then
        txOnCD, txRem = false, 0
    end

    local ipRecipe = FindIcyPrismRecipe()
    local ipOnCD, ipRem = false, 0
    if hasJC and ipRecipe then
        ipOnCD, ipRem = NS.GetRecipeCooldown(ipRecipe)
    end

    if qtCdFS then
        local alchIcon = "|TInterface\\Icons\\Trade_Alchemy:18:18:0:0|t"
        local jcIcon = "|TInterface\\Icons\\INV_Misc_Gem_01:18:18:0:0|t"

        local txPart
        if not hasAlch then
            txPart = alchIcon .. " |cff70737aN/A|r"
        elseif txOnCD then
            txPart = alchIcon .. " |cffe56666" .. NS.FormatCooldown(txRem) .. "|r"
        else
            txPart = alchIcon .. " |cff6bd184Ready|r"
        end

        local ipPart
        if not hasJC then
            ipPart = jcIcon .. " |cff70737aN/A|r"
        elseif ipOnCD then
            ipPart = jcIcon .. " |cffe56666" .. NS.FormatCooldown(ipRem) .. "|r"
        else
            ipPart = jcIcon .. " |cff6bd184Ready|r"
        end
        qtCdFS:SetText(txPart .. " |cff8e939e•|r " .. ipPart)
    end

    for i = 1, #qtButtons do
        local b = qtButtons[i]
        local recipe = b.recipe
        if recipe.resultItemID and GetItemInfo then
            GetItemInfo(recipe.resultItemID)
        end
        b:SetIcon(ResolveRecipeIcon(recipe))

        local recipeOnCD = NS.GetRecipeCooldown(recipe)
        local count = NS.GetTransmuteCraftableCount(recipe)
        local canCraft = (not recipeOnCD) and count > 0

        if not canCraft then
            b._customFill = { 0.09, 0.10, 0.12, 0.85 }
            b._customHoverFill = { 0.09, 0.10, 0.12, 0.85 }
            b._customBorder = { 0.24, 0.26, 0.30, 0.65 }
            b._gradFrom = nil
            b._gradTo = nil
        elseif recipe.category == "Gem" or recipe.category == "Jewelcrafting" then
            b._customFill = recipe.btnFill or t.pillGem
            b._customHoverFill = recipe.btnHover or t.btnNormalHi
            b._customBorder = recipe.btnBorder or t.pillGemBdr
            b._gradFrom = nil
            b._gradTo = nil
        else
            b._customFill = { 0.08, 0.09, 0.11, 0.94 }
            b._customBorder = recipe.btnBorder or t.pillEtBdr
            b._gradFrom = recipe.gradFrom
            b._gradTo = recipe.gradTo
        end
        b:RefreshTheme()

        local countColor = canCraft and "|cff8cf0a4" or "|cff70737a"
        b:SetText(string.format("%s %s(%d)|r", recipe.shortLabel, countColor, count))
        if canCraft then
            b:Enable()
        else
            b:Disable()
        end
    end
end

local function BuildQuickTransmuteFrame()
    if qtFrame then return qtFrame end

    local t = NS.GetActiveTheme()
    -- Compact 3x3 grid for all 9 AA craft buttons (6 Epic Gems + 2 Eternals + Icy Prism)
    local f = CreateFrame("Frame", "AlchemistsAnonymousQuickTransmuteFrame", UIParent)
    f:SetSize(438, 152)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("DIALOG")
    NS.RegisterWindow(f)
    NS.ApplyThemedSurface(f, "window", t.bgColor, t.accentColor)
    f:Hide()

    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            self:StartMoving()
        end
    end)
    f:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, xOfs, yOfs = self:GetPoint()
        NS.GetSettings().quickTransmutePos = {
            point = point,
            relativePoint = relPoint,
            x = xOfs,
            y = yOfs,
        }
    end)



    local closeBtn = NS.CreateWoWButton(f, 18, 18, "x", false)
    closeBtn:SetPoint("TOPRIGHT", -8, -7)
    closeBtn._customFill = { 0, 0, 0, 0 }
    closeBtn._customBorder = { 0, 0, 0, 0 }
    closeBtn:RefreshTheme()
    closeBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    local openMainBtn = NS.CreateWoWButton(f, 52, 18, "Full UI", false)
    openMainBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    openMainBtn:SetScript("OnClick", function()
        f:Hide()
        NS.FireCallback("SET_MAIN_FRAME_SHOWN", true)
    end)

    local function ShowProfessionCooldownTooltip(owner, titleText, emptyText, entries)
        if not owner then return end
        GameTooltip:SetOwner(owner, "ANCHOR_TOP")
        if not entries or #entries == 0 then
            GameTooltip:AddLine(emptyText, 0.65, 0.68, 0.74)
        else
            local anyUnverified = false
            for i = 1, #entries do
                local e = entries[i]
                local cHex = (e.classFile and NS.CLASS_COLORS and NS.CLASS_COLORS[e.classFile]) or "E6E8ED"
                local statusStr = NS.FormatCooldownStatus(e.onCD, e.rem, e.unverified)
                GameTooltip:AddDoubleLine(string.format("|cff%s%s|r", cHex, e.name), statusStr, 0.85, 0.88, 0.92, 0.85, 0.88, 0.92)
                anyUnverified = anyUnverified or e.unverified
            end
            if anyUnverified then
                GameTooltip:AddLine(NS.READY_UNVERIFIED_TIP, 0.56, 0.58, 0.62, true)
            end
        end
        GameTooltip:Show()
    end

    -- Left title: sized cleanly so ElvUI font scaling never clips "QUICK TRANSMUTE"
    qtTitleFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qtTitleFS:SetPoint("TOPLEFT", 10, -10)
    qtTitleFS:SetJustifyH("LEFT")
    qtTitleFS:SetWordWrap(false)
    qtTitleFS:SetText("|cff" .. t.headerGold .. "QUICK TRANSMUTE|r")

    -- Right-to-left header cluster:
    -- [Tx: 18h 46m] • [IP: 18h 46m]  [Full UI] [x]
    -- FontStrings own their natural text width on `f` so neither ElvUI scaling nor button boxes clip to `...`.
    local qtIpFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qtIpFS:SetPoint("RIGHT", openMainBtn, "LEFT", -8, 0)
    qtIpFS:SetJustifyH("RIGHT")

    local qtIpHoverBtn = CreateFrame("Button", nil, f)
    qtIpHoverBtn:SetAllPoints(qtIpFS)
    qtIpHoverBtn:EnableMouse(true)
    qtIpHoverBtn:SetScript("OnEnter", function(self)
        local acctCD = NS.GetAccountCooldownSummary and NS.GetAccountCooldownSummary()
        ShowProfessionCooldownTooltip(self, "Jewelcrafters — Icy Prism", "  No tracked Jewelcrafters yet.", acctCD and acctCD.ipAlts)
    end)
    qtIpHoverBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local qtSepFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qtSepFS:SetPoint("RIGHT", qtIpFS, "LEFT", -4, 0)
    qtSepFS:SetText("|cff8e939e•|r")

    local qtTxFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qtTxFS:SetPoint("RIGHT", qtSepFS, "LEFT", -4, 0)
    qtTxFS:SetJustifyH("RIGHT")

    local qtTxHoverBtn = CreateFrame("Button", nil, f)
    qtTxHoverBtn:SetAllPoints(qtTxFS)
    qtTxHoverBtn:EnableMouse(true)
    qtTxHoverBtn:SetScript("OnEnter", function(self)
        local acctCD = NS.GetAccountCooldownSummary and NS.GetAccountCooldownSummary()
        ShowProfessionCooldownTooltip(self, "Alchemists — Transmutes", "  No tracked Alchemists yet.", acctCD and acctCD.txAlts)
    end)
    qtTxHoverBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    qtCdFS = {
        SetText = function(_, txt)
            local txPart, ipPart = tostring(txt or ""):match("^(.-)%s+|cff8e939e•|r%s+(.-)$")
            if not txPart then
                txPart, ipPart = tostring(txt or ""):match("^(.-)%s+•%s+(.-)$")
            end
            if txPart and ipPart then
                qtTxFS:SetText(txPart)
                qtIpFS:SetText(ipPart)
                qtSepFS:Show()
            else
                qtTxFS:SetText(txt or "")
                qtIpFS:SetText("")
                qtSepFS:Hide()
            end
        end,
    }

    qtDivider = f:CreateTexture(nil, "ARTWORK")
    qtDivider:SetTexture(t.borderColor[1], t.borderColor[2], t.borderColor[3], 0.90)
    qtDivider:SetSize(418, 1)
    qtDivider:SetPoint("TOPLEFT", 10, -28)

    -- 3 columns x 3 rows covering all 9 recipes in NS.TRANSMUTES
    local cols = 3
    local btnW = 136
    local btnH = 24
    local gapX = 5
    local gapY = 4
    local startX = 10
    local startY = -35

    wipe(qtButtons)
    for idx = 1, #NS.TRANSMUTES do
        local recipe = NS.TRANSMUTES[idx]
        local prof = recipe.profession or "Alchemy"
        local col = (idx - 1) % cols
        local row = math.floor((idx - 1) / cols)
        local x = startX + col * (btnW + gapX)
        local y = startY - row * (btnH + gapY)

        local btn = NS.CreateWoWButton(f, btnW, btnH, recipe.shortLabel, false)
        btn:SetPoint("TOPLEFT", x, y)
        btn.recipe = recipe
        btn:SetScript("OnClick", function(self)
            NS.TriggerTransmute(self.recipe)
            RefreshQuickTransmute()
        end)
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.recipe.spellName, 0.92, 0.84, 0.52)
            local onCD, rem = NS.GetRecipeCooldown(self.recipe)
            if onCD then
                GameTooltip:AddLine("Cooldown: " .. NS.FormatCooldown(rem) .. " remaining", 0.90, 0.40, 0.40)
            elseif NS.IsProfessionOpen and NS.IsProfessionOpen(prof) then
                GameTooltip:AddLine("Click to craft 1", 0.42, 0.85, 0.52)
            else
                GameTooltip:AddLine("Click to open " .. prof .. " and craft 1", 0.78, 0.80, 0.85)
            end
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        table.insert(qtButtons, btn)
    end

    qtFooterFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qtFooterFS:SetPoint("BOTTOMLEFT", 12, 9)
    qtFooterFS:SetText("|cff8e939eShows 1x on login (toggle in Settings)  •  /aa quick|r")

    qtFrame = f
    return f
end

function NS.ShowQuickTransmute()
    local f = BuildQuickTransmuteFrame()
    ApplyQuickTransmutePosition()
    f:Show()
    NS.PlaceWindowClear(f)
    RefreshQuickTransmute()
end

function NS.ToggleQuickTransmute()
    local f = BuildQuickTransmuteFrame()
    if f:IsShown() then
        f:Hide()
    else
        ApplyQuickTransmutePosition()
        f:Show()
        NS.PlaceWindowClear(f)
        RefreshQuickTransmute()
    end
end

-- Show once per login session (PLAYER_LOGIN fires once on login, not on /reload)
-- Skill lines and spell cooldowns aren't loaded at PLAYER_LOGIN, so the profession/cooldown
-- filters would see "no professions". Wait until the world has loaded, plus a short delay.
local STARTUP_DELAY = 3
local startupFrame = CreateFrame("Frame")
local startupElapsed = 0
local startupArmed = false

local function RunStartupShow()
    if shownOnceThisSession then return end
    shownOnceThisSession = true
    local s = NS.GetSettings()
    if s.showQuickTransmuteOnLogin and ShouldShowOnStartup(s) then
        NS.ShowQuickTransmute()
    end
end

startupFrame:SetScript("OnUpdate", function(self, elapsed)
    if not startupArmed then return end
    startupElapsed = startupElapsed + elapsed
    if startupElapsed >= STARTUP_DELAY then
        startupArmed = false
        self:SetScript("OnUpdate", nil)
        RunStartupShow()
    end
end)

NS.RegisterCallback("PLAYER_READY", function()
    if shownOnceThisSession then return end
    local s = NS.GetSettings()
    if not (s.quickTransmuteOnlyIfProfession or s.quickTransmuteOnlyIfReady) then
        RunStartupShow() -- no filters: show immediately, as before
        return
    end
    startupElapsed = 0
    startupArmed = true
end)

NS.RegisterCallback("TOGGLE_QUICK_TRANSMUTE", function()
    NS.ToggleQuickTransmute()
end)

NS.RegisterCallback("TRADESKILL_CHANGED", function()
    RefreshQuickTransmute()
end)

NS.RegisterCallback("BAGS_CHANGED", function()
    RefreshQuickTransmute()
end)

NS.RegisterCallback("COOLDOWNS_UPDATED", function()
    RefreshQuickTransmute()
end)

NS.RegisterCallback("THEME_CHANGED", function()
    if not qtFrame then return end
    local t = NS.GetActiveTheme()
    NS.ApplyThemedSurface(qtFrame, "window", t.bgColor, t.accentColor)
    RefreshQuickTransmute()
end)
