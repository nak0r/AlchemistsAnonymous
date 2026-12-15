local addonName, NS = ...

local logPanel, summaryFS, filterBox, clearBtn, scrollHintFS, rowFrames = nil, nil, nil, nil, nil, {}
local logOffset = 0
local LOG_VISIBLE_ROWS = 15 -- fills the tab down to the scroll hint
local logScrollBar
local logView = "mail"           -- "mail", "procs" or "materials"
local mailViewBtn, procsViewBtn, matsViewBtn, matsFrame, procsFrame
local matsRows = {}
local procsRows, procsTotalRow = {}, nil
-- Procs view: right edges of the number columns
local PROCS_COLS = {
    { key = "crafts", label = "Crafts",    right = 300 },
    { key = "made",   label = "Made",      right = 390 },
    { key = "procs",  label = "Procs",     right = 480 },
    { key = "rate",   label = "Proc Rate", right = 580 },
}
local MATS_X0, MATS_COL_W = 240, 132 -- material columns in Materials Used rows

local function FormatDay(ts)
    return date("%b ", ts) .. tonumber(date("%d", ts)) .. date(", %Y", ts)
end

local function ItemName(id)
    local cat = NS.GetCatalogEntry and NS.GetCatalogEntry(id)
    return (cat and cat.name) or (GetItemInfo and GetItemInfo(id)) or ("Item " .. id)
end

-- Materials Used view: one row per recipe, crafts x each reagent's count
local function RefreshMaterials()
    local totals = NS.GetTransmuteTotals and NS.GetTransmuteTotals()
    if not totals then return end
    local since = totals.since and FormatDay(totals.since) or "today"
    summaryFS:SetText("|cffb4b8c2Materials used since|r |cffd9ba66" .. since
        .. "|r  |cff8e939e(all characters + synced alts; procs use no extra materials)|r")
    for i = 1, #matsRows do
        local row = matsRows[i]
        local r = row.recipe
        local crafts = totals.crafts[r.key] or 0
        local tex = r.resultItemID and GetItemIcon(r.resultItemID) or r.fallbackIcon
        row.icon:SetTexture(tex)
        row.icon:SetAlpha(crafts > 0 and 1 or 0.4)
        row.nameFS:SetText((crafts > 0 and "|cffe6e8ed" or "|cff6b717c") .. r.shortLabel:gsub("%->", ">") .. "|r")
        row.craftsFS:SetText(crafts > 0 and string.format("|cffd9ba66%d|r |cff8e939ecraft%s|r", crafts, crafts == 1 and "" or "s")
            or "|cff6b717c0 crafts|r")
        for k = 1, #row.mats do
            local slot = row.mats[k]
            local rg = r.reagents and r.reagents[k]
            if rg then
                local used = crafts * (rg.count or 1)
                slot.icon:SetTexture(GetItemIcon(rg.id))
                slot.icon:SetAlpha(used > 0 and 1 or 0.4)
                slot.fs:SetText(string.format("%s%s|r %s%d|r", used > 0 and "|cffc8ccd4" or "|cff6b717c",
                    ItemName(rg.id), used > 0 and "|cff6bd184" or "|cff6b717c", used))
                slot.icon:Show()
                slot.fs:Show()
            else
                slot.icon:Hide()
                slot.fs:Hide()
            end
        end
    end
end

-- Procs view: crafts, items made, extra items (procs) and proc rate per recipe.
-- Icy Prism is left out: it counts crafts only and has no procs.
local function SetProcsRow(row, crafts, made, isTotal)
    local procs = math.max(0, made - crafts)
    local on = crafts > 0
    local num = isTotal and "|cffe6e8ed" or "|cfff2d47a"
    local dim = "|cff6b717c"
    row.cols.crafts:SetText((on and num or dim) .. crafts .. "|r")
    row.cols.made:SetText((on and num or dim) .. made .. "|r")
    row.cols.procs:SetText((procs > 0 and "|cff6bd184" or dim) .. procs .. "|r")
    row.cols.rate:SetText(on and string.format("%s%.1f%%|r", procs > 0 and "|cff6bd184" or dim, procs / crafts * 100)
        or (dim .. "-|r"))
