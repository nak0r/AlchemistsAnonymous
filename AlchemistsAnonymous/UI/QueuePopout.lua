local addonName, NS = ...

local popoutFrame, subtitleFS, footerFS, scrollHintFS, popoutClearBtn
local detailRows = {}
local detailOffset = 0
local VISIBLE_ROWS = 14

local function RefreshQueuePopout()
    if not popoutFrame or not popoutFrame:IsShown() then return end
    local t = NS.GetActiveTheme()
    local report = NS.GetMailQueueReportData and NS.GetMailQueueReportData()
    if not report then return end

    local entries = report.entries or {}
    local total = #entries
    local maxOffset = math.max(0, total - VISIBLE_ROWS)
    if detailOffset > maxOffset then detailOffset = maxOffset end
    if detailOffset < 0 then detailOffset = 0 end

    if subtitleFS then
        if report.isRunning then
            subtitleFS:SetText(string.format("|cffd9ba66ACTIVE MAIL QUEUE (%d RECIPIENTS)|r", total))
        else
            subtitleFS:SetText(string.format("|cff8e939ePENDING MAIL QUEUE (%d RECIPIENTS)|r", total))
        end
    end

    for i = 1, VISIBLE_ROWS do
        local row = detailRows[i]
        local entry = entries[i + detailOffset]
        if entry then
            row:Show()
            NS.ApplyThemedSurface(row, "row")
            row.icon:SetTexture(entry.icon)

            local classHex = (entry.classFile and NS.CLASS_COLORS[entry.classFile]) or "E6E8ED"
            local qHex = NS.QUALITY_COLORS[entry.quality or 1] or "FFFFFF"
            row.mainFS:SetText(string.format(
                "|cff%s%s|r |cff8e939e—|r |cff%s%s|r |cffe6e8edx%d|r",
                classHex, entry.name, qHex, entry.itemName, entry.stackSize
            ))
            row.statusFS:SetText(string.format("|cff%s[%s]|r", entry.statusHex, entry.statusText))

            local entryIndex = i + detailOffset
            row:SetScript("OnMouseUp", function(self, btn)
                if btn == "RightButton" and not report.isRunning and NS.RemoveStagedQueueIndex then
                    NS.RemoveStagedQueueIndex(entryIndex)
                    RefreshQueuePopout()
                end
            end)
            row:SetScript("OnEnter", function(self)
                local curT = NS.GetActiveTheme()
                self:SetSurfaceFill(curT.btnNormalHi[1], curT.btnNormalHi[2], curT.btnNormalHi[3], 0.96)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(entry.name .. " — Queued Mailing", 0.92, 0.84, 0.52)
                GameTooltip:AddLine(string.format("Item: %s x%d", entry.itemName, entry.stackSize), 0.85, 0.88, 0.92)
                GameTooltip:AddLine(string.format("In Bags: %d", entry.bagCount), entry.stockOk and 0.42 or 0.90, entry.stockOk and 0.85 or 0.40, entry.stockOk and 0.52 or 0.40)
                if not report.isRunning then
                    GameTooltip:AddLine("Right-click: Remove from queue", 0.90, 0.55, 0.45)
                end
                local cdInfo = NS.GetCharacterCooldowns and NS.GetCharacterCooldowns(entry.name)
                if cdInfo and cdInfo.hasData then
                    local txStr = cdInfo.transmuteOnCD and NS.FormatCooldown(cdInfo.transmuteRem) or "Ready"
                    local ipStr = cdInfo.icyPrismOnCD and NS.FormatCooldown(cdInfo.icyPrismRem) or "Ready"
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
        end
    end

    if scrollHintFS then
        if total > VISIBLE_ROWS then
            scrollHintFS:SetText(string.format("|cff8e939e%d-%d/%d (Scroll)|r", detailOffset + 1, math.min(total, detailOffset + VISIBLE_ROWS), total))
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
            footerFS:SetText("|cff8e939e0 Alts Queued • Click + Queue in Step 3|r")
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

    subtitleFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    subtitleFS:SetPoint("TOPLEFT", 14, -42)
    subtitleFS:SetText("|cff8e939ePENDING MAIL QUEUE (0 RECIPIENTS)|r")

    scrollHintFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    scrollHintFS:SetPoint("TOPRIGHT", -14, -42)
    scrollHintFS:SetText("")

    local listPanel = CreateFrame("Frame", nil, p)
    listPanel:SetSize(312, 368)
    listPanel:SetPoint("TOPLEFT", 12, -60)
    NS.ApplyThemedSurface(listPanel, "panel")
    p.listPanel = listPanel

    for i = 1, VISIBLE_ROWS do
        local row = CreateFrame("Frame", nil, listPanel)
        row:SetSize(300, 23)
        row:SetPoint("TOPLEFT", 6, -6 - ((i - 1) * 25))
        row:EnableMouse(true)
        NS.ApplyThemedSurface(row, "row")

        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(14, 14)
        row.icon:SetPoint("LEFT", 5, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        row.mainFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.mainFS:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
        row.mainFS:SetWidth(180)
        row.mainFS:SetJustifyH("LEFT")

        row.statusFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.statusFS:SetPoint("RIGHT", -6, 0)
        row.statusFS:SetJustifyH("RIGHT")

        detailRows[i] = row
    end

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
