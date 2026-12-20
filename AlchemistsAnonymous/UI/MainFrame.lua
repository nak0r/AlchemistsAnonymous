local addonName, NS = ...

local mainFrame, headerDivider, activeTabUnderline
local tabPanels = {}
local tabButtons = {}
local transmuteButtons = {}
local dispatchListRows = {}
local dispatchListOffset = 0
local rosterRows = {}
local rosterOffset = 0
local stepBadges = {}

local cdLabel, rosterBoxScrollLabel, stockWarnFrame
local txHistory -- transmute history box under the cooldown labels
local stackValueText, stackDecBtn, stackIncBtn
local addEditBox, clearOverridesBtn, selectAllCheck
local addSelectedQueueBtn
local step3Report -- shared Step 3 report (UI/QueueReport.lua)
local itemPickerMenu, itemPickerRows, itemPickerTargetAltIndex, itemPickerOffset = nil, {}, nil, 0
local currentTabKey = "batch"

local DISPATCH_VISIBLE_ROWS = 7
local ROSTER_VISIBLE_ROWS = 7
local SB_WIDTH = 6
local dispatchScrollBar, rosterScrollBar

local function UpdateTabStyles()
    local t = NS.GetActiveTheme()
    if headerDivider then
        headerDivider:SetTexture(t.borderColor[1], t.borderColor[2], t.borderColor[3], 0.9)
    end
    for k, btn in pairs(tabButtons) do
        btn._customFill = { 0, 0, 0, 0 }
        btn._customHoverFill = { t.btnNormal[1], t.btnNormal[2], t.btnNormal[3], 0.55 }
        btn._customBorder = { 0, 0, 0, 0 }
        btn:RefreshTheme()
        if k == currentTabKey then
            btn.label:SetTextColor(t.accentColor[1], t.accentColor[2], t.accentColor[3])
            if activeTabUnderline then
                activeTabUnderline:ClearAllPoints()
                activeTabUnderline:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 4, -5)
                activeTabUnderline:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -4, -5)
                activeTabUnderline:SetTexture(t.accentColor[1], t.accentColor[2], t.accentColor[3], 1)
                activeTabUnderline:Show()
            end
        else
            btn.label:SetTextColor(0.56, 0.59, 0.65)
        end
    end
    for i = 1, #stepBadges do
        local badge = stepBadges[i]
        NS.ApplyThemedSurface(badge, "custom", t.btnPrimary, t.accentColor)
        badge.numFS:SetText("|cff" .. t.headerGold .. tostring(i) .. "|r")
    end
end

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

local function AddAccountCooldownTooltip(owner, labelTitle, entries, emptyMsg)
    if not owner then return end
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    if not entries or #entries == 0 then
        GameTooltip:AddLine(emptyMsg or "No tracked alts on this account yet.", 0.65, 0.68, 0.74)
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

-- Shrink a transmute label's font (up to 3pt) until it fits in avail; clip as
-- a last resort. Always starts from the live button font, so a UI that swaps
-- fonts (e.g. ElvUI) is picked up. Returns the final text width.
local function FitTxLabel(b, avail)
    local path, size, flags = GameFontHighlightSmall:GetFont()
    if path and size then
        b.label:SetFont(path, size, flags)
    end
    local textW = math.ceil(b.label:GetStringWidth())
    b._txTight = textW > avail
    if path and size then
        local s, minS = size, math.max(8, size - 3)
        while textW > avail and s > minS do
            s = s - 0.5
            b.label:SetFont(path, s, flags)
            textW = math.ceil(b.label:GetStringWidth())
        end
    end
    if textW > avail then
        b.label:SetWidth(avail)
        textW = avail
    end
    return textW
end

-- Center icon + text on a transmute button. Eternal buttons keep their source
-- icon on the left edge and created icon on the right, with the text centered.
local function LayoutTransmuteButton(b)
    b.label:ClearAllPoints()
    b.label:SetJustifyH("CENTER")
    b.label:SetWordWrap(false)
    b.label:SetWidth(0)
    if b.rightIcon then
        -- Keep the text between the two edge icons
        FitTxLabel(b, b:GetWidth() - 2 * (6 + 14 + 4))
        b.label:SetPoint("CENTER", 0, 0)
    else
        -- Never let the text run past the right border
        local textW = FitTxLabel(b, b:GetWidth() - (6 + 14 + 3 + 6))
        local x = math.max(6, math.floor((b:GetWidth() - (14 + 3 + textW)) / 2))
        b.icon:ClearAllPoints()
        b.icon:SetPoint("LEFT", x, 0)
        b.label:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
    end
end

-- ---- transmute grid layout ----------------------------------------------------
-- Gem, Eternal and JC buttons share a column grid; the history box takes the
-- space to its right. Sizes are measured from the live fonts and redone when
-- they change, so the layout fits both the stock UI and UIs like ElvUI that
-- replace fonts after this frame is built. The 34px gap leaves room for "JC:".
local TX_COL_GAP, TX_COL_X0, TX_BOX_W = 34, 68, 832
local TX_HIST_MIN_W = 190 -- room for the history box's three count columns (eternal cells carry a source icon + arrow)
local TX_BTN_MAX_W = math.floor((TX_BOX_W - 12 - TX_HIST_MIN_W - 10 + TX_COL_GAP - TX_COL_X0) / 3) - TX_COL_GAP
local txGrid = { slots = {} } -- box, probe, slots = { {btn, col, y} }, jcLbl, jcCol, hist, fontKey

local function TxColX(w, col) return TX_COL_X0 + col * (w + TX_COL_GAP) end

-- Widest label with a 3-digit count, plus icon and padding. Labels that still
-- don't fit under the cap get a smaller font in FitTxLabel.
local function MeasureTxButtonWidth()
    local probe = txGrid.probe
    local path, size, flags = GameFontHighlightSmall:GetFont()
    if path and size then probe:SetFont(path, size, flags) end
    probe:Show()
    local need = 0
    for i = 1, #NS.TRANSMUTES do
        local r = NS.TRANSMUTES[i]
        local isEt = r.category == "Eternal"
        local label = isEt and r.shortLabel:gsub("%s*%->%s*", " > ") or r.shortLabel
        probe:SetText(label .. " (999)")
        local textW = math.ceil(probe:GetStringWidth())
        -- Eternal: icon at each edge (6 + 14 + 6 clearance), text centered.
        -- Others: 8 + icon 14 + 3 + text + 8.
        local w = isEt and (textW + 2 * (6 + 14 + 6)) or (textW + 33)
        if w > need then need = w end
    end
    probe:Hide()
    return math.max(60, math.min(TX_BTN_MAX_W, need))
end