end

local function RefreshProcs()
    local totals = NS.GetTransmuteTotals and NS.GetTransmuteTotals()
    if not totals then return end
    local since = totals.since and FormatDay(totals.since) or "today"
    summaryFS:SetText("|cffb4b8c2Transmute procs since|r |cffd9ba66" .. since
        .. "|r  |cff8e939e(all characters + synced alts; procs = extra items)|r")
    local sumCrafts, sumMade = 0, 0
    for i = 1, #procsRows do
        local row = procsRows[i]
        local r = row.recipe
        local crafts = totals.crafts[r.key] or 0
        local made = totals.counts[r.key] or 0
        sumCrafts, sumMade = sumCrafts + crafts, sumMade + made
        local tex = r.resultItemID and GetItemIcon(r.resultItemID) or r.fallbackIcon
        row.icon:SetTexture(tex)
        row.icon:SetAlpha(crafts > 0 and 1 or 0.4)
        row.nameFS:SetText((crafts > 0 and "|cffe6e8ed" or "|cff6b717c") .. r.shortLabel:gsub("%->", ">") .. "|r")
        SetProcsRow(row, crafts, made)
    end
    procsTotalRow.nameFS:SetText("|cffd9ba66All transmutes|r")
    SetProcsRow(procsTotalRow, sumCrafts, sumMade, true)
end

local function Show(f, on) if f then if on then f:Show() else f:Hide() end end end

local function SetLogView(view)
    logView = view
    local mail = view == "mail"
    for i = 1, #rowFrames do if not mail then rowFrames[i]:Hide() end end
    Show(filterBox, mail)
    Show(clearBtn, mail)
    if logScrollBar and not mail then logScrollBar:Hide() end
    if scrollHintFS and not mail then scrollHintFS:Hide() end
    Show(matsFrame, view == "materials")
    Show(procsFrame, view == "procs")
    -- Summary stops at the filter box in the mail view, else uses the full width
    summaryFS:ClearAllPoints()
    summaryFS:SetPoint("LEFT", matsViewBtn, "RIGHT", 12, 0)
    if mail then
        summaryFS:SetPoint("RIGHT", filterBox, "LEFT", -8, 0)
    else
        summaryFS:SetPoint("RIGHT", logPanel, "TOPRIGHT", -4, -15)
    end
    local t = NS.GetActiveTheme()
    local btnView = { { mailViewBtn, "mail" }, { procsViewBtn, "procs" }, { matsViewBtn, "materials" } }
    for _, bv in ipairs(btnView) do
        local b = bv[1]
        if b then
            local on = bv[2] == view
            b._customBorder = on and t.accentColor or nil
            b:RefreshTheme()
        end
    end
    NS.RefreshHistoryTab()
