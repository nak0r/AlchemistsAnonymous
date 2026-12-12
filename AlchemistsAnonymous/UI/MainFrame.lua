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
local stackValueText, stackDecBtn, stackIncBtn
local addEditBox, clearOverridesBtn, selectAllCheck
local addSelectedQueueBtn, clearQueueBtn, queueDetailsBtn, qRecipientsValFS, qItemsValFS, qStockValFS, qStatusValFS, qFooterFS
local qStockHover
local qStockShortItems = {}
local sendBtn, retryBtn, skipBtn
local itemPickerMenu, itemPickerRows, itemPickerTargetAltIndex, itemPickerOffset = nil, {}, nil, 0
local currentTabKey = "batch"

local DISPATCH_VISIBLE_ROWS = 7
local ROSTER_VISIBLE_ROWS = 7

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
    return "Interface\Icons\INV_Misc_Gem_01"
end

local function AddAccountCooldownTooltip(owner, labelTitle, entries, emptyMsg)
    if not owner then return end
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    if not entries or #entries == 0 then
        GameTooltip:AddLine(emptyMsg or "No tracked alts on this account yet.", 0.65, 0.68, 0.74)
    else
        for i = 1, #entries do
            local e = entries[i]
            local cHex = (e.classFile and NS.CLASS_COLORS and NS.CLASS_COLORS[e.classFile]) or "E6E8ED"
            local statusStr = e.onCD
                and ("|cffe56666" .. NS.FormatCooldown(e.rem) .. "|r")
                or "|cff6bd184Ready|r"
            GameTooltip:AddDoubleLine(string.format("|cff%s%s|r", cHex, e.name), statusStr, 0.85, 0.88, 0.92, 0.85, 0.88, 0.92)
        end
    end
    GameTooltip:Show()
end

