local addonName, NS = ...

-- ---------------------------------------------------------------------------
-- Mail queue report (Step 3): Clear / Details, the report card, Send / Retry /
-- Skip and the footer. Shared by Step 3 in the main window and the Quick Mail
-- panel, so both always show the same thing.
-- ---------------------------------------------------------------------------
local ITEM_LINES = 4
local reports = {}

local function AfterAction()
    if NS.RefreshAllBatchViews then
        NS.RefreshAllBatchViews()
    else
        NS.RefreshQueueReports()
    end
end

-- Builds the report inside `box` (224 x 270, top 37px left for a header).
-- anchor: the window the Details popout opens beside.
function NS.CreateQueueReport(box, anchor)
    local t = NS.GetActiveTheme()
    local R = { box = box, anchor = anchor, itemLines = {}, shortItems = {} }

    R.clearBtn = NS.CreateWoWButton(box, 60, 22, "Clear", false)
    R.clearBtn:SetPoint("TOPLEFT", 10, -37)
    R.clearBtn:SetScript("OnClick", function()
        if NS.ClearMailQueue then
            NS.ClearMailQueue()
            AfterAction()
        end
    end)
    R.clearBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Clear Mail Queue", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Removes all staged recipients from the Step 3 mail queue.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    R.clearBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    R.detailsBtn = NS.CreateWoWButton(box, 64, 22, "Details >", false)
    R.detailsBtn:SetPoint("TOPRIGHT", -10, -37)
    R.detailsBtn:SetScript("OnClick", function()
        if NS.ToggleQueuePopout then
            NS.ToggleQueuePopout(R.anchor or box)
            NS.RefreshQueueReports()
        end
    end)
    R.detailsBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Popout Detailed Mail Queue", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Opens a side window listing every queued recipient, item, quantity, and readiness status.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    R.detailsBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local reportCard = CreateFrame("Frame", nil, box)
    reportCard:SetSize(204, 144)
    reportCard:SetPoint("TOPLEFT", 10, -63)
    NS.ApplyThemedSurface(reportCard, "input")

    local r1Lbl = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r1Lbl:SetPoint("TOPLEFT", 8, -7)
    r1Lbl:SetText("|cff8e939eRecipients:|r")

    R.recipientsFS = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    R.recipientsFS:SetPoint("TOPRIGHT", -8, -7)
    R.recipientsFS:SetJustifyH("RIGHT")

    local div1 = reportCard:CreateTexture(nil, "ARTWORK")
    div1:SetTexture(t.subBorder[1], t.subBorder[2], t.subBorder[3], 0.65)
    div1:SetSize(188, 1)
    div1:SetPoint("TOPLEFT", 8, -22)

    local r2Lbl = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r2Lbl:SetPoint("TOPLEFT", 8, -27)
    r2Lbl:SetText("|cff8e939eTotal Items:|r")

    R.itemsFS = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    R.itemsFS:SetPoint("TOPRIGHT", -8, -27)
    R.itemsFS:SetJustifyH("RIGHT")

    -- One single-line row per item (fixed height so long names truncate, never wrap)
    for i = 1, ITEM_LINES do
        local y = -41 - ((i - 1) * 12)
        local nameFS = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nameFS:SetPoint("TOPLEFT", 14, y)
        nameFS:SetSize(130, 12)
        nameFS:SetJustifyH("LEFT")
        local cntFS = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        cntFS:SetPoint("TOPRIGHT", -8, y)
        cntFS:SetSize(50, 12)
        cntFS:SetJustifyH("RIGHT")
        R.itemLines[i] = { name = nameFS, count = cntFS }
    end

    local div2 = reportCard:CreateTexture(nil, "ARTWORK")
    div2:SetTexture(t.subBorder[1], t.subBorder[2], t.subBorder[3], 0.65)
    div2:SetSize(188, 1)
    div2:SetPoint("TOPLEFT", 8, -93)

    local r4Lbl = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r4Lbl:SetPoint("TOPLEFT", 8, -99)
    r4Lbl:SetText("|cff8e939eStatus:|r")

    R.statusFS = reportCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    R.statusFS:SetPoint("TOPLEFT", 50, -99)
    R.statusFS:SetPoint("TOPRIGHT", -8, -99)
    R.statusFS:SetHeight(36)
    R.statusFS:SetJustifyH("RIGHT")
    R.statusFS:SetJustifyV("TOP")

    -- 3. Hovering the status lists each short item when it reads Low stock
    R.stockHover = CreateFrame("Frame", nil, reportCard)
    R.stockHover:SetAllPoints(R.statusFS)
    R.stockHover:EnableMouse(true)
    R.stockHover:SetScript("OnEnter", function(self)
        if not R.shortItems or #R.shortItems == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Low Stock", 0.92, 0.84, 0.52)
        for i = 1, #R.shortItems do
            local b = R.shortItems[i]
            local qHex = NS.QUALITY_COLORS[b.quality or 1] or "FFFFFF"
            GameTooltip:AddDoubleLine(
                string.format("|cff%s%s|r", qHex, b.name),
                string.format("|cffe6e8ed%d / %d|r |cffe56666(-%d)|r", b.have, b.needed, b.needed - b.have),
                1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine("Have / needed (short)", 0.56, 0.58, 0.62)
        GameTooltip:Show()
    end)
    R.stockHover:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    R.sendBtn = NS.CreateWoWButton(box, 204, 30, "SEND IT!", true)
    R.sendBtn:SetPoint("TOPLEFT", 10, -212)
    R.sendBtn:SetScript("OnClick", function()
        NS.StartOrToggleBatch()
        AfterAction()
    end)

    R.retryBtn = NS.CreateWoWButton(box, 99, 30, "Retry Alt", true)
    R.retryBtn:SetPoint("TOPLEFT", 10, -212)
    R.retryBtn:SetScript("OnClick", function()
        NS.RetryCurrentAlt()
        AfterAction()
    end)
    R.retryBtn:Hide()

    R.skipBtn = NS.CreateWoWButton(box, 99, 30, "Skip Alt", false)
    R.skipBtn:SetPoint("TOPRIGHT", -10, -212)
    R.skipBtn:SetScript("OnClick", function()
        NS.SkipCurrentAlt()
        AfterAction()
    end)
    R.skipBtn:Hide()

    R.footerFS = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    R.footerFS:SetPoint("BOTTOMLEFT", 10, 10)
    R.footerFS:SetText("|cff8e939eAlts: 0 | Queued: 0 items|r")


    function R:Refresh()
        if not box:IsVisible() then return end
        local t = NS.GetActiveTheme()
        local report = NS.GetMailQueueReportData and NS.GetMailQueueReportData()
        if not report then return end
        local mState = NS.GetMailerState()

        if R.clearBtn then
            if mState.mode == "IDLE" and (report.queuedCount or 0) > 0 then
                R.clearBtn:Enable()
            else
                R.clearBtn:Disable()
            end
        end

        if R.detailsBtn then
            if NS.IsQueuePopoutShown and NS.IsQueuePopoutShown() then
                R.detailsBtn._customFill = t.btnPrimary
                R.detailsBtn._customBorder = t.accentColor
                R.detailsBtn:SetText("Hide")
            else
                R.detailsBtn._customFill = nil
                R.detailsBtn._customBorder = t.accentColor
                R.detailsBtn:SetText("Details >")
            end
            R.detailsBtn:RefreshTheme()
        end

        if R.recipientsFS then
            R.recipientsFS:SetText(string.format("|cffe6e8ed%d alt%s|r", report.queuedCount, report.queuedCount == 1 and "" or "s"))
        end

        if R.itemsFS then
            local n = #report.breakdown
            local total = 0
            for i = 1, n do total = total + (report.breakdown[i].needed or 0) end
            if n == 0 then
                R.itemsFS:SetText("|cff8e939eNone selected|r")
            else
                R.itemsFS:SetText(string.format("|cffe6e8ed%d|r", total))
            end
            -- Last line becomes "+N more" when there are more items than lines
            local shown = (n > ITEM_LINES) and (ITEM_LINES - 1) or n
            for i = 1, ITEM_LINES do
                local line = R.itemLines[i]
                if line then
                    if i <= shown then
                        local b = report.breakdown[i]
                        local qHex = NS.QUALITY_COLORS[b.quality or 1] or "FFFFFF"
                        line.name:SetText(string.format("|cff%s%s|r", qHex, b.name))
                        line.count:SetText(string.format("|cffe6e8ed%dx|r", b.needed))
                    elseif i == shown + 1 and n > ITEM_LINES then
                        line.name:SetText(string.format("|cff8e939e+%d more item(s)|r", n - shown))
                        line.count:SetText("")
                    else
                        line.name:SetText("")
                        line.count:SetText("")
                    end
                end
            end
        end

        R.shortItems = {}
        if mState.mode == "IDLE" and report.queuedCount > 0 and not report.allStockOk then
            for i = 1, #report.breakdown do
                local b = report.breakdown[i]
                if not b.ok then
                    table.insert(R.shortItems, b)
                end
            end
        end

        if R.statusFS then
            if mState.mode == "IDLE" then
                local canStart, reason = NS.CanStartBatch()
                if canStart then
                    R.statusFS:SetText("|cff6bd184Ready to dispatch|r")
                elseif reason == NS.LOW_STOCK_REASON then
                    R.statusFS:SetText("|cffe56666" .. reason .. "|r")
                else
                    R.statusFS:SetText("|cffd9ba66" .. reason .. "|r")
                end
            elseif mState.mode == "PAUSED" then
                R.statusFS:SetText("|cffe56666" .. mState.statusText .. "|r")
            else
                R.statusFS:SetText("|cffd9ba66" .. mState.statusText .. "|r")
            end
        end

        if mState.mode == "IDLE" then
            local canStart, reason = NS.CanStartBatch()
            R.sendBtn:Show()
            if canStart then
                R.sendBtn:Enable()
                R.sendBtn:SetText(string.format("SEND IT! (%d Alt%s)", report.queuedCount, report.queuedCount == 1 and "" or "s"))
            else
                R.sendBtn:Disable()
                R.sendBtn:SetText(reason == NS.LOW_STOCK_REASON and "LOW STOCK" or reason)
            end
            R.retryBtn:Hide()
            R.skipBtn:Hide()
        elseif mState.mode == "PAUSED" then
            R.sendBtn:Hide()
            R.retryBtn:Show()
            R.skipBtn:Show()
        else
            R.sendBtn:Show()
            R.sendBtn:Enable()
            R.sendBtn:SetText("Pause Dispatch")
            R.retryBtn:Hide()
            R.skipBtn:Hide()
        end

        if R.footerFS then
            if report.isRunning then
                R.footerFS:SetText(string.format("|cff8e939eSent:|r %d/%d  |cff8e939e| Queued:|r %d", mState.totalSent or 0, #(mState.queue or {}), report.totalNeeded))
            else
                R.footerFS:SetText(string.format("|cff8e939eAlts:|r %d  |cff8e939e| Queued:|r %d items", report.queuedCount, report.totalNeeded))
            end
        end
    end

    table.insert(reports, R)
    return R
end

function NS.RefreshQueueReports()
    for i = 1, #reports do
        reports[i]:Refresh()
    end
end
