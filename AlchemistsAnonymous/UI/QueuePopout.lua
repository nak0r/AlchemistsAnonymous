local addonName, NS = ...

local popoutFrame, subtitleFS, footerFS, scrollHintFS, popoutClearBtn
local detailRows = {}
local detailOffset = 0
local VISIBLE_ROWS = 8
local MAX_ITEM_SLOTS = 12 -- matches the 12-attachment mail limit
local LIST_PAD = 6
local ROW_GAP = 3
local ROW_WIDTH = 300
local SB_WIDTH = 6
local SB_INSET = 4
local scrollBar
local RefreshQueuePopout

local function GetEntryItems(entry)
    if entry.items and #entry.items > 0 then
        local out = {}
        for k = 1, #entry.items do
            local it = entry.items[k]
            local itemID = it.itemID or entry.itemID
            table.insert(out, {
                itemID = itemID,
                itemName = it.itemName or entry.itemName,
                quality = it.quality or entry.quality or 1,
                stackSize = tonumber(it.stackSize) or 1,
                icon = it.icon or (itemID and GetItemIcon(itemID)) or entry.icon,
            })
        end
        return out
    end

    local itemID = entry.itemID
    return {
        {
            itemID = itemID,
            itemName = entry.itemName,
            quality = entry.quality or 1,
            stackSize = tonumber(entry.stackSize) or 1,
            icon = entry.icon or (itemID and GetItemIcon(itemID)),
        }
    }
end