local function RefreshTransmutes()
    if not mainFrame or not mainFrame:IsShown() then return end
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
            row.icon:SetTexture(item.icon or GetItemIcon(item.id) or "Interface\Icons\INV_Misc_QuestionMark")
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
            local charInfo = node.knownChars and node.knownChars[entry.name]
            local classHex = (charInfo and charInfo.classFile and NS.CLASS_COLORS[charInfo.classFile]) or "D8DCE3"
            local nameColor = entry.enabled and ("|cff" .. classHex) or "|cff646873"
            row.nameFS:SetText(nameColor .. entry.name .. "|r")

            -- Per-alt item & stack badge
            local itemOverride = NS.GetAltItemOverride(entry)
            local effItemID = itemOverride or defaultItemID
            local effStack = tonumber(entry.stackSize) or defaultStack
            local effCat = NS.GetCatalogEntry(effItemID)
            local effIcon = GetItemIcon(effItemID) or effCat.icon or "Interface\Icons\INV_Misc_Gem_Ruby_02"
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
                local txTag = cdInfo.transmuteOnCD and ("|cffe56666T:" .. NS.FormatCooldown(cdInfo.transmuteRem) .. "|r") or "|cff6bd184T:Rdy|r"
                table.insert(cdParts, txTag)
            end
            if cdInfo and cdInfo.hasJewelcrafting then
                local ipTag = cdInfo.icyPrismOnCD and ("|cffe56666I:" .. NS.FormatCooldown(cdInfo.icyPrismRem) .. "|r") or "|cff6bd184I:Rdy|r"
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
                    else
                        GameTooltip:AddLine("Transmute CD: Ready", 0.42, 0.85, 0.52)
                    end
                    if info.icyPrismOnCD then
                        GameTooltip:AddLine("Icy Prism CD: " .. NS.FormatCooldown(info.icyPrismRem) .. " remaining", 0.90, 0.40, 0.40)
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
            row.delBtn:SetScript("OnClick", function()
                NS.RemoveAltFromRoster(rosterIdx)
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
        if mState.mode == "IDLE" and selectedCount > 0 then
            addSelectedQueueBtn:Enable()
        else
            addSelectedQueueBtn:Disable()
        end
    end

    if clearQueueBtn then
        if mState.mode == "IDLE" and (report.queuedCount or 0) > 0 then
            clearQueueBtn:Enable()
        else
            clearQueueBtn:Disable()
        end
    end

    if queueDetailsBtn then
        if NS.IsQueuePopoutShown and NS.IsQueuePopoutShown() then
            queueDetailsBtn._customFill = t.btnPrimary
            queueDetailsBtn._customBorder = t.accentColor
            queueDetailsBtn:SetText("Hide")
        else
            queueDetailsBtn._customFill = nil
            queueDetailsBtn._customBorder = t.accentColor
            queueDetailsBtn:SetText("Details >")
        end
        queueDetailsBtn:RefreshTheme()
    end

    if qRecipientsValFS then
        qRecipientsValFS:SetText(string.format("|cffe6e8ed%d alt%s|r", report.queuedCount, report.queuedCount == 1 and "" or "s"))
    end

    if qItemsValFS then
        if #report.breakdown == 0 then
            qItemsValFS:SetText("|cff8e939eNone selected|r")
        else
            local lines = {}
            local maxLines = math.min(#report.breakdown, 4)
            for i = 1, maxLines do
                local b = report.breakdown[i]
                local qHex = NS.QUALITY_COLORS[b.quality or 1] or "FFFFFF"
                table.insert(lines, string.format("|cffe6e8ed%dx|r |cff%s%s|r", b.needed, qHex, b.name))
            end
            if #report.breakdown > maxLines then
                table.insert(lines, string.format("|cff8e939e+%d more item(s)...|r", #report.breakdown - maxLines))
            end
            qItemsValFS:SetText(table.concat(lines, "\n"))
        end
    end

    if qStockValFS then
        qStockShortItems = {}
        if report.queuedCount == 0 then
            qStockValFS:SetText("")
        elseif report.allStockOk then
            qStockValFS:SetText("|cff6bd184Stock OK|r")
        else
            for i = 1, #report.breakdown do
                local b = report.breakdown[i]
                if not b.ok then
                    table.insert(qStockShortItems, b)
                end
            end
            qStockValFS:SetText("|cffe56666LOW STOCK|r")
        end
        if qStockHover then
            qStockHover:SetWidth(math.max(1, qStockValFS:GetStringWidth()))
        end
    end

    if qStatusValFS then
        if mState.mode == "IDLE" then
            local canStart, reason = NS.CanStartBatch()
            if canStart then
                qStatusValFS:SetText("|cff6bd184Ready to dispatch|r")
            elseif reason == NS.LOW_STOCK_REASON then
                qStatusValFS:SetText("|cffe56666" .. reason .. "|r")
            else
                qStatusValFS:SetText("|cffd9ba66" .. reason .. "|r")
            end
        elseif mState.mode == "PAUSED" then
            qStatusValFS:SetText("|cffe56666" .. mState.statusText .. "|r")
        else
            qStatusValFS:SetText("|cffd9ba66" .. mState.statusText .. "|r")
        end
    end

    if mState.mode == "IDLE" then
        local canStart, reason = NS.CanStartBatch()
        sendBtn:Show()
        if canStart then
            sendBtn:Enable()
            sendBtn:SetText(string.format("SEND IT! (%d Alt%s)", report.queuedCount, report.queuedCount == 1 and "" or "s"))
        else
            sendBtn:Disable()
            sendBtn:SetText(reason == NS.LOW_STOCK_REASON and "LOW STOCK" or reason)
        end
        retryBtn:Hide()
        skipBtn:Hide()
    elseif mState.mode == "PAUSED" then
        sendBtn:Hide()
        retryBtn:Show()
        skipBtn:Show()
    else
        sendBtn:Show()
        sendBtn:Enable()
        sendBtn:SetText("Pause Dispatch")
        retryBtn:Hide()
        skipBtn:Hide()
    end

    if qFooterFS then
        if report.isRunning then
            qFooterFS:SetText(string.format("|cff8e939eSent:|r %d/%d  |cff8e939e| Queued:|r %d", mState.totalSent or 0, #(mState.queue or {}), report.totalNeeded))
        else
            qFooterFS:SetText(string.format("|cff8e939eAlts:|r %d  |cff8e939e| Queued:|r %d items", report.queuedCount, report.totalNeeded))
        end
    end
end

RefreshAllBatchViews = function()
    RefreshDispatchStep()
    RefreshRosterStep()
    RefreshQueueReportStep()
    if NS.RefreshQueuePopout then
        NS.RefreshQueuePopout()
    end
end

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
                row.icon:SetTexture("Interface\Icons\INV_Misc_QuestionMark")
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
                row.icon:SetTexture(item.icon or GetItemIcon(item.id) or "Interface\Icons\INV_Misc_QuestionMark")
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
    local s = NS.GetSettings()
    mainFrame:ClearAllPoints()
    if s.dockToMail and MailFrame and MailFrame:IsShown() then
        mainFrame:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, 0)
    else
        local pos = s.windowPos or {}
        mainFrame:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or "CENTER", pos.x or 0, pos.y or 0)
    end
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
    hSub:SetText("|cff8e939e" .. subtitleText .. "|r")
end

local function BuildMainFrame()
    if mainFrame then return mainFrame end

    local t = NS.GetActiveTheme()
    local f = CreateFrame("Frame", "AlchemistsAnonymousMainFrame", UIParent)
    f:SetSize(880, 484)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("DIALOG")
    NS.ApplyThemedSurface(f, "window")
    f:Hide()

    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            self:StartMoving()
        end
    end)
    f:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
        local s = NS.GetSettings()
        if not (s.dockToMail and MailFrame and MailFrame:IsShown()) then
            local point, _, relPoint, xOfs, yOfs = self:GetPoint()
            s.windowPos = { point = point, relativePoint = relPoint, x = xOfs, y = yOfs }
        end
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

    local btnBatch = NS.CreateWoWButton(f, 136, 22, "Batch & Transmute", false)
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
    headerDivider:SetSize(848, 1)
    headerDivider:SetPoint("TOPLEFT", 16, -41)

    -- ================= TAB 1: BATCH & TRANSMUTE =================
    local batchPanel = CreateFrame("Frame", nil, f)
    batchPanel:SetPoint("TOPLEFT", 16, -48)
    batchPanel:SetPoint("BOTTOMRIGHT", -16, 16)
    tabPanels.batch = batchPanel

    -- Top Card: Quick Transmutes & Cooldowns
    local txBox = CreateFrame("Frame", nil, batchPanel)
    txBox:SetSize(848, 142)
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

    local gemIdx = 0
    local etX = 68
    for i = 1, #NS.TRANSMUTES do
        local recipe = NS.TRANSMUTES[i]
        local prof = recipe.profession or "Alchemy"
        if recipe.category == "Gem" then
            gemIdx = gemIdx + 1
            local col = (gemIdx - 1) % 3
            local row = math.floor((gemIdx - 1) / 3)
            local btnW = 254
            local btnX = 60 + (col * (btnW + 8))
            local btnY = -29 - (row * 32)

            local btn = NS.CreateWoWButton(txBox, btnW, 26, recipe.shortLabel, false)
            btn:SetPoint("TOPLEFT", btnX, btnY)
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
            local btn = NS.CreateWoWButton(txBox, 186, 26, recipe.shortLabel, false)
            btn:SetPoint("TOPLEFT", etX, -101)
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
            etX = etX + 196
        else
            local jcLbl = txBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            jcLbl:SetPoint("TOPLEFT", etX + 14, -107)
            jcLbl:SetText("|cff8e939eJC:|r")

            local btn = NS.CreateWoWButton(txBox, 176, 26, recipe.shortLabel, false)
            btn:SetPoint("TOPLEFT", etX + 42, -101)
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
            etX = etX + 226
        end
    end

    -- ================= STEP 1: DISPATCH ITEM (LEFT COLUMN) =================
    local step1Box = CreateFrame("Frame", nil, batchPanel)
    step1Box:SetSize(236, 270)
    step1Box:SetPoint("TOPLEFT", 0, -150)
    NS.ApplyThemedSurface(step1Box, "panel")
    CreateStepHeader(step1Box, 1, "STEP 1: DISPATCH ITEM", "SELECT ITEM & DEFAULT STACK")

    -- Drag-and-drop: dropping a bag item anywhere on Step 1 sets the dispatch item
    local function OnDispatchDrop()
        if NS.SelectDispatchItemFromCursor() then RefreshAllBatchViews() end
    end
    step1Box:EnableMouse(true)
    step1Box:SetScript("OnReceiveDrag", OnDispatchDrop)
    step1Box:SetScript("OnMouseUp", OnDispatchDrop)

    local listContainer = CreateFrame("Frame", nil, step1Box)
    listContainer:SetSize(216, 183)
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
        row:SetSize(208, 24)
        row:SetPoint("TOPLEFT", 4, -4 - ((i - 1) * 25))
        NS.ApplyThemedSurface(row, "row")

        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(14, 14)
        row.icon:SetPoint("LEFT", 5, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        row.nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.nameFS:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
        row.nameFS:SetWidth(134)
        row.nameFS:SetJustifyH("LEFT")

        row.cntFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.cntFS:SetPoint("RIGHT", -6, 0)
        row.cntFS:SetJustifyH("RIGHT")

        dispatchListRows[i] = row
    end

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
    arrow12:SetPoint("TOPLEFT", 240, -162)
    arrow12:SetText("|cff" .. t.headerGold .. ">|r")

    -- ================= STEP 2: ALT ROSTER (CENTER COLUMN) =================
    local step2Box = CreateFrame("Frame", nil, batchPanel)
    step2Box:SetSize(356, 270)
    step2Box:SetPoint("TOPLEFT", 252, -150)
    NS.ApplyThemedSurface(step2Box, "panel")
    CreateStepHeader(step2Box, 2, "STEP 2: ALT ROSTER", "CHECK ALTS & ADJUST QUANTITIES")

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
        GameTooltip:AddLine(string.format("Needed: %d (%d checked alt%s)", d.needed, d.altCount, d.altCount == 1 and "" or "s"), 0.85, 0.88, 0.92)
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
        row:SetSize(336, 20)
        row:SetPoint("TOPLEFT", 10, -58 - ((i - 1) * 22))
        NS.ApplyThemedSurface(row, "row")

        local chk = NS.CreateDarkCheckbox(row, "", function(checked)
            NS.ToggleAltEnabled(i, checked)
            RefreshAllBatchViews()
        end)
        chk:SetPoint("LEFT", 5, 0)
        row.check = chk

        local delBtn = CreateFrame("Button", nil, row)
        delBtn:SetSize(14, 16)
        delBtn:SetPoint("RIGHT", -3, 0)
        local delFS = delBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        delFS:SetPoint("CENTER")
        delFS:SetText("|cffd96b6bx|r")
        row.delBtn = delBtn

        local nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nameFS:SetPoint("LEFT", chk, "RIGHT", 5, 0)
        nameFS:SetWidth(68)
        nameFS:SetJustifyH("LEFT")
        nameFS:SetWordWrap(false)
        row.nameFS = nameFS

        local itemBtn = CreateFrame("Button", nil, row)
        itemBtn:SetPoint("LEFT", nameFS, "RIGHT", 3, 0)
        itemBtn:SetPoint("RIGHT", delBtn, "LEFT", -4, 0)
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

    addEditBox = NS.CreateDarkEditBox(step2Box, 178, 22, false)
    addEditBox:SetPoint("BOTTOMLEFT", 10, 9)
    addEditBox:SetScript("OnEnterPressed", function(self)
        local added = NS.AddMultipleAlts(self:GetText(), "Manual")
        if added > 0 then
            self:SetText("")
            RefreshAllBatchViews()
        end
        self:ClearFocus()
    end)

    local addBtn = NS.CreateWoWButton(step2Box, 56, 22, "+ Add", false)
    addBtn:SetPoint("LEFT", addEditBox, "RIGHT", 5, 0)
    addBtn:SetScript("OnClick", function()
        local added = NS.AddMultipleAlts(addEditBox:GetText(), "Manual")
        if added > 0 then
            addEditBox:SetText("")
            RefreshAllBatchViews()
        end
        addEditBox:ClearFocus()
    end)

    clearOverridesBtn = NS.CreateWoWButton(step2Box, 76, 22, "Reset Alts", false)
    clearOverridesBtn:SetPoint("BOTTOMRIGHT", -10, 9)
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
    arrow23:SetPoint("TOPLEFT", 612, -162)
    arrow23:SetText("|cff" .. t.headerGold .. ">|r")

    -- ================= STEP 3: MAIL QUEUE REPORT (RIGHT COLUMN) =================
    local step3Box = CreateFrame("Frame", nil, batchPanel)
    step3Box:SetSize(224, 270)
    step3Box:SetPoint("TOPRIGHT", 0, -150)
    NS.ApplyThemedSurface(step3Box, "panel")
    CreateStepHeader(step3Box, 3, "STEP 3: MAIL QUEUE REPORT", "REVIEW QUEUE & CLICK SEND")

    addSelectedQueueBtn = NS.CreateWoWButton(step3Box, 86, 22, "+ Queue (0)", true)
    addSelectedQueueBtn:SetPoint("TOPLEFT", 10, -37)
    addSelectedQueueBtn:SetScript("OnClick", function()
        if NS.AddSelectedAltsToQueue then
            NS.AddSelectedAltsToQueue()
            RefreshAllBatchViews()
        end
    end)
    addSelectedQueueBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Add Checked Alts to Queue", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Adds all checked alts from Step 2 (with their current item and stack sizes) into the Step 3 mail queue.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    addSelectedQueueBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    clearQueueBtn = NS.CreateWoWButton(step3Box, 46, 22, "Clear", false)
    clearQueueBtn:SetPoint("LEFT", addSelectedQueueBtn, "RIGHT", 4, 0)
    clearQueueBtn:SetScript("OnClick", function()
        if NS.ClearMailQueue then
            NS.ClearMailQueue()
            RefreshAllBatchViews()
        end
    end)
    clearQueueBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Clear Mail Queue", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Removes all staged recipients from the Step 3 mail queue.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    clearQueueBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    queueDetailsBtn = NS.CreateWoWButton(step3Box, 64, 22, "Details >", false)
    queueDetailsBtn:SetPoint("TOPRIGHT", -10, -37)
    queueDetailsBtn:SetScript("OnClick", function()
        if NS.ToggleQueuePopout then
            NS.ToggleQueuePopout(mainFrame)
            RefreshQueueReportStep()
        end
    end)
    queueDetailsBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Popout Detailed Mail Queue", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Opens a side window listing every queued recipient, item, quantity, and readiness status.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    queueDetailsBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local reportCard = CreateFrame("Frame", nil, step3Box)
    reportCard:SetSize(204, 144)
    reportCard:SetPoint("TOPLEFT", 10, -63)
    NS.ApplyThemedSurface(reportCard, "input")

    local r1Lbl = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r1Lbl:SetPoint("TOPLEFT", 8, -7)
    r1Lbl:SetText("|cff8e939eRecipients:|r")

    qRecipientsValFS = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qRecipientsValFS:SetPoint("TOPRIGHT", -8, -7)
    qRecipientsValFS:SetJustifyH("RIGHT")

    local div1 = reportCard:CreateTexture(nil, "ARTWORK")
    div1:SetTexture(t.subBorder[1], t.subBorder[2], t.subBorder[3], 0.65)
    div1:SetSize(188, 1)
    div1:SetPoint("TOPLEFT", 8, -22)

    local r2Lbl = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r2Lbl:SetPoint("TOPLEFT", 8, -27)
    r2Lbl:SetText("|cff8e939eTotal Items:|r")

    qItemsValFS = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qItemsValFS:SetPoint("TOPRIGHT", -8, -27)
    qItemsValFS:SetWidth(122)
    qItemsValFS:SetJustifyH("RIGHT")

    local div2 = reportCard:CreateTexture(nil, "ARTWORK")
    div2:SetTexture(t.subBorder[1], t.subBorder[2], t.subBorder[3], 0.65)
    div2:SetSize(188, 1)
    div2:SetPoint("TOPLEFT", 8, -80)

    qStockValFS = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qStockValFS:SetPoint("TOPLEFT", 8, -85)
    qStockValFS:SetJustifyH("LEFT")

    -- Hover area over the stock text: lists each short item when LOW STOCK
    qStockHover = CreateFrame("Frame", nil, reportCard)
    qStockHover:SetPoint("TOPLEFT", qStockValFS, "TOPLEFT", 0, 2)
    qStockHover:SetHeight(16)
    qStockHover:SetWidth(1)
    qStockHover:EnableMouse(true)
    qStockHover:SetScript("OnEnter", function(self)
        if not qStockShortItems or #qStockShortItems == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        for i = 1, #qStockShortItems do
            local b = qStockShortItems[i]
            local qHex = NS.QUALITY_COLORS[b.quality or 1] or "FFFFFF"
            GameTooltip:AddDoubleLine(
                string.format("|cff%s%s|r", qHex, b.name),
                string.format("|cffe6e8ed%d / %d|r |cffe56666(-%d)|r", b.have, b.needed, b.needed - b.have),
                1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine("Have / needed (short)", 0.56, 0.58, 0.62)
        GameTooltip:Show()
    end)
    qStockHover:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local r4Lbl = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r4Lbl:SetPoint("TOPLEFT", 8, -103)
    r4Lbl:SetText("|cff8e939eStatus:|r")

    qStatusValFS = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qStatusValFS:SetPoint("TOPLEFT", 50, -103)
    qStatusValFS:SetPoint("TOPRIGHT", -8, -103)
    qStatusValFS:SetHeight(36)
    qStatusValFS:SetJustifyH("RIGHT")
    qStatusValFS:SetJustifyV("TOP")

    sendBtn = NS.CreateWoWButton(step3Box, 204, 30, "SEND IT!", true)
    sendBtn:SetPoint("TOPLEFT", 10, -212)
    sendBtn:SetScript("OnClick", function()
        NS.StartOrToggleBatch()
        RefreshAllBatchViews()
    end)

    retryBtn = NS.CreateWoWButton(step3Box, 99, 30, "Retry Alt", true)
    retryBtn:SetPoint("TOPLEFT", 10, -212)
    retryBtn:SetScript("OnClick", function()
        NS.RetryCurrentAlt()
        RefreshAllBatchViews()
    end)
    retryBtn:Hide()

    skipBtn = NS.CreateWoWButton(step3Box, 99, 30, "Skip Alt", false)
    skipBtn:SetPoint("TOPRIGHT", -10, -212)
    skipBtn:SetScript("OnClick", function()
        NS.SkipCurrentAlt()
        RefreshAllBatchViews()
    end)
    skipBtn:Hide()

    qFooterFS = step3Box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qFooterFS:SetPoint("BOTTOMLEFT", 10, 10)
    qFooterFS:SetText("|cff8e939eAlts: 0 | Queued: 0 items|r")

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
        RefreshTransmutes()
        RefreshAllBatchViews()
    end
end)

NS.RegisterCallback("SET_MAIN_FRAME_SHOWN", function(show)
    local f = BuildMainFrame()
    if show then
        ApplyWindowPosition()
        f:Show()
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
    SelectTab(tabKey or "batch")
end)

NS.RegisterCallback("MAIL_OPENED", function()
    if NS.GetSettings().autoOpenMail then
        local f = BuildMainFrame()
        ApplyWindowPosition()
        f:Show()
        SelectTab("batch")
        if NS.EnsureSendMailTabOpen then
            NS.EnsureSendMailTabOpen()
        end
    end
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
    RefreshQueueReportStep()
end)

NS.RegisterCallback("WINDOW_POS_RESET", function()
    ApplyWindowPosition()
end)