-- Spread the history box's 3 count columns over its width; each cell gets its
-- full column (the last one up to the box's inner edge) so counts never overlap.
local function LayoutTxHistoryCells(hist, histW)
    local cellStep = math.max(54, math.floor((histW - 16) / 3))
    local cellW = math.max(52, math.min(cellStep - 4, histW - 16 - 2 * cellStep))
    for i = 1, #hist.cells do
        local cell = hist.cells[i]
        local col = (i - 1) % 3
        local row = math.floor((i - 1) / 3)
        cell:SetSize(cellW, 18)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", 8 + col * cellStep, -35 - row * 19)
        if cell.arrowFS then
            cell.iconSpan = 12 + 1 + math.ceil(cell.arrowFS:GetStringWidth()) + 1 + 12
        else
            cell.iconSpan = 14
        end
        -- Count is not given a fixed width: a width limit is what makes WoW cut
        -- text to "..", and the measured budget is wrong under ElvUI's scaling.
        -- countMax is kept only as the threshold for the compact "12.3k" form.
        cell.countMax = math.max(20, cellW - cell.iconSpan - 4)
    end
end

local function LayoutTxGrid()
    if not txGrid.box or not txGrid.hist then return end
    local p1, s1, f1 = GameFontHighlightSmall:GetFont()
    local p2, s2, f2 = GameFontNormalSmall:GetFont()
    -- UI scale is part of the key: ElvUI's pixel-perfect scaling changes it after
    -- this frame is built, and text widths measured at the old scale go stale.
    local scale = UIParent:GetScale() or 1
    local key = table.concat({ tostring(p1), tostring(s1), tostring(f1), tostring(p2), tostring(s2), tostring(f2), string.format("%.3f", scale) }, "|")
    if key == txGrid.fontKey then return end
    txGrid.fontKey = key

    local w = MeasureTxButtonWidth()
    for _, slot in ipairs(txGrid.slots) do
        slot.btn:SetWidth(w)
        slot.btn:ClearAllPoints()
        slot.btn:SetPoint("TOPLEFT", TxColX(w, slot.col), slot.y)
    end
    if txGrid.jcLbl then
        txGrid.jcLbl:ClearAllPoints()
        txGrid.jcLbl:SetPoint("TOPRIGHT", txGrid.box, "TOPLEFT", TxColX(w, txGrid.jcCol) - 6, -107)
    end
    local hist = txGrid.hist
    local histLeft = TxColX(w, 3) - TX_COL_GAP + 10
    hist:ClearAllPoints()
    hist:SetPoint("TOPLEFT", histLeft, -29)
    hist:SetPoint("BOTTOMRIGHT", txGrid.box, "BOTTOMRIGHT", -12, 15)
    LayoutTxHistoryCells(hist, TX_BOX_W - 12 - histLeft)
end

-- "Dec 1, 2026"
local function FormatDay(ts)
    return date("%b ", ts) .. tonumber(date("%d", ts)) .. date(", %Y", ts)
end


local function RefreshTxHistory()
    if not txHistory or not mainFrame or not mainFrame:IsShown() then return end
    if not NS.GetTransmuteTotals then return end
    local t = NS.GetActiveTheme()
    local totals = NS.GetTransmuteTotals()
    txHistory.titleFS:SetText("|cff" .. t.headerGold .. "TRANSMUTE HISTORY|r")
    local since = totals.since and ("Since " .. FormatDay(totals.since)) or "Not started"
    txHistory.sinceFS:SetText("|cff9aa0ab" .. since .. "|r")
    for i = 1, #txHistory.cells do
        local cell = txHistory.cells[i]
        local n = totals.counts[cell.recipe.key] or 0
        cell.icon:SetTexture(ResolveRecipeIcon(cell.recipe))
        cell.icon:SetAlpha(n > 0 and 1 or 0.4)
        if cell.srcIcon then
            local rg = cell.recipe.reagents and cell.recipe.reagents[1]
            cell.srcIcon:SetTexture(rg and GetItemIcon(rg.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            cell.srcIcon:SetAlpha(n > 0 and 1 or 0.4)
        end
        cell.countFS:SetText(n > 0 and ("|cfff2d47a" .. n .. "|r") or "|cff6b717c0|r")
        -- Too wide for the cell: fall back to a compact count (full count in the tooltip)
        if n >= 1000 and cell.countFS:GetStringWidth() > cell.countMax then
            local s = string.format("%.1fk", n / 1000):gsub("%.0k", "k")
            cell.countFS:SetText("|cfff2d47a" .. s .. "|r")
            if cell.countFS:GetStringWidth() > cell.countMax then
                cell.countFS:SetText("|cfff2d47a" .. math.floor(n / 1000) .. "k|r")
            end
        end
    end
end

local function ShowTxHistoryTooltip(self)
    local totals = NS.GetTransmuteTotals and NS.GetTransmuteTotals()
    if not totals then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("Transmute History", 0.92, 0.84, 0.52)
    if totals.since then
        local days = math.floor((time() - totals.since) / 86400)
        GameTooltip:AddLine(string.format("Since %s (%d day%s)", FormatDay(totals.since), days, days == 1 and "" or "s"), 0.60, 0.63, 0.67)
    end
    local list = {}
    for i = 1, #NS.TRANSMUTES do
        local r = NS.TRANSMUTES[i]
        local n = totals.counts[r.key] or 0
        if n > 0 then table.insert(list, { r = r, n = n, i = i }) end
    end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.i < b.i
    end)
    if #list == 0 then
        GameTooltip:AddLine("Nothing made yet.", 0.78, 0.80, 0.85)
    end
    for _, e in ipairs(list) do
        local label = e.r.shortLabel:gsub("%->", ">")
        local procs = e.r.key ~= "icyprism" and math.max(0, e.n - (totals.crafts[e.r.key] or e.n)) or 0
        local right = procs > 0 and string.format("%d |cff6bd184(+%d)|r", e.n, procs) or tostring(e.n)
        GameTooltip:AddDoubleLine(label, right, 0.90, 0.91, 0.93, 0.95, 0.83, 0.48)
    end
    GameTooltip:AddLine("Gems and Eternals count items made, procs in green; Icy Prism counts crafts. All your characters plus synced alts.", 0.60, 0.63, 0.67, true)
    GameTooltip:AddLine("Proc rates: History Log > Procs. Reset in Settings.", 0.60, 0.63, 0.67)
    GameTooltip:Show()
end

local function RefreshTransmutes()
    if not mainFrame or not mainFrame:IsShown() then return end
    LayoutTxGrid()
    RefreshTxHistory()
    if NS.SyncCurrentCharacterCooldowns then
        NS.SyncCurrentCharacterCooldowns()
    end
    local t = NS.GetActiveTheme()
    local hasAlch = (NS.PlayerHasAlchemySkill and NS.PlayerHasAlchemySkill())
        or (NS.IsAlchemyOpen and NS.IsAlchemyOpen()) or false
    local onCD, rem = NS.GetSharedTransmuteCooldown()
    if not hasAlch then
        onCD, rem = false, 0
    end

    local hasJC = (NS.PlayerHasJewelcraftingSkill and NS.PlayerHasJewelcraftingSkill())
        or (NS.IsProfessionOpen and NS.IsProfessionOpen("Jewelcrafting"))
        or (NS.HasJewelcraftingBeenOpened and NS.HasJewelcraftingBeenOpened())
        or false

    local ipRecipe = nil
    for i = 1, #NS.TRANSMUTES do
        if NS.TRANSMUTES[i].key == "icyprism" then
            ipRecipe = NS.TRANSMUTES[i]
            break
        end
    end
    local ipOnCD, ipRem = false, 0
    if hasJC and ipRecipe then
        ipOnCD, ipRem = NS.GetRecipeCooldown(ipRecipe)
    end

    local alchIcon = "|TInterface\\Icons\\Trade_Alchemy:18:18:0:0|t"
    local jcIcon = "|TInterface\\Icons\\INV_Misc_Gem_01:18:18:0:0|t"

    if cdLabel then
        if not hasAlch then
            cdLabel:SetText(alchIcon .. " |cff70737aCD: N/A|r")
        elseif onCD then
            cdLabel:SetText(alchIcon .. " |cffe56666CD: " .. NS.FormatCooldown(rem) .. "|r")
        else
            cdLabel:SetText(alchIcon .. " |cff6bd184CD: Ready|r")
        end
    end

    if ipCdLabel then
        if not hasJC then
            ipCdLabel:SetText(jcIcon .. " |cff70737aCD: N/A|r")
        elseif ipOnCD then
            ipCdLabel:SetText(jcIcon .. " |cffe56666CD: " .. NS.FormatCooldown(ipRem) .. "|r")
        else
            ipCdLabel:SetText(jcIcon .. " |cff6bd184CD: Ready|r")
        end
    end

    for i = 1, #transmuteButtons do
        local b = transmuteButtons[i]
        local recipe = b.recipe
        if recipe.resultItemID and GetItemInfo then
            GetItemInfo(recipe.resultItemID)
        end
        if b.rightIcon then
            local src = recipe.reagents and recipe.reagents[1] and recipe.reagents[1].id
            b:SetIcon((src and GetItemIcon(src)) or "Interface\\Icons\\INV_Misc_QuestionMark")
            b.rightIcon:SetTexture(ResolveRecipeIcon(recipe))
        else
            b:SetIcon(ResolveRecipeIcon(recipe))
        end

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
        -- Set enabled state before RefreshTheme, which styles the fill, border
        -- and label from IsEnabled(); otherwise they lag one refresh behind.
        if canCraft then
            b:Enable()
        else
            b:Disable()
        end
        b:RefreshTheme()

        local countColor = canCraft and "|cff8cf0a4" or "|cff70737a"
        local label = b.rightIcon and recipe.shortLabel:gsub("%s*%->%s*", " > ") or recipe.shortLabel
        b:SetText(string.format("%s %s(%d)|r", label, countColor, count))
        LayoutTransmuteButton(b)
        -- Label didn't fit a button below full width: the font likely changed or
        -- wasn't loaded when measured, so measure again on the next refresh.
        if b._txTight and b:GetWidth() < TX_BTN_MAX_W then
            txGrid.fontKey = nil
        end
    end
end

local ToggleItemPickerMenu
local RefreshAllBatchViews

local function RefreshDispatchStep()
    if not mainFrame or not mainFrame:IsShown() then return end
    local t = NS.GetActiveTheme()
    local settings = NS.GetSettings()
    local defaultItemID = settings.dispatchItemID or NS.SCARLET_RUBY_ID
    local defaultStack = tonumber(settings.stackSize) or 5

    local items = NS.GetAvailableDispatchItems()
    local maxOffset = math.max(0, #items - DISPATCH_VISIBLE_ROWS)
    if dispatchListOffset > maxOffset then dispatchListOffset = maxOffset end
    if dispatchListOffset < 0 then dispatchListOffset = 0 end

    for i = 1, DISPATCH_VISIBLE_ROWS do
        local row = dispatchListRows[i]
        local item = items[i + dispatchListOffset]
        if item then
            row:Show()
            local isSelected = (item.id == defaultItemID)
            if isSelected then
                NS.ApplyThemedSurface(row, "custom", t.btnPrimary, t.accentColor)
            else
                NS.ApplyThemedSurface(row, "row")
            end
            row.icon:SetTexture(item.icon or GetItemIcon(item.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            local qHex = NS.QUALITY_COLORS[item.quality or 1] or "FFFFFF"
            row.nameFS:SetText("|cff" .. qHex .. item.name .. "|r")
            local cntCol = item.count > 0 and "|cff8cf0a4" or "|cff70737a"
            row.cntFS:SetText(string.format("%s(%d)|r", cntCol, item.count))

            row:SetScript("OnClick", function()
                if not NS.SelectDispatchItemFromCursor() then
                    NS.SelectDispatchItem(item.id)
                end
                RefreshAllBatchViews()
            end)
            row:SetScript("OnReceiveDrag", function()
                if NS.SelectDispatchItemFromCursor() then RefreshAllBatchViews() end
            end)
            row:SetScript("OnEnter", function(self)
                local curT = NS.GetActiveTheme()
                self:SetFlatBorderColor(curT.accentColor[1], curT.accentColor[2], curT.accentColor[3], 1.0)
                if not isSelected then
                    self:SetSurfaceFill(curT.btnNormalHi[1], curT.btnNormalHi[2], curT.btnNormalHi[3], 0.96)
                end
            end)
            row:SetScript("OnLeave", function(self)
                local curT = NS.GetActiveTheme()
                if item.id == (NS.GetSettings().dispatchItemID or NS.SCARLET_RUBY_ID) then
                    self:SetSurfaceFill(curT.btnPrimary[1], curT.btnPrimary[2], curT.btnPrimary[3], curT.btnPrimary[4] or 0.95)
                    self:SetFlatBorderColor(curT.accentColor[1], curT.accentColor[2], curT.accentColor[3], 0.95)
                else
                    self:SetSurfaceFill(curT.rowColor[1], curT.rowColor[2], curT.rowColor[3], 0.85)
                    self:SetFlatBorderColor(curT.subBorder[1], curT.subBorder[2], curT.subBorder[3], 0.70)
                end
            end)
        else
            row:Hide()
        end
    end

    if dispatchScrollBar then
        dispatchScrollBar:SetScrollState(dispatchListOffset, maxOffset, DISPATCH_VISIBLE_ROWS, #items)
    end

    if stackValueText then
        stackValueText:SetText(tostring(defaultStack))
    end
end

local function RefreshRosterStep()
    if not mainFrame or not mainFrame:IsShown() then return end
    local t = NS.GetActiveTheme()
    local node = NS.GetRealmData()
    local settings = NS.GetSettings()

    local defaultItemID = settings.dispatchItemID or NS.SCARLET_RUBY_ID
    local defaultStack = tonumber(settings.stackSize) or 5

    local orderedView = NS.GetOrderedRosterView and NS.GetOrderedRosterView() or {}
    local totalRoster = #orderedView
    local maxOffset = math.max(0, totalRoster - ROSTER_VISIBLE_ROWS)
    if rosterOffset > maxOffset then rosterOffset = maxOffset end
    if rosterOffset < 0 then rosterOffset = 0 end

    for i = 1, ROSTER_VISIBLE_ROWS do
        local row = rosterRows[i]
        local viewItem = orderedView[i + rosterOffset]
        local rosterIdx = viewItem and viewItem.rosterIndex
        local entry = viewItem and viewItem.entry
        if entry and rosterIdx then
            row:Show()
            row.check:SetChecked(entry.enabled and true or false)
            local charInfo = NS.GetCharInfo(entry.name)
            local classHex = (charInfo and charInfo.classFile and NS.CLASS_COLORS[charInfo.classFile]) or "D8DCE3"
            local nameColor = entry.enabled and ("|cff" .. classHex) or "|cff646873"
            row.nameFS:SetText(nameColor .. entry.name .. "|r")

            -- Per-alt item & stack badge
            local itemOverride = NS.GetAltItemOverride(entry)
            local effItemID = itemOverride or defaultItemID
            local effStack = tonumber(entry.stackSize) or defaultStack
            local effCat = NS.GetCatalogEntry(effItemID)
            local effIcon = GetItemIcon(effItemID) or effCat.icon or "Interface\\Icons\\INV_Misc_Gem_Ruby_02"
            local isCustom = (itemOverride ~= nil or entry.stackSize ~= nil)

            row.itemBtn.icon:SetTexture(effIcon)
            if not NS.ALLOW_ALT_ITEM_OVERRIDE then
                -- Step 2 mirrors the Step 1 item; only the stack size is per-alt.
                local qHex = NS.QUALITY_COLORS[effCat.quality or 1] or "FFFFFF"
                local stackHex = (entry.stackSize ~= nil) and "8cf0a4" or "8e939e"
                row.itemBtn.text:SetText(string.format("|cff%s%s|r |cff%sx%d|r", qHex, effCat.name, stackHex, effStack))
                if isCustom then
                    row.itemBtn:SetFlatBorderColor(t.accentColor[1], t.accentColor[2], t.accentColor[3], 0.85)
                else
                    row.itemBtn:SetFlatBorderColor(t.subBorder[1], t.subBorder[2], t.subBorder[3], 0.70)
                end
            elseif isCustom then
                local qHex = NS.QUALITY_COLORS[effCat.quality or 1] or "FFFFFF"
                row.itemBtn.text:SetText(string.format("|cff%s%s|r |cff8cf0a4x%d|r", qHex, effCat.name, effStack))
                row.itemBtn:SetFlatBorderColor(t.accentColor[1], t.accentColor[2], t.accentColor[3], 0.85)
            else
                row.itemBtn.text:SetText(string.format("|cff8e939eDefault x%d|r", effStack))
                row.itemBtn:SetFlatBorderColor(t.subBorder[1], t.subBorder[2], t.subBorder[3], 0.70)
            end

            row.itemBtn:SetScript("OnClick", function(self, mouseBtn)
                if mouseBtn == "RightButton" then
                    if NS.ALLOW_ALT_ITEM_OVERRIDE then
                        NS.SetAltDispatchItem(rosterIdx, nil, nil)
                    else
                        NS.SetAltStackSize(rosterIdx, nil)
                    end
                    RefreshAllBatchViews()
                elseif NS.ALLOW_ALT_ITEM_OVERRIDE then
                    ToggleItemPickerMenu(self, rosterIdx)
                end
            end)
            row.itemBtn:SetScript("OnMouseWheel", function(self, delta)
                local cur = tonumber(entry.stackSize) or defaultStack
                local nxt = cur + delta
                if nxt < 1 then nxt = 20 elseif nxt > 20 then nxt = 1 end
                NS.SetAltStackSize(rosterIdx, nxt)
                RefreshAllBatchViews()
            end)
            row.itemBtn:SetScript("OnEnter", function(self)
                local curT = NS.GetActiveTheme()
                self:SetFlatBorderColor(curT.accentColor[1], curT.accentColor[2], curT.accentColor[3], 1.0)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(entry.name .. " — Mail Assignment", 0.92, 0.84, 0.52)
                GameTooltip:AddLine(string.format("Item: %s (x%d)", effCat.name, effStack), 0.85, 0.88, 0.92)
                if NS.ALLOW_ALT_ITEM_OVERRIDE then
                    GameTooltip:AddLine("Left-click: choose custom item", 0.42, 0.85, 0.52)
                end
                GameTooltip:AddLine("Mouse wheel: adjust quantity (1-20)", 0.78, 0.80, 0.85)
                if isCustom then
                    GameTooltip:AddLine("Right-click: reset to Default", 0.90, 0.55, 0.45)
                end
                GameTooltip:Show()
            end)
            row.itemBtn:SetScript("OnLeave", function(self)
                GameTooltip:Hide()
                RefreshRosterStep()
            end)

            local cdInfo = NS.GetCharacterCooldowns and NS.GetCharacterCooldowns(entry.name)
            local cdParts = {}
            if cdInfo and cdInfo.hasAlchemy then
                local txTag = cdInfo.transmuteOnCD and ("|cffe56666T:" .. NS.FormatCooldown(cdInfo.transmuteRem) .. "|r") or (cdInfo.transmuteUnverified and "|cff8e939eT:Rdy?|r" or "|cff6bd184T:Rdy|r")
                table.insert(cdParts, txTag)
            end
            if cdInfo and cdInfo.hasJewelcrafting then
                local ipTag = cdInfo.icyPrismOnCD and ("|cffe56666I:" .. NS.FormatCooldown(cdInfo.icyPrismRem) .. "|r") or (cdInfo.icyPrismUnverified and "|cff8e939eI:Rdy?|r" or "|cff6bd184I:Rdy|r")
                table.insert(cdParts, ipTag)
            end
            row.cdFS:SetText(table.concat(cdParts, " "))

            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self)
                local curT = NS.GetActiveTheme()
                self:SetSurfaceFill(curT.btnNormalHi[1], curT.btnNormalHi[2], curT.btnNormalHi[3], 0.96)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                local src = entry.source or "Manual"
                GameTooltip:AddLine(entry.name .. "  [" .. src .. "]", 0.92, 0.84, 0.52)
                local info = NS.GetCharacterCooldowns and NS.GetCharacterCooldowns(entry.name)
                if info and info.hasData then
                    if info.transmuteOnCD then
                        GameTooltip:AddLine("Transmute CD: " .. NS.FormatCooldown(info.transmuteRem) .. " remaining", 0.90, 0.40, 0.40)
                    elseif info.transmuteUnverified then
                        GameTooltip:AddLine("Transmute CD: Ready? (not seen since it ended)", 0.56, 0.58, 0.62)
                    else
                        GameTooltip:AddLine("Transmute CD: Ready", 0.42, 0.85, 0.52)
                    end
                    if info.icyPrismOnCD then
                        GameTooltip:AddLine("Icy Prism CD: " .. NS.FormatCooldown(info.icyPrismRem) .. " remaining", 0.90, 0.40, 0.40)
                    elseif info.icyPrismUnverified then
                        GameTooltip:AddLine("Icy Prism CD: Ready? (not seen since it ended)", 0.56, 0.58, 0.62)
                    else
                        GameTooltip:AddLine("Icy Prism CD: Ready", 0.42, 0.85, 0.52)
                    end
                else
                    GameTooltip:AddLine("Cooldowns: Log onto this character to sync", 0.65, 0.68, 0.74)
                end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function(self)
                GameTooltip:Hide()
                local curT = NS.GetActiveTheme()
                self:SetSurfaceFill(curT.rowColor[1], curT.rowColor[2], curT.rowColor[3], 0.85)
            end)

            row.check:SetScript("OnClick", function(self)
                NS.ToggleAltEnabled(rosterIdx, self:GetChecked() and true or false)
                RefreshAllBatchViews()
            end)
        else
            row:Hide()
        end
    end

    if stockWarnFrame then
        local sh = NS.GetRosterStockShortage and NS.GetRosterStockShortage()
        if sh and sh.short > 0 then
            stockWarnFrame.data = sh
            stockWarnFrame.text:SetText(string.format("|cffe56666Short %d|r", sh.short))
            stockWarnFrame:SetWidth(math.ceil(stockWarnFrame.text:GetStringWidth()) + 26)
            stockWarnFrame:Show()
        else
            stockWarnFrame.data = nil
            stockWarnFrame:Hide()
            if GameTooltip:GetOwner() == stockWarnFrame then GameTooltip:Hide() end
        end
    end

    if rosterScrollBar then
        rosterScrollBar:SetScrollState(rosterOffset, maxOffset, ROSTER_VISIBLE_ROWS, totalRoster)
    end

    if rosterBoxScrollLabel then
        if totalRoster > ROSTER_VISIBLE_ROWS then
            rosterBoxScrollLabel:SetText(string.format("|cff8e939e%d-%d/%d (Scroll)|r", rosterOffset + 1, math.min(totalRoster, rosterOffset + ROSTER_VISIBLE_ROWS), totalRoster))
        else
            rosterBoxScrollLabel:SetText(string.format("|cff8e939e(%d alts)|r", totalRoster))
        end
    end

    if selectAllCheck then
        local hasAlts = totalRoster > 0
        selectAllCheck:SetChecked(hasAlts and NS.AreAllAltsEnabled and NS.AreAllAltsEnabled() or false)
        if hasAlts then
            selectAllCheck:Enable()
            if selectAllCheck.label then
                selectAllCheck.label:SetText("|cffb4b8c2All|r")
            end
        else
            selectAllCheck:Disable()
            if selectAllCheck.label then
                selectAllCheck.label:SetText("|cff646873All|r")
            end
        end
    end

    if clearOverridesBtn then
        if NS.HasAnyAltOverrides() then
            clearOverridesBtn:Show()
        else
            clearOverridesBtn:Hide()
        end
    end
end

local function RefreshQueueReportStep()
    if not mainFrame or not mainFrame:IsShown() then return end
    local t = NS.GetActiveTheme()
    local report = NS.GetMailQueueReportData and NS.GetMailQueueReportData()
    if not report then return end

    local mState = NS.GetMailerState()
    if addSelectedQueueBtn then
        local selectedCount = #(NS.GetActiveAlts and NS.GetActiveAlts() or {})
        addSelectedQueueBtn:SetText(string.format("+ Queue (%d)", selectedCount))
        -- Blocked while Step 2 shows a Short count (uncheck alts or lower stacks)
        local sh = NS.GetRosterStockShortage and NS.GetRosterStockShortage()
        addSelectedQueueBtn.shortBy = (sh and sh.short > 0) and sh.short or nil
        if mState.mode == "IDLE" and selectedCount > 0 and not addSelectedQueueBtn.shortBy then
            addSelectedQueueBtn:Enable()
        else
            addSelectedQueueBtn:Disable()
        end
    end

end

RefreshAllBatchViews = function()
    RefreshDispatchStep()
    RefreshRosterStep()
    RefreshQueueReportStep()
    NS.RefreshQueueReports()
    if NS.RefreshQueuePopout then
        NS.RefreshQueuePopout()
    end
end
NS.RefreshAllBatchViews = function() RefreshAllBatchViews() end

local function RenderItemPickerRows()
    if not itemPickerMenu then return end
    local items = itemPickerMenu._items or {}
    local maxVisible = 14
    local visibleCount = math.min(#items, maxVisible)
    local maxOffset = math.max(0, #items - visibleCount)
    if itemPickerOffset > maxOffset then itemPickerOffset = maxOffset end
    if itemPickerOffset < 0 then itemPickerOffset = 0 end

    for i = 1, #itemPickerRows do
        local row = itemPickerRows[i]
        local item = items[i + itemPickerOffset]
        if item and i <= visibleCount then
            NS.ApplyThemedSurface(row, "row")
            row.icon:SetDesaturated(false)
            row.icon:SetAlpha(1.0)
            if item.isResetDefault then
                row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                row.nameFS:SetText("|cffd9ba66Use Default Dispatch Item|r")
                row.cntFS:SetText("")
                row:SetScript("OnClick", function()
                    if itemPickerTargetAltIndex then
                        NS.SetAltDispatchItem(itemPickerTargetAltIndex, nil, nil)
                    end
                    itemPickerMenu:Hide()
                    RefreshAllBatchViews()
                end)
            else
                local qHex = NS.QUALITY_COLORS[item.quality or 1] or "FFFFFF"
                row.icon:SetTexture(item.icon or GetItemIcon(item.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
                row.nameFS:SetText("|cff" .. qHex .. item.name .. "|r")
                local cntCol = item.count > 0 and "|cff6bd184" or "|cffd96b6b"
                row.cntFS:SetText(cntCol .. tostring(item.count) .. "|r")
                row:SetScript("OnClick", function()
                    if itemPickerTargetAltIndex then
                        NS.SetAltDispatchItem(itemPickerTargetAltIndex, item.id)
                    else
                        NS.SelectDispatchItem(item.id)
                    end
                    itemPickerMenu:Hide()
                    RefreshAllBatchViews()
                end)
            end
            row:Show()
        else
            row:Hide()
        end
    end

    if itemPickerMenu.scrollHint then
        if #items > visibleCount then
            itemPickerMenu.scrollHint:SetText(string.format("|cff8e939eScroll (%d-%d of %d)|r", itemPickerOffset + 1, itemPickerOffset + visibleCount, #items))
            itemPickerMenu.scrollHint:Show()
        else
            itemPickerMenu.scrollHint:Hide()
        end
    end
end

ToggleItemPickerMenu = function(anchor, altIndex)
    local t = NS.GetActiveTheme()
    if not itemPickerMenu then
        local menu = CreateFrame("Frame", nil, mainFrame)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:EnableMouseWheel(true)
        menu:SetScript("OnMouseWheel", function(self, delta)
            itemPickerOffset = itemPickerOffset - delta
            RenderItemPickerRows()
        end)
        local hint = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hint:SetPoint("BOTTOM", 0, 4)
        menu.scrollHint = hint
        itemPickerMenu = menu
    end

    NS.ApplyThemedSurface(itemPickerMenu, "window", t.bgColor, t.accentColor)

    if itemPickerMenu:IsShown() and itemPickerTargetAltIndex == altIndex then
        itemPickerMenu:Hide()
        return
    end

    itemPickerTargetAltIndex = altIndex
    local items = NS.GetAvailableDispatchItems()
    if altIndex then
        table.insert(items, 1, { isResetDefault = true })
    end
    itemPickerMenu._items = items
    itemPickerOffset = 0

    local visibleCount = math.min(#items, 14)
    local rowH = 22
    local footerH = (#items > 14) and 18 or 4
    local height = math.max(30, (visibleCount * rowH) + 4 + footerH)
    itemPickerMenu:SetSize(288, height)
    itemPickerMenu:ClearAllPoints()
    itemPickerMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)

    for i = 1, math.max(#itemPickerRows, visibleCount) do
        local row = itemPickerRows[i]
        if not row then
            row = CreateFrame("Button", nil, itemPickerMenu)
            row:SetSize(280, rowH)
            row:SetPoint("TOPLEFT", 4, -4 - ((i - 1) * rowH))

            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(15, 15)
            row.icon:SetPoint("LEFT", 6, 0)
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

            row.nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            row.nameFS:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
            row.nameFS:SetWidth(205)
            row.nameFS:SetJustifyH("LEFT")

            row.cntFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            row.cntFS:SetPoint("RIGHT", -8, 0)

            row:SetScript("OnEnter", function(self)
                local curT = NS.GetActiveTheme()
                self:SetSurfaceFill(curT.btnNormalHi[1], curT.btnNormalHi[2], curT.btnNormalHi[3], 0.96)
                self:SetFlatBorderColor(curT.accentColor[1], curT.accentColor[2], curT.accentColor[3], 0.85)
            end)
            row:SetScript("OnLeave", function(self)
                local curT = NS.GetActiveTheme()
                self:SetSurfaceFill(curT.rowColor[1], curT.rowColor[2], curT.rowColor[3], 0.85)
                self:SetFlatBorderColor(curT.subBorder[1], curT.subBorder[2], curT.subBorder[3], 0.6)
            end)
            itemPickerRows[i] = row
        end
    end

    RenderItemPickerRows()
    itemPickerMenu:Show()
end

local function SelectTab(tabKey)
    currentTabKey = tabKey or "batch"
    if itemPickerMenu then
        itemPickerMenu:Hide()
    end
    for k, panel in pairs(tabPanels) do
        if k == currentTabKey then
            panel:Show()
        else
            panel:Hide()
        end
    end
    UpdateTabStyles()
    if currentTabKey == "log" and NS.RefreshHistoryTab then
        NS.RefreshHistoryTab()
    elseif currentTabKey == "settings" and NS.RefreshSettingsTab then
        NS.RefreshSettingsTab()
    else
        RefreshTransmutes()
        RefreshAllBatchViews()
    end
end

local function ApplyWindowPosition()
    if not mainFrame then return end
    local pos = NS.GetSettings().windowPos or {}
    mainFrame:ClearAllPoints()
    mainFrame:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or "CENTER", pos.x or 0, pos.y or 0)
end

-- Call after Show(): bring to front and keep clear of our other open windows.
local function SettleMainFrame()
    if not mainFrame or not mainFrame:IsShown() then return end
    NS.PlaceWindowClear(mainFrame)
end

local function CreateStepHeader(parent, stepNum, titleText, subtitleText)
    local t = NS.GetActiveTheme()
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(20, 20)
    badge:SetPoint("TOPLEFT", 10, -10)
    NS.ApplyThemedSurface(badge, "custom", t.btnPrimary, t.accentColor)

    local numFS = badge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    numFS:SetPoint("CENTER", 0, 0)
    numFS:SetText("|cff" .. t.headerGold .. tostring(stepNum) .. "|r")
    badge.numFS = numFS
    table.insert(stepBadges, badge)

    local hTitle = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hTitle:SetPoint("TOPLEFT", badge, "TOPRIGHT", 7, 2)
    hTitle:SetText("|cff" .. t.headerGold .. titleText .. "|r")

    local hSub = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hSub:SetPoint("TOPLEFT", badge, "TOPRIGHT", 7, -13)
    hSub:SetWordWrap(false)
    hSub:SetText("|cff8e939e" .. subtitleText .. "|r")
end

local function BuildMainFrame()
    if mainFrame then return mainFrame end

    local t = NS.GetActiveTheme()
    local f = CreateFrame("Frame", "AlchemistsAnonymousMainFrame", UIParent)
    f:SetSize(864, 484)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("DIALOG")
    NS.RegisterWindow(f)
    NS.ApplyThemedSurface(f, "window")
    f:Hide()

    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            self:StartMoving()
        end
    end)
    f:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, xOfs, yOfs = self:GetPoint()
        NS.GetSettings().windowPos = { point = point, relativePoint = relPoint, x = xOfs, y = yOfs }
    end)
    f:SetScript("OnHide", function()
        if NS.SetQueuePopoutShown then
            NS.SetQueuePopoutShown(false)
        end
    end)

    -- Header Bar
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -14)
    title:SetText("|cff" .. t.headerGold .. "AlchemistsAnonymous|r |cff8e939ev" .. NS.version .. "|r")
    f.titleFS = title

    local closeBtn = NS.CreateWoWButton(f, 22, 22, "x", false)
    closeBtn:SetPoint("TOPRIGHT", -14, -12)
    closeBtn._customFill = { 0, 0, 0, 0 }
    closeBtn._customBorder = { 0, 0, 0, 0 }
    closeBtn:RefreshTheme()
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local btnSettings = NS.CreateWoWButton(f, 76, 22, "Settings", false)
    btnSettings:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
    btnSettings:SetScript("OnClick", function() SelectTab("settings") end)
    tabButtons.settings = btnSettings

    local btnLog = NS.CreateWoWButton(f, 94, 22, "History Log", false)
    btnLog:SetPoint("RIGHT", btnSettings, "LEFT", -6, 0)
    btnLog:SetScript("OnClick", function() SelectTab("log") end)
    tabButtons.log = btnLog

    local btnBatch = NS.CreateWoWButton(f, 136, 22, "Mail & Transmute", false)
    btnBatch:SetPoint("RIGHT", btnLog, "LEFT", -6, 0)
    btnBatch:SetScript("OnClick", function() SelectTab("batch") end)
    tabButtons.batch = btnBatch

    local btnQuickTx = NS.CreateWoWButton(f, 108, 22, "Quick Transmute", false)
    btnQuickTx:SetPoint("RIGHT", btnBatch, "LEFT", -10, 0)
    btnQuickTx:SetScript("OnClick", function()
        if NS.ToggleQuickTransmute then
            NS.ToggleQuickTransmute()
        end
    end)

    activeTabUnderline = f:CreateTexture(nil, "OVERLAY")
    activeTabUnderline:SetHeight(2)

    headerDivider = f:CreateTexture(nil, "ARTWORK")
    headerDivider:SetTexture(t.borderColor[1], t.borderColor[2], t.borderColor[3], 0.9)
    headerDivider:SetHeight(1)
    headerDivider:SetPoint("TOPLEFT", 16, -41)
    headerDivider:SetPoint("TOPRIGHT", -16, -41)

    -- ================= TAB 1: BATCH & TRANSMUTE =================
    local batchPanel = CreateFrame("Frame", nil, f)
    batchPanel:SetPoint("TOPLEFT", 16, -48)
    batchPanel:SetPoint("BOTTOMRIGHT", -16, 16)
    tabPanels.batch = batchPanel

    -- Top Card: Quick Transmutes & Cooldowns
    local txBox = CreateFrame("Frame", nil, batchPanel)
    txBox:SetSize(TX_BOX_W, 142)
    txBox:SetPoint("TOPLEFT", 0, 0)
    NS.ApplyThemedSurface(txBox, "panel")

    local txTitle = txBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    txTitle:SetPoint("TOPLEFT", 12, -10)
    txTitle:SetText("|cff" .. t.headerGold .. "QUICK TRANSMUTES & COOLDOWNS|r")

    ipCdLabel = CreateFrame("Button", nil, txBox)
    ipCdLabel:SetSize(96, 16)
    ipCdLabel:SetPoint("TOPRIGHT", -12, -8)
    ipCdLabel:EnableMouse(true)
    ipCdLabel.text = ipCdLabel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ipCdLabel.text:SetPoint("RIGHT", 0, 0)
    ipCdLabel.text:SetJustifyH("RIGHT")
    ipCdLabel:SetScript("OnEnter", function(self)
        local acctCD = NS.GetAccountCooldownSummary and NS.GetAccountCooldownSummary()
        AddAccountCooldownTooltip(self, "Jewelcrafters — Icy Prism", acctCD and acctCD.ipAlts, "No tracked Jewelcrafters on this account yet.")
    end)
    ipCdLabel:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function ipCdLabel:SetText(txt) self.text:SetText(txt) end

    cdLabel = CreateFrame("Button", nil, txBox)
    cdLabel:SetSize(104, 16)
    cdLabel:SetPoint("RIGHT", ipCdLabel, "LEFT", -10, 0)
    cdLabel:EnableMouse(true)
    cdLabel.text = cdLabel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cdLabel.text:SetPoint("RIGHT", 0, 0)
    cdLabel.text:SetJustifyH("RIGHT")
    cdLabel:SetScript("OnEnter", function(self)
        local acctCD = NS.GetAccountCooldownSummary and NS.GetAccountCooldownSummary()
        AddAccountCooldownTooltip(self, "Alchemists — Transmutes", acctCD and acctCD.txAlts, "No tracked Alchemists on this account yet.")
    end)
    cdLabel:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function cdLabel:SetText(txt) self.text:SetText(txt) end

    local gemLbl = txBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    gemLbl:SetPoint("TOPLEFT", 12, -35)
    gemLbl:SetText("|cff8e939eGems:|r")

    local etLbl = txBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    etLbl:SetPoint("TOPLEFT", 12, -107)
    etLbl:SetText("|cff8e939eEternals:|r")

    -- Buttons start at the widest width; LayoutTxGrid sizes and places them
    -- from the live font (see the transmute grid layout section).
    local TX_BTN_W = TX_BTN_MAX_W
    txGrid.box = txBox
    txGrid.probe = txBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    txGrid.probe:Hide()
    local gemIdx = 0
    local etCol = 0
    for i = 1, #NS.TRANSMUTES do
        local recipe = NS.TRANSMUTES[i]
        local prof = recipe.profession or "Alchemy"
        if recipe.category == "Gem" then
            gemIdx = gemIdx + 1
            local col = (gemIdx - 1) % 3
            local row = math.floor((gemIdx - 1) / 3)
            local btnY = -29 - (row * 32)

            local btn = NS.CreateWoWButton(txBox, TX_BTN_W, 26, recipe.shortLabel, false)
            btn:SetPoint("TOPLEFT", TxColX(TX_BTN_W, col), btnY)
            table.insert(txGrid.slots, { btn = btn, col = col, y = btnY })
            btn.recipe = recipe
            btn:SetScript("OnClick", function(self)
                NS.TriggerTransmute(self.recipe)
                RefreshTransmutes()
                RefreshAllBatchViews()
            end)
            btn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(self.recipe.spellName, 0.92, 0.84, 0.52)
                if NS.IsProfessionOpen and NS.IsProfessionOpen(prof) then
                    GameTooltip:AddLine("Click to craft 1", 0.42, 0.85, 0.52)
                else
                    GameTooltip:AddLine("Click to open " .. prof .. " and craft 1", 0.78, 0.80, 0.85)
                end
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            table.insert(transmuteButtons, btn)
        elseif recipe.category == "Eternal" then
            local btn = NS.CreateWoWButton(txBox, TX_BTN_W, 26, recipe.shortLabel, false)
            btn:SetPoint("TOPLEFT", TxColX(TX_BTN_W, etCol), -101)
            table.insert(txGrid.slots, { btn = btn, col = etCol, y = -101 })
            btn.recipe = recipe
            -- Source eternal on the left (btn.icon), created eternal on the right
            btn.rightIcon = btn:CreateTexture(nil, "OVERLAY")
            btn.rightIcon:SetSize(14, 14)
            btn.rightIcon:SetPoint("RIGHT", -6, 0)
            btn.rightIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            btn:SetScript("OnClick", function(self)
                NS.TriggerTransmute(self.recipe)
                RefreshTransmutes()
                RefreshAllBatchViews()
            end)
            btn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(self.recipe.spellName, 0.92, 0.84, 0.52)
                if NS.IsProfessionOpen and NS.IsProfessionOpen(prof) then
                    GameTooltip:AddLine("Click to craft 1", 0.42, 0.85, 0.52)
                else
                    GameTooltip:AddLine("Click to open " .. prof .. " and craft 1", 0.78, 0.80, 0.85)
                end
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            table.insert(transmuteButtons, btn)
            etCol = etCol + 1
        else
            local jcLbl = txBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            jcLbl:SetPoint("TOPRIGHT", txBox, "TOPLEFT", TxColX(TX_BTN_W, etCol) - 6, -107)
            jcLbl:SetText("|cff8e939eJC:|r")
            txGrid.jcLbl, txGrid.jcCol = jcLbl, etCol

            local btn = NS.CreateWoWButton(txBox, TX_BTN_W, 26, recipe.shortLabel, false)
            btn:SetPoint("TOPLEFT", TxColX(TX_BTN_W, etCol), -101)
            table.insert(txGrid.slots, { btn = btn, col = etCol, y = -101 })
            btn.recipe = recipe
            btn:SetScript("OnClick", function(self)
                NS.TriggerTransmute(self.recipe)
                RefreshTransmutes()
                RefreshAllBatchViews()
            end)
            btn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(self.recipe.spellName, 0.92, 0.84, 0.52)
                if NS.IsProfessionOpen and NS.IsProfessionOpen(prof) then
                    GameTooltip:AddLine("Click to craft 1", 0.42, 0.85, 0.52)
                else
                    GameTooltip:AddLine("Click to open " .. prof .. " and craft 1", 0.78, 0.80, 0.85)
                end
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            table.insert(transmuteButtons, btn)
            etCol = etCol + 1
        end
    end

    -- Transmute history: the space right of the button grid, under the CD labels
    local hist = CreateFrame("Frame", nil, txBox)
    hist:SetPoint("TOPLEFT", TxColX(TX_BTN_W, 3) - TX_COL_GAP + 10, -29)
    hist:SetPoint("BOTTOMRIGHT", txBox, "BOTTOMRIGHT", -12, 15)
    NS.ApplyThemedSurface(hist, "input")
    hist:EnableMouse(true)
    hist:SetScript("OnEnter", ShowTxHistoryTooltip)
    hist:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hist.titleFS = hist:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hist.titleFS:SetPoint("TOPLEFT", 8, -6)
    hist.titleFS:SetPoint("RIGHT", -8, 0)
    hist.titleFS:SetJustifyH("LEFT")
    hist.titleFS:SetWordWrap(false)
    hist.sinceFS = hist:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hist.sinceFS:SetPoint("TOPLEFT", 8, -19)
    hist.sinceFS:SetPoint("RIGHT", -8, 0)
    hist.sinceFS:SetJustifyH("LEFT")
    hist.sinceFS:SetWordWrap(false)
    hist.cells = {}
    -- Cells are sized and placed by LayoutTxHistoryCells
    for i = 1, #NS.TRANSMUTES do
        local cell = CreateFrame("Frame", nil, hist)
        cell.recipe = NS.TRANSMUTES[i]
        cell.icon = cell:CreateTexture(nil, "ARTWORK")
        cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if cell.recipe.category == "Eternal" then
            -- Source eternal > created eternal, slightly smaller to fit the cell
            cell.srcIcon = cell:CreateTexture(nil, "ARTWORK")
            cell.srcIcon:SetSize(12, 12)
            cell.srcIcon:SetPoint("LEFT", 0, 0)
            cell.srcIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            cell.arrowFS = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            cell.arrowFS:SetPoint("LEFT", cell.srcIcon, "RIGHT", 1, 0)
            cell.arrowFS:SetText("|cff8e939e>|r")
            cell.icon:SetSize(12, 12)
            cell.icon:SetPoint("LEFT", cell.arrowFS, "RIGHT", 1, 0)
        else
            cell.icon:SetSize(14, 14)
            cell.icon:SetPoint("LEFT", 0, 0)
        end
        cell.countFS = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        cell.countFS:SetPoint("LEFT", cell.icon, "RIGHT", 4, 0)
        cell.countFS:SetJustifyH("LEFT")
        cell.countFS:SetWordWrap(false)
        hist.cells[i] = cell
    end
    txHistory = hist
    txGrid.hist = hist
    LayoutTxGrid()

    -- ================= STEP 1: DISPATCH ITEM (LEFT COLUMN) =================
    local step1Box = CreateFrame("Frame", nil, batchPanel)
    step1Box:SetSize(232, 270)
    step1Box:SetPoint("TOPLEFT", 0, -150)
    NS.ApplyThemedSurface(step1Box, "panel")
    CreateStepHeader(step1Box, 1, "STEP 1: DISPATCH ITEM", "PICK ITEM & STACK SIZE")

    -- Drag-and-drop: dropping a bag item anywhere on Step 1 sets the dispatch item
    local function OnDispatchDrop()
        if NS.SelectDispatchItemFromCursor() then RefreshAllBatchViews() end
    end
    step1Box:EnableMouse(true)
    step1Box:SetScript("OnReceiveDrag", OnDispatchDrop)
    step1Box:SetScript("OnMouseUp", OnDispatchDrop)

    local listContainer = CreateFrame("Frame", nil, step1Box)
    listContainer:SetSize(212, 183)
    listContainer:SetPoint("TOPLEFT", 10, -38)
    listContainer:EnableMouseWheel(true)
    listContainer:SetScript("OnMouseWheel", function(self, delta)
        dispatchListOffset = dispatchListOffset - delta
        RefreshDispatchStep()
    end)
    NS.ApplyThemedSurface(listContainer, "input")
    listContainer:EnableMouse(true)
    listContainer:SetScript("OnReceiveDrag", OnDispatchDrop)
    listContainer:SetScript("OnMouseUp", OnDispatchDrop)
    listContainer:SetScript("OnEnter", function(self)
        if CursorHasItem() then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Drop to set Dispatch Item", 0.92, 0.84, 0.52)
            GameTooltip:Show()
        end
    end)
    listContainer:SetScript("OnLeave", function() GameTooltip:Hide() end)

    for i = 1, DISPATCH_VISIBLE_ROWS do
        local row = CreateFrame("Button", nil, listContainer)
        row:SetSize(192, 24)
        row:SetPoint("TOPLEFT", 4, -4 - ((i - 1) * 25))
        NS.ApplyThemedSurface(row, "row")

        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(14, 14)
        row.icon:SetPoint("LEFT", 5, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        row.nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.nameFS:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
        row.nameFS:SetWidth(118)
        row.nameFS:SetJustifyH("LEFT")

        row.cntFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.cntFS:SetPoint("RIGHT", -6, 0)
        row.cntFS:SetJustifyH("RIGHT")

        dispatchListRows[i] = row
    end

    dispatchScrollBar = NS.CreateFlatScrollbar(listContainer, SB_WIDTH, DISPATCH_VISIBLE_ROWS * 25 - 1, function(newOffset)
        dispatchListOffset = newOffset
        RefreshDispatchStep()
    end)
    dispatchScrollBar:SetPoint("TOPRIGHT", -5, -4)

    local stackLbl = step1Box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    stackLbl:SetPoint("BOTTOMLEFT", 10, 14)
    stackLbl:SetText("|cffb4b8c2Default Stack (1-20):|r")

    stackIncBtn = NS.CreateWoWButton(step1Box, 20, 22, "+", false)
    stackIncBtn:SetPoint("BOTTOMRIGHT", -10, 9)
    stackIncBtn:SetScript("OnClick", function()
        local cur = tonumber(NS.GetSettings().stackSize) or 5
        NS.GetSettings().stackSize = (cur % 20) + 1
        RefreshAllBatchViews()
    end)

    local stackValBox = CreateFrame("Frame", nil, step1Box)
    stackValBox:SetSize(32, 22)
    stackValBox:SetPoint("RIGHT", stackIncBtn, "LEFT", -2, 0)
    stackValBox:EnableMouseWheel(true)
    NS.ApplyThemedSurface(stackValBox, "input")
    stackValBox:SetScript("OnMouseWheel", function(self, delta)
        local cur = tonumber(NS.GetSettings().stackSize) or 5
        local nxt = cur + delta
        if nxt < 1 then nxt = 20 elseif nxt > 20 then nxt = 1 end
        NS.GetSettings().stackSize = nxt
        RefreshAllBatchViews()
    end)

    stackValueText = stackValBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    stackValueText:SetPoint("CENTER", 0, 0)
    stackValueText:SetText("5")

    stackDecBtn = NS.CreateWoWButton(step1Box, 20, 22, "-", false)
    stackDecBtn:SetPoint("RIGHT", stackValBox, "LEFT", -2, 0)
    stackDecBtn:SetScript("OnClick", function()
        local cur = tonumber(NS.GetSettings().stackSize) or 5
        NS.GetSettings().stackSize = (cur <= 1) and 20 or (cur - 1)
        RefreshAllBatchViews()
    end)

    -- Connector Arrow 1 -> 2
    local arrow12 = batchPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    arrow12:SetPoint("TOPLEFT", 236, -162)
    arrow12:SetText("|cff" .. t.headerGold .. ">|r")

    -- ================= STEP 2: ALT ROSTER (CENTER COLUMN) =================
    local step2Box = CreateFrame("Frame", nil, batchPanel)
    step2Box:SetSize(344, 270)
    step2Box:SetPoint("TOPLEFT", 248, -150)
    NS.ApplyThemedSurface(step2Box, "panel")
    CreateStepHeader(step2Box, 2, "STEP 2: ALT ROSTER", "PICK ALTS & STACKS")

    step2Box:EnableMouseWheel(true)
    step2Box:SetScript("OnMouseWheel", function(self, delta)
        rosterOffset = rosterOffset - delta
        RefreshRosterStep()
    end)

    -- Stock warning badge (top-right): shown when checked alts need more of the Step 1 item than is in bags
    stockWarnFrame = CreateFrame("Frame", nil, step2Box)
    stockWarnFrame:SetSize(70, 18)
    stockWarnFrame:SetPoint("TOPRIGHT", -10, -10)
    stockWarnFrame:EnableMouse(true)
    NS.ApplyThemedSurface(stockWarnFrame, "custom", { 0.45, 0.12, 0.12, 0.55 }, { 0.85, 0.42, 0.42, 0.95 })
    stockWarnFrame.icon = stockWarnFrame:CreateTexture(nil, "ARTWORK")
    stockWarnFrame.icon:SetSize(12, 12)
    stockWarnFrame.icon:SetPoint("LEFT", 5, 0)
    stockWarnFrame.icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
    stockWarnFrame.text = stockWarnFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    stockWarnFrame.text:SetPoint("LEFT", stockWarnFrame.icon, "RIGHT", 3, 0)
    stockWarnFrame.text:SetWordWrap(false)
    stockWarnFrame:SetScript("OnEnter", function(self)
        local d = self.data
        if not d then return end
        local qHex = NS.QUALITY_COLORS[d.quality or 1] or "FFFFFF"
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Stock Warning", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Item: |cff" .. qHex .. d.itemName .. "|r", 0.85, 0.88, 0.92)
        GameTooltip:AddLine(string.format("Needed: %d (%d alt%s selected)", d.needed, d.altCount, d.altCount == 1 and "" or "s"), 0.85, 0.88, 0.92)
        GameTooltip:AddLine(string.format("In bags: %d", d.have), 0.85, 0.88, 0.92)
        GameTooltip:AddLine(string.format("Short: %d", d.short), 0.90, 0.40, 0.40)
        GameTooltip:Show()
    end)
    stockWarnFrame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    stockWarnFrame:Hide()

    rosterBoxScrollLabel = step2Box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rosterBoxScrollLabel:SetPoint("BOTTOM", 0, 35)
    rosterBoxScrollLabel:SetJustifyH("CENTER")
    rosterBoxScrollLabel:SetText("")

    selectAllCheck = NS.CreateDarkCheckbox(step2Box, "Select All", function(checked)
        if NS.SetAllAltsEnabled then
            NS.SetAllAltsEnabled(checked and true or false)
            RefreshAllBatchViews()
        end
    end)
    selectAllCheck:SetPoint("TOPLEFT", 10, -38)
    selectAllCheck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Select / Deselect All Alts", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Toggle all alts in the roster on or off for batch dispatch.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    selectAllCheck:SetScript("OnLeave", function() GameTooltip:Hide() end)

    for i = 1, ROSTER_VISIBLE_ROWS do
        local row = CreateFrame("Frame", nil, step2Box)
        row:SetSize(312, 20)
        row:SetPoint("TOPLEFT", 10, -58 - ((i - 1) * 22))
        NS.ApplyThemedSurface(row, "row")

        local chk = NS.CreateDarkCheckbox(row, "", function(checked)
            NS.ToggleAltEnabled(i, checked)
            RefreshAllBatchViews()
        end)
        chk:SetPoint("LEFT", 5, 0)
        row.check = chk

        local nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nameFS:SetPoint("LEFT", chk, "RIGHT", 5, 0)
        nameFS:SetWidth(96)
        nameFS:SetJustifyH("LEFT")
        nameFS:SetWordWrap(false)
        row.nameFS = nameFS

        local itemBtn = CreateFrame("Button", nil, row)
        itemBtn:SetPoint("LEFT", nameFS, "RIGHT", 3, 0)
        itemBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        itemBtn:SetHeight(18)
        itemBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        itemBtn:EnableMouseWheel(true)
        NS.ApplyThemedSurface(itemBtn, "input")

        itemBtn.icon = itemBtn:CreateTexture(nil, "ARTWORK")
        itemBtn.icon:SetSize(13, 13)
        itemBtn.icon:SetPoint("LEFT", 4, 0)
        itemBtn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        itemBtn.text = itemBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        itemBtn.text:SetPoint("LEFT", itemBtn.icon, "RIGHT", 3, 0)
        itemBtn.text:SetPoint("RIGHT", itemBtn, "RIGHT", -3, 0)
        itemBtn.text:SetJustifyH("LEFT")
        itemBtn.text:SetWordWrap(false)
        row.itemBtn = itemBtn

        local cdFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        cdFS:SetPoint("LEFT", itemBtn, "RIGHT", 2, 0)
        cdFS:SetWidth(0)
        cdFS:SetJustifyH("LEFT")
        cdFS:SetWordWrap(false)
        cdFS:Hide()
        row.cdFS = cdFS

        table.insert(rosterRows, row)
    end

    rosterScrollBar = NS.CreateFlatScrollbar(step2Box, SB_WIDTH, ROSTER_VISIBLE_ROWS * 22 - 2, function(newOffset)
        rosterOffset = newOffset
        RefreshRosterStep()
    end)
    rosterScrollBar:SetPoint("TOPLEFT", 328, -58)

    -- Name box + Add Alt button, centered as a pair under the list
    local ADD_BOX_W, ADD_BTN_W, ADD_GAP = 178, 64, 5
    addEditBox = NS.CreateDarkEditBox(step2Box, ADD_BOX_W, 22, false)
    addEditBox:SetPoint("BOTTOMLEFT", math.floor((344 - ADD_BOX_W - ADD_GAP - ADD_BTN_W) / 2), 9)
    addEditBox:SetScript("OnEnterPressed", function(self)
        local added = NS.AddMultipleAlts(self:GetText(), "Manual")
        if added > 0 then
            self:SetText("")
            RefreshAllBatchViews()
        end
        self:ClearFocus()
    end)

    local addBtn = NS.CreateWoWButton(step2Box, ADD_BTN_W, 22, "Add Alt", false)
    addBtn:SetPoint("LEFT", addEditBox, "RIGHT", ADD_GAP, 0)
    addBtn:SetScript("OnClick", function()
        local added = NS.AddMultipleAlts(addEditBox:GetText(), "Manual")
        if added > 0 then
            addEditBox:SetText("")
            RefreshAllBatchViews()
        end
        addEditBox:ClearFocus()
    end)

    clearOverridesBtn = NS.CreateWoWButton(step2Box, 72, 18, "Reset Alts", false)
    clearOverridesBtn:SetPoint("TOPRIGHT", step2Box, "TOPRIGHT", -100, -36)
    clearOverridesBtn:SetScript("OnClick", function()
        NS.ClearAllAltOverrides()
        RefreshAllBatchViews()
    end)
    clearOverridesBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Reset Per-Alt Overrides", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Resets all alts to the Step 1 Default Item and Stack Size.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    clearOverridesBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    clearOverridesBtn:Hide()

    -- Connector Arrow 2 -> 3
    local arrow23 = batchPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    arrow23:SetPoint("TOPLEFT", 596, -162)
    arrow23:SetText("|cff" .. t.headerGold .. ">|r")

    -- ================= STEP 3: MAIL QUEUE REPORT (RIGHT COLUMN) =================
    local step3Box = CreateFrame("Frame", nil, batchPanel)
    step3Box:SetSize(224, 270)
    step3Box:SetPoint("TOPRIGHT", 0, -150)
    NS.ApplyThemedSurface(step3Box, "panel")
    CreateStepHeader(step3Box, 3, "STEP 3: MAIL QUEUE REPORT", "REVIEW & SEND")

    addSelectedQueueBtn = NS.CreateWoWButton(step2Box, 86, 18, "+ Queue (0)", true)
    addSelectedQueueBtn:SetPoint("TOPRIGHT", step2Box, "TOPRIGHT", -10, -36)
    addSelectedQueueBtn:SetScript("OnClick", function()
        if NS.AddSelectedAltsToQueue then
            NS.AddSelectedAltsToQueue()
            RefreshAllBatchViews()
        end
    end)
    addSelectedQueueBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Add Checked Alts to Queue", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Adds all checked alts (with their current item and stack sizes) into the Step 3 mail queue.", 0.78, 0.80, 0.85, true)
        if self.shortBy then
            GameTooltip:AddLine(string.format("Disabled: %d short. Uncheck alts or lower stack sizes until the Short badge clears.", self.shortBy), 0.90, 0.40, 0.40, true)
        end
        GameTooltip:Show()
    end)
    addSelectedQueueBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    step3Report = NS.CreateQueueReport(step3Box, f)

    if NS.BuildHistoryTab then
        tabPanels.log = NS.BuildHistoryTab(f)
    end
    if NS.BuildSettingsTab then
        tabPanels.settings = NS.BuildSettingsTab(f)
    end

    mainFrame = f
    SelectTab("batch")
    return f
end

NS.RegisterCallback("THEME_CHANGED", function()
    if not mainFrame then return end
    local t = NS.GetActiveTheme()
    if mainFrame.titleFS then
        mainFrame.titleFS:SetText("|cff" .. t.headerGold .. "AlchemistsAnonymous|r |cff8e939ev" .. NS.version .. "|r")
    end
    NS.RefreshAllThemedWidgets()
    UpdateTabStyles()
    RefreshTransmutes()
    RefreshAllBatchViews()
end)

NS.RegisterCallback("ADDON_READY", function()
    BuildMainFrame()
end)

NS.RegisterCallback("TOGGLE_MAIN_FRAME", function()
    local f = BuildMainFrame()
    if f:IsShown() then
        f:Hide()
    else
        ApplyWindowPosition()
        f:Show()
        SettleMainFrame()
        RefreshTransmutes()
        RefreshAllBatchViews()
    end
end)

NS.RegisterCallback("SET_MAIN_FRAME_SHOWN", function(show)
    local f = BuildMainFrame()
    if show then
        ApplyWindowPosition()
        f:Show()
        SettleMainFrame()
        RefreshTransmutes()
        RefreshAllBatchViews()
    else
        f:Hide()
    end
end)

NS.RegisterCallback("OPEN_TAB", function(tabKey)
    local f = BuildMainFrame()
    ApplyWindowPosition()
    f:Show()
    SettleMainFrame()
    SelectTab(tabKey or "batch")
end)

NS.RegisterCallback("MAIL_OPENED", function()
    RefreshAllBatchViews()
end)

NS.RegisterCallback("MAIL_ENDED", function()
    RefreshAllBatchViews()
end)

NS.RegisterCallback("TRADESKILL_CHANGED", function()
    RefreshTransmutes()
end)

NS.RegisterCallback("BAGS_CHANGED", function()
    RefreshTransmutes()
    RefreshAllBatchViews()
end)

NS.RegisterCallback("ROSTER_CHANGED", function()
    RefreshAllBatchViews()
end)

NS.RegisterCallback("TX_STATS_CHANGED", function()
    RefreshTxHistory()
end)

NS.RegisterCallback("COOLDOWNS_UPDATED", function()
    RefreshTransmutes()
    RefreshAllBatchViews()
end)

NS.RegisterCallback("DISPATCH_ITEM_CHANGED", function()
    RefreshAllBatchViews()
end)

NS.RegisterCallback("MAILER_STATE_CHANGED", function()
    RefreshTransmutes()
    RefreshAllBatchViews()
end)

NS.RegisterCallback("QUEUE_POPOUT_CHANGED", function()
    NS.RefreshQueueReports()
end)

NS.RegisterCallback("WINDOW_POS_RESET", function()
    ApplyWindowPosition()
    SettleMainFrame()
end)