end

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
    if logView == "materials" then
        RefreshMaterials()
        return
    elseif logView == "procs" then
        RefreshProcs()
        return
    end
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
        if logView ~= "mail" then return end
        logOffset = logOffset - delta
        NS.RefreshHistoryTab()
    end)
    panel:Hide()
    logPanel = panel

    -- Sub-tabs: delivery log / transmute procs / materials used by transmutes
    mailViewBtn = NS.CreateWoWButton(panel, 72, 22, "Mail Log", false)
    mailViewBtn:SetPoint("TOPLEFT", 4, -4)
    mailViewBtn:SetScript("OnClick", function() SetLogView("mail") end)
    procsViewBtn = NS.CreateWoWButton(panel, 56, 22, "Procs", false)
    procsViewBtn:SetPoint("LEFT", mailViewBtn, "RIGHT", 4, 0)
    procsViewBtn:SetScript("OnClick", function() SetLogView("procs") end)
    matsViewBtn = NS.CreateWoWButton(panel, 104, 22, "Materials Used", false)
    matsViewBtn:SetPoint("LEFT", procsViewBtn, "RIGHT", 4, 0)
    matsViewBtn:SetScript("OnClick", function() SetLogView("materials") end)

    summaryFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    summaryFS:SetPoint("LEFT", matsViewBtn, "RIGHT", 12, 0)
    summaryFS:SetJustifyH("LEFT")
    summaryFS:SetWordWrap(false)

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

    matsFrame = CreateFrame("Frame", nil, panel)
    matsFrame:SetPoint("TOPLEFT", 4, -30)
    matsFrame:SetSize(764, #NS.TRANSMUTES * 24)
    matsFrame:Hide()
    for i = 1, #NS.TRANSMUTES do
        local row = CreateFrame("Frame", nil, matsFrame)
        row:SetSize(764, 22)
        row:SetPoint("TOPLEFT", 0, -((i - 1) * 24))
        NS.ApplyThemedSurface(row, "row")
        row.recipe = NS.TRANSMUTES[i]
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16)
        row.icon:SetPoint("LEFT", 8, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.nameFS:SetPoint("LEFT", 30, 0)
        row.craftsFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.craftsFS:SetPoint("LEFT", 150, 0)
        -- One icon + label per material, in fixed columns so they line up
        row.mats = {}
        for k = 1, 4 do
            local slot = {}
            slot.icon = row:CreateTexture(nil, "ARTWORK")
            slot.icon:SetSize(14, 14)
            slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            slot.icon:SetPoint("LEFT", MATS_X0 + (k - 1) * MATS_COL_W, 0)
            slot.fs = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            slot.fs:SetPoint("LEFT", slot.icon, "RIGHT", 4, 0)
            slot.fs:SetWidth(MATS_COL_W - 22)
            slot.fs:SetJustifyH("LEFT")
            slot.fs:SetWordWrap(false)
            row.mats[k] = slot
        end
        matsRows[i] = row
    end

    -- Procs view: column header, one row per transmute, then a total row
    procsFrame = CreateFrame("Frame", nil, panel)
    procsFrame:SetPoint("TOPLEFT", 4, -30)
    procsFrame:SetSize(764, 300)
    procsFrame:Hide()
    local header = procsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    header:SetPoint("TOPLEFT", 30, -2)
    header:SetText("|cff8e939eRecipe|r")
    for _, c in ipairs(PROCS_COLS) do
        local fs = procsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPRIGHT", procsFrame, "TOPLEFT", c.right, -2)
        fs:SetText("|cff8e939e" .. c.label .. "|r")
    end
    local function NewProcsRow(y)
        local row = CreateFrame("Frame", nil, procsFrame)
        row:SetSize(764, 22)
        row:SetPoint("TOPLEFT", 0, y)
        NS.ApplyThemedSurface(row, "row")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16)
        row.icon:SetPoint("LEFT", 8, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.nameFS:SetPoint("LEFT", 30, 0)
        row.cols = {}
        for _, c in ipairs(PROCS_COLS) do
            local fs = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            fs:SetPoint("RIGHT", row, "LEFT", c.right, 0)
            fs:SetJustifyH("RIGHT")
            row.cols[c.key] = fs
        end
        return row
    end
    local y = -18
    for i = 1, #NS.TRANSMUTES do
        local r = NS.TRANSMUTES[i]
        if r.key ~= "icyprism" then
            local row = NewProcsRow(y)
            row.recipe = r
            table.insert(procsRows, row)
            y = y - 24
        end
    end
    procsTotalRow = NewProcsRow(y - 6)
    procsTotalRow.icon:Hide()

    SetLogView("mail")
    NS.RegisterCallback("HISTORY_CHANGED", NS.RefreshHistoryTab)
    NS.RegisterCallback("TX_STATS_CHANGED", NS.RefreshHistoryTab)
    return panel
end