local function GetEntryRowHeight(entry)
    return 22 + (math.min(#GetEntryItems(entry), MAX_ITEM_SLOTS) * 16)
end

local function RemoveSingleQueuedItem(recipientName, itemID)
    if not NS.RemoveQueuedItemForRecipient then return false end
    local removed = NS.RemoveQueuedItemForRecipient(recipientName, itemID)
    if removed then
        GameTooltip:Hide()
        if RefreshQueuePopout then
            RefreshQueuePopout()
        end
    end
    return removed
end

RefreshQueuePopout = function()
    if not popoutFrame or not popoutFrame:IsShown() then return end
    local report = NS.GetMailQueueReportData and NS.GetMailQueueReportData()
    if not report then return end

    local entries = report.entries or {}
    local total = #entries
    local availHeight = popoutFrame.listPanel:GetHeight() - (LIST_PAD * 2)

    -- Furthest offset at which the remaining entries still fill the panel
    local maxOffset, used, fitCount = 0, 0, 0
    for idx = total, 1, -1 do
        local h = GetEntryRowHeight(entries[idx]) + (fitCount > 0 and ROW_GAP or 0)
        if fitCount >= VISIBLE_ROWS or used + h > availHeight then
            maxOffset = idx
            break
        end
        used = used + h
        fitCount = fitCount + 1
    end
    if detailOffset > maxOffset then detailOffset = maxOffset end
    if detailOffset < 0 then detailOffset = 0 end
    local scrollable = maxOffset > 0
    local rowWidth = scrollable and (ROW_WIDTH - SB_WIDTH - SB_INSET) or ROW_WIDTH

    if subtitleFS then
        if report.isRunning then
            subtitleFS:SetText(string.format("|cffd9ba66ACTIVE MAIL QUEUE (%d)|r", total))
        else
            subtitleFS:SetText(string.format("|cff8e939ePENDING MAIL QUEUE (%d)|r", total))
        end
    end

    local prevRow = nil
    local usedHeight = 0
    local visibleCount = 0
    local panelFull = false
    for i = 1, VISIBLE_ROWS do
        local row = detailRows[i]
        local entry = entries[i + detailOffset]
        if entry and not panelFull then
            local needed = GetEntryRowHeight(entry) + (i > 1 and ROW_GAP or 0)
            if usedHeight + needed > availHeight then
                panelFull = true
            else
                usedHeight = usedHeight + needed
                visibleCount = visibleCount + 1
            end
        end
        if panelFull then entry = nil end
        row:ClearAllPoints()
        if i == 1 then
            row:SetPoint("TOPLEFT", popoutFrame.listPanel, "TOPLEFT", LIST_PAD, -LIST_PAD)
        else
            row:SetPoint("TOPLEFT", prevRow, "BOTTOMLEFT", 0, -ROW_GAP)
        end
        prevRow = row
        row:SetWidth(rowWidth)

        if entry then
            row:Show()
            NS.ApplyThemedSurface(row, "row")

            local classHex = (entry.classFile and NS.CLASS_COLORS[entry.classFile]) or "E6E8ED"
            row.headerFS:SetText(string.format("|cff%s%s|r", classHex, entry.name))
            row.statusFS:SetText(string.format("|cff%s[%s]|r", entry.statusHex, entry.statusText))

            local items = GetEntryItems(entry)
            local shownCount = math.min(#items, MAX_ITEM_SLOTS)
            local recipientName = entry.name
            local entryIndex = i + detailOffset

            for k = 1, MAX_ITEM_SLOTS do
                local itemSlot = row.itemSlots[k]
                if k <= shownCount then
                    local it = items[k]
                    local iQHex = NS.QUALITY_COLORS[it.quality or 1] or "FFFFFF"
                    itemSlot:Show()
                    itemSlot:ClearAllPoints()
                    itemSlot:SetPoint("TOPLEFT", row.headerFS, "BOTTOMLEFT", 6, -3 - ((k - 1) * 16))

                    if not report.isRunning then
                        itemSlot.removeBtn:Show()
                        itemSlot.removeBtn:SetScript("OnClick", function()
                            RemoveSingleQueuedItem(recipientName, it.itemID)
                        end)
                        itemSlot.icon:ClearAllPoints()
                        itemSlot.icon:SetPoint("LEFT", itemSlot.removeBtn, "RIGHT", 6, 0)
                    else
                        itemSlot.removeBtn:Hide()
                        itemSlot.icon:ClearAllPoints()
                        itemSlot.icon:SetPoint("LEFT", 0, 0)
                    end

                    itemSlot.icon:SetTexture(it.icon)
                    local short = entry.shortByItem and entry.shortByItem[it.itemID]
                    local shortTxt = (short and short > 0) and string.format("  |cffe56666(%d short)|r", short) or ""
                    itemSlot.labelFS:SetText(string.format("|cff%s%s|r |cff8e939ex|r |cffe6e8ed%d|r%s", iQHex, it.itemName, it.stackSize, shortTxt))

                    itemSlot:SetScript("OnMouseUp", function(self, btn)
                        if btn == "RightButton" and not report.isRunning then
                            RemoveSingleQueuedItem(recipientName, it.itemID)
                        end
                    end)
                else
                    itemSlot:Hide()
                end
            end

            row:SetHeight(GetEntryRowHeight(entry))

            row:SetScript("OnMouseUp", function(self, btn)
                if btn == "RightButton" and not report.isRunning and NS.RemoveStagedQueueRecipient then
                    NS.RemoveStagedQueueRecipient(recipientName)
                    RefreshQueuePopout()
                elseif btn == "RightButton" and not report.isRunning and NS.RemoveStagedQueueIndex then
                    NS.RemoveStagedQueueIndex(entryIndex)
                    RefreshQueuePopout()
                end
            end)
            row:SetScript("OnEnter", function(self)
                local curT = NS.GetActiveTheme()
                self:SetSurfaceFill(curT.btnNormalHi[1], curT.btnNormalHi[2], curT.btnNormalHi[3], 0.96)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(entry.name .. " — Queued Mailing", 0.92, 0.84, 0.52)
                if #items > 1 then
                    GameTooltip:AddLine("Items (same mail):", 0.85, 0.88, 0.92)
                    for k = 1, #items do
                        local it = items[k]
                        GameTooltip:AddLine(string.format("  • %s x%d", it.itemName, it.stackSize), 0.85, 0.88, 0.92)
                    end
                else
                    local it = items[1]
                    GameTooltip:AddLine(string.format("Item: %s x%d", it.itemName, it.stackSize), 0.85, 0.88, 0.92)
                end
                if not report.isRunning and not entry.stockOk then
                    GameTooltip:AddLine("Short = not enough left in bags after the alts above this one are mailed.", 0.90, 0.40, 0.40, true)
                end
                if not report.isRunning then
                    if #items > 1 then
                        GameTooltip:AddLine("Click [x] or Right-click item: Remove item", 0.90, 0.70, 0.45)
                    end
                    GameTooltip:AddLine("Right-click row: Remove recipient", 0.90, 0.55, 0.45)
                end
                local cdInfo = NS.GetCharacterCooldowns and NS.GetCharacterCooldowns(entry.name)
                if cdInfo and cdInfo.hasData then
                    local txStr = cdInfo.transmuteOnCD and NS.FormatCooldown(cdInfo.transmuteRem) or (cdInfo.transmuteUnverified and "Ready?" or "Ready")
                    local ipStr = cdInfo.icyPrismOnCD and NS.FormatCooldown(cdInfo.icyPrismRem) or (cdInfo.icyPrismUnverified and "Ready?" or "Ready")
                    GameTooltip:AddLine("Transmute CD: " .. txStr .. " | Icy Prism CD: " .. ipStr, 0.75, 0.78, 0.84)
                end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function(self)
                GameTooltip:Hide()
                local curT = NS.GetActiveTheme()
                self:SetSurfaceFill(curT.rowColor[1], curT.rowColor[2], curT.rowColor[3], 0.85)
            end)
        else
            row:Hide()
            row:SetHeight(24)
        end
    end

    if scrollBar then
        scrollBar:SetScrollState(detailOffset, maxOffset, visibleCount, total)
    end

    if scrollHintFS then
        if visibleCount < total then
            scrollHintFS:SetText(string.format("|cff8e939e%d-%d/%d (Scroll)|r", detailOffset + 1, detailOffset + visibleCount, total))
        else
            scrollHintFS:SetText("")
        end
    end

    if popoutClearBtn then
        if not report.isRunning and total > 0 then
            popoutClearBtn:Enable()
        else
            popoutClearBtn:Disable()
        end
    end

    if footerFS then
        if total == 0 then
            footerFS:SetText("|cff8e939e0 Alts Queued • Click + Queue in Step 2|r")
        elseif report.allStockOk then
            footerFS:SetText(string.format("|cff8e939e%d Alts Queued|r  •  |cff6bd184Stock OK|r", total))
        else
            footerFS:SetText(string.format("|cff8e939e%d Alts Queued|r  •  |cffe56666Short|r", total))
        end
    end
end

local function BuildQueuePopout(anchorParent)
    if popoutFrame then return popoutFrame end

    local t = NS.GetActiveTheme()
    local p = CreateFrame("Frame", "AlchemistsAnonymousQueuePopout", UIParent)
    p:SetSize(336, 468)
    p:SetMovable(true)
    p:EnableMouse(true)
    p:EnableMouseWheel(true)
    p:SetClampedToScreen(true)
    p:SetFrameStrata("DIALOG")
    NS.RegisterWindow(p)
    p._aaAttached = true -- opens beside the main window and follows it
    NS.ApplyThemedSurface(p, "window", t.bgColor, t.accentColor)
    p:Hide()

    p:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            self:StartMoving()
        end
    end)
    p:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
    end)
    p:SetScript("OnMouseWheel", function(self, delta)
        detailOffset = detailOffset - delta
        RefreshQueuePopout()
    end)

    local titleFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleFS:SetPoint("TOPLEFT", 14, -12)
    titleFS:SetText("|cff" .. t.headerGold .. "MAIL QUEUE DETAILS|r")
    p.titleFS = titleFS

    local closeBtn = NS.CreateWoWButton(p, 20, 20, "x", false)
    closeBtn:SetPoint("TOPRIGHT", -10, -10)
    closeBtn._customFill = { 0, 0, 0, 0 }
    closeBtn._customBorder = { 0, 0, 0, 0 }
    closeBtn:RefreshTheme()
    closeBtn:SetScript("OnClick", function()
        p:Hide()
        NS.FireCallback("QUEUE_POPOUT_CHANGED", false)
    end)

    local div = p:CreateTexture(nil, "ARTWORK")
    div:SetTexture(t.borderColor[1], t.borderColor[2], t.borderColor[3], 0.9)
    div:SetSize(312, 1)
    div:SetPoint("TOPLEFT", 12, -34)
    p.div = div

    scrollHintFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    scrollHintFS:SetPoint("TOPRIGHT", -14, -42)
    scrollHintFS:SetJustifyH("RIGHT")
    scrollHintFS:SetText("")

    subtitleFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    subtitleFS:SetPoint("TOPLEFT", 14, -42)
    subtitleFS:SetPoint("RIGHT", scrollHintFS, "LEFT", -8, 0)
    subtitleFS:SetJustifyH("LEFT")
    subtitleFS:SetWordWrap(false)
    subtitleFS:SetText("|cff8e939ePENDING MAIL QUEUE (0)|r")

    local listPanel = CreateFrame("Frame", nil, p)
    listPanel:SetSize(312, 368)
    listPanel:SetPoint("TOPLEFT", 12, -60)
    NS.ApplyThemedSurface(listPanel, "panel")
    p.listPanel = listPanel

    for i = 1, VISIBLE_ROWS do
        local row = CreateFrame("Frame", nil, listPanel)
        row:SetSize(ROW_WIDTH, 24)
        row:EnableMouse(true)
        NS.ApplyThemedSurface(row, "row")

        row.headerFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.headerFS:SetPoint("TOPLEFT", 6, -5)
        row.headerFS:SetJustifyH("LEFT")
        row.headerFS:SetWordWrap(false)

        row.statusFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.statusFS:SetPoint("TOPRIGHT", -6, -5)
        row.statusFS:SetJustifyH("RIGHT")
        row.statusFS:SetWordWrap(false)

        row.itemSlots = {}
        for k = 1, MAX_ITEM_SLOTS do
            local slotFrame = CreateFrame("Frame", nil, row)
            slotFrame:SetSize(250, 14)
            slotFrame:SetPoint("TOPLEFT", row.headerFS, "BOTTOMLEFT", 6, -3 - ((k - 1) * 16))
            slotFrame:EnableMouse(true)

            local rmBtn = CreateFrame("Button", nil, slotFrame)
            rmBtn:SetSize(12, 12)
            rmBtn:SetPoint("LEFT", 0, 0)
            rmBtn:RegisterForClicks("LeftButtonUp")
            local rmFS = rmBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            rmFS:SetPoint("CENTER", 0, 0)
            rmFS:SetText("|cffe56666x|r")
            rmBtn.fs = rmFS
            rmBtn:SetScript("OnEnter", function(btnSelf)
                btnSelf.fs:SetText("|cffff8888x|r")
            end)
            rmBtn:SetScript("OnLeave", function(btnSelf)
                btnSelf.fs:SetText("|cffe56666x|r")
            end)
            slotFrame.removeBtn = rmBtn

            slotFrame.icon = slotFrame:CreateTexture(nil, "ARTWORK")
            slotFrame.icon:SetSize(12, 12)
            slotFrame.icon:SetPoint("LEFT", rmBtn, "RIGHT", 6, 0)
            slotFrame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

            slotFrame.labelFS = slotFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            slotFrame.labelFS:SetPoint("LEFT", slotFrame.icon, "RIGHT", 4, 0)
            slotFrame.labelFS:SetJustifyH("LEFT")
            slotFrame.labelFS:SetWordWrap(false)

            slotFrame:Hide()
            row.itemSlots[k] = slotFrame
        end

        detailRows[i] = row
    end

    scrollBar = NS.CreateFlatScrollbar(listPanel, SB_WIDTH, listPanel:GetHeight() - (LIST_PAD * 2), function(newOffset)
        detailOffset = newOffset
        RefreshQueuePopout()
    end)
    scrollBar:SetPoint("TOPRIGHT", -SB_INSET, -LIST_PAD)

    footerFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    footerFS:SetPoint("BOTTOMLEFT", 14, 14)
    footerFS:SetText("|cff8e939e0 Alts Queued|r")

    popoutClearBtn = NS.CreateWoWButton(p, 74, 20, "Clear Queue", false)
    popoutClearBtn:SetPoint("BOTTOMRIGHT", -12, 10)
    popoutClearBtn:SetScript("OnClick", function()
        if NS.ClearMailQueue then
            NS.ClearMailQueue()
            RefreshQueuePopout()
        end
    end)

    popoutFrame = p
    return p
end

function NS.IsQueuePopoutShown()
    return popoutFrame and popoutFrame:IsShown() or false
end

function NS.SetQueuePopoutShown(show, anchorParent)
    local p = BuildQueuePopout(anchorParent)
    if show then
        local t = NS.GetActiveTheme()
        NS.ApplyThemedSurface(p, "window", t.bgColor, t.accentColor)
        if p.titleFS then
            p.titleFS:SetText("|cff" .. t.headerGold .. "MAIL QUEUE DETAILS|r")
        end
        if p.div then
            p.div:SetTexture(t.borderColor[1], t.borderColor[2], t.borderColor[3], 0.9)
        end
        if anchorParent and anchorParent:IsShown() then
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", anchorParent, "TOPRIGHT", 6, 0)
        end
        detailOffset = 0
        p:Show()
        if anchorParent and anchorParent:IsShown() then
            NS.PlaceWindowClear(p, { attachTo = anchorParent })
        else
            NS.PlaceWindowClear(p)
        end
        RefreshQueuePopout()
    else
        p:Hide()
    end
    NS.FireCallback("QUEUE_POPOUT_CHANGED", p:IsShown())
end

function NS.ToggleQueuePopout(anchorParent)
    NS.SetQueuePopoutShown(not NS.IsQueuePopoutShown(), anchorParent)
end

NS.RefreshQueuePopout = RefreshQueuePopout

NS.RegisterCallback("ROSTER_CHANGED", RefreshQueuePopout)
NS.RegisterCallback("DISPATCH_ITEM_CHANGED", RefreshQueuePopout)
NS.RegisterCallback("BAGS_CHANGED", RefreshQueuePopout)
NS.RegisterCallback("MAILER_STATE_CHANGED", RefreshQueuePopout)
NS.RegisterCallback("COOLDOWNS_UPDATED", RefreshQueuePopout)
NS.RegisterCallback("THEME_CHANGED", function()
    if not popoutFrame then return end
    local t = NS.GetActiveTheme()
    NS.ApplyThemedSurface(popoutFrame, "window", t.bgColor, t.accentColor)
    if popoutFrame.titleFS then
        popoutFrame.titleFS:SetText("|cff" .. t.headerGold .. "MAIL QUEUE DETAILS|r")
    end
    if popoutFrame.div then
        popoutFrame.div:SetTexture(t.borderColor[1], t.borderColor[2], t.borderColor[3], 0.9)
    end
    RefreshQueuePopout()
end)
