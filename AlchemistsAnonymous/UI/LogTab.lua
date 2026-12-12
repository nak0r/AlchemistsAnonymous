local addonName, NS = ...

local logPanel, summaryFS, filterBox, clearBtn, scrollHintFS, rowFrames = nil, nil, nil, nil, nil, {}
local logOffset = 0
local LOG_VISIBLE_ROWS = 15 -- fills the tab down to the scroll hint
local logScrollBar

local function FormatHistoryItemText(entry)
    local items = NS.GetHistoryEntryItems and NS.GetHistoryEntryItems(entry) or {}
    if #items <= 1 then
        local it = items[1]
        local itemID = (it and it.itemID) or entry.itemID or NS.SCARLET_RUBY_ID
        local itemName = (it and it.itemName) or entry.item or NS.SCARLET_RUBY_NAME
        local amount = (it and it.amount) or entry.amount or 0
        local cat = NS.GetCatalogEntry and NS.GetCatalogEntry(itemID)
        local qHex = NS.QUALITY_COLORS[(it and it.quality) or (cat and cat.quality) or 1] or "0070DD"
        return string.format("|cff%s%s|r |cff6bd184x%d|r", qHex, itemName, amount), false, items
    end

    local segments = {}
    for i = 1, #items do
        local it = items[i]
        local cat = NS.GetCatalogEntry and NS.GetCatalogEntry(it.itemID)
        local qHex = NS.QUALITY_COLORS[it.quality or (cat and cat.quality) or 1] or "0070DD"
        table.insert(segments, string.format("|cff%s%s|r |cff6bd184x%d|r", qHex, it.itemName, it.amount))
    end
    local combined = table.concat(segments, "|cff8e939e, |r")
    local badge = string.format("|cffffd100[%d-item mail]|r ", #items)
    return badge .. combined, true, items
end

function NS.RefreshHistoryTab()
    if not logPanel or not logPanel:IsShown() then return end
    local todayC, weekC, allC = NS.GetHistorySummary()
    summaryFS:SetText(string.format(
        "|cffb4b8c2Items Sent:|r  Today: |cff6bd184%d|r  |  7 Days: |cffd9ba66%d|r  |  Total: |cffe6e8ed%d|r",
        todayC, weekC, allC
    ))

    local entries = NS.GetFilteredHistory(filterBox and filterBox:GetText() or "")
    local totalEntries = #entries
    local maxOffset = math.max(0, totalEntries - LOG_VISIBLE_ROWS)
    if logOffset > maxOffset then logOffset = maxOffset end
    if logOffset < 0 then logOffset = 0 end

    for i = 1, LOG_VISIBLE_ROWS do
        local row = rowFrames[i]
        local e = entries[i + logOffset]
        if e then
            row:Show()
            local dt = date("%Y-%m-%d %H:%M", e.ts or time())
            row.timeFS:SetText("|cff8e939e" .. dt .. "|r")
            local info = e.recipient and NS.GetCharInfo and NS.GetCharInfo(e.recipient)
            local classHex = (info and info.classFile and NS.CLASS_COLORS[info.classFile]) or "D9BA66"
            row.altFS:SetText("|cff" .. classHex .. (e.recipient or "?") .. "|r")
            local itemText, isMulti, items = FormatHistoryItemText(e)
            row.itemFS:SetText(itemText)
            row.historyEntry = e
            row.isMultiMail = isMulti
            row.entryItems = items
        else
            row:Hide()
            row.historyEntry = nil
            row.isMultiMail = false
            row.entryItems = nil
        end
    end

    if logScrollBar then
        logScrollBar:SetScrollState(logOffset, maxOffset, LOG_VISIBLE_ROWS, totalEntries)
    end

    if scrollHintFS then
        if totalEntries > LOG_VISIBLE_ROWS then
            local firstIdx = logOffset + 1
            local lastIdx = math.min(totalEntries, logOffset + LOG_VISIBLE_ROWS)
            scrollHintFS:SetText(string.format("|cff8e939eShowing %d-%d of %d (Scroll)|r", firstIdx, lastIdx, totalEntries))
            scrollHintFS:Show()
        else
            scrollHintFS:Hide()
        end
    end
end

function NS.BuildHistoryTab(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", 16, -48)
    panel:SetPoint("BOTTOMRIGHT", -16, 16)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(self, delta)
        logOffset = logOffset - delta
        NS.RefreshHistoryTab()
    end)
    panel:Hide()
    logPanel = panel

    summaryFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    summaryFS:SetPoint("TOPLEFT", 4, -8)

    filterBox = NS.CreateDarkEditBox(panel, 180, 22, false)
    filterBox:SetPoint("TOPRIGHT", -96, -4)
    filterBox:SetScript("OnTextChanged", function()
        logOffset = 0
        NS.RefreshHistoryTab()
    end)

    clearBtn = NS.CreateWoWButton(panel, 86, 22, "Clear Log", false)
    clearBtn:SetPoint("TOPRIGHT", -4, -4)
    clearBtn:SetScript("OnClick", function()
        logOffset = 0
        NS.ClearHistory()
        NS.RefreshHistoryTab()
    end)

    for i = 1, LOG_VISIBLE_ROWS do
        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(764, 22)
        row:SetPoint("TOPLEFT", 4, -30 - ((i - 1) * 24))
        row:EnableMouse(true)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(self, delta)
            logOffset = logOffset - delta
            NS.RefreshHistoryTab()
        end)
        row:SetScript("OnEnter", function(self)
            local e = self.historyEntry
            if not e then return end
            local items = self.entryItems or {}
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.isMultiMail and #items > 1 then
                GameTooltip:AddLine(string.format("Single Mail to %s (%d items)", e.recipient or "?", #items), 0.92, 0.84, 0.52)
                for k = 1, #items do
                    local it = items[k]
                    GameTooltip:AddLine(string.format("  • %s x%d", it.itemName, it.amount), 0.85, 0.88, 0.92)
                end
            else
                local it = items[1]
                GameTooltip:AddLine(string.format("Mail to %s", e.recipient or "?"), 0.92, 0.84, 0.52)
                if it then
                    GameTooltip:AddLine(string.format("  • %s x%d", it.itemName, it.amount), 0.85, 0.88, 0.92)
                end
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        NS.ApplyThemedSurface(row, "row")

        row.timeFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.timeFS:SetPoint("LEFT", 8, 0)

        row.altFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.altFS:SetPoint("LEFT", 155, 0)

        row.itemFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.itemFS:SetPoint("LEFT", 285, 0)
        row.itemFS:SetPoint("RIGHT", -10, 0)
        row.itemFS:SetJustifyH("RIGHT")
        row.itemFS:SetWordWrap(false)

        table.insert(rowFrames, row)
    end

    logScrollBar = NS.CreateFlatScrollbar(panel, 6, LOG_VISIBLE_ROWS * 24 - 2, function(newOffset)
        logOffset = newOffset
        NS.RefreshHistoryTab()
    end)
    logScrollBar:SetPoint("TOPLEFT", 774, -30)

    scrollHintFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    scrollHintFS:SetPoint("BOTTOMRIGHT", -6, 2)
    scrollHintFS:Hide()

    NS.RegisterCallback("HISTORY_CHANGED", NS.RefreshHistoryTab)
    return panel
end
