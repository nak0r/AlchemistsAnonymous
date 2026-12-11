local addonName, NS = ...

local logPanel, summaryFS, filterBox, clearBtn, rowFrames = nil, nil, nil, nil, {}

function NS.RefreshHistoryTab()
    if not logPanel or not logPanel:IsShown() then return end
    local todayC, weekC, allC = NS.GetHistorySummary()
    summaryFS:SetText(string.format(
        "|cffb4b8c2Items Sent:|r  Today: |cff6bd184%d|r  |  7 Days: |cffd9ba66%d|r  |  Total: |cffe6e8ed%d|r",
        todayC, weekC, allC
    ))

    local entries = NS.GetFilteredHistory(filterBox and filterBox:GetText() or "")
    for i = 1, #rowFrames do
        local row = rowFrames[i]
        local e = entries[i]
        if e then
            row:Show()
            local dt = date("%Y-%m-%d %H:%M", e.ts or time())
            row.timeFS:SetText("|cff8e939e" .. dt .. "|r")
            row.altFS:SetText("|cffd9ba66" .. (e.recipient or "?") .. "|r")
            local cat = NS.GetCatalogEntry(e.itemID or NS.SCARLET_RUBY_ID)
            local qHex = NS.QUALITY_COLORS[cat.quality or 1] or "0070DD"
            row.itemFS:SetText("|cff" .. qHex .. (e.item or NS.SCARLET_RUBY_NAME) .. "|r |cff6bd184x" .. tostring(e.amount or 0) .. "|r")
        else
            row:Hide()
        end
    end
end

function NS.BuildHistoryTab(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", 16, -48)
    panel:SetPoint("BOTTOMRIGHT", -16, 16)
    panel:Hide()
    logPanel = panel

    summaryFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    summaryFS:SetPoint("TOPLEFT", 4, -8)

    filterBox = NS.CreateDarkEditBox(panel, 180, 22, false)
    filterBox:SetPoint("TOPRIGHT", -96, -4)
    filterBox:SetScript("OnTextChanged", function()
        NS.RefreshHistoryTab()
    end)

    clearBtn = NS.CreateWoWButton(panel, 86, 22, "Clear Log", false)
    clearBtn:SetPoint("TOPRIGHT", -4, -4)
    clearBtn:SetScript("OnClick", function()
        NS.ClearHistory()
        NS.RefreshHistoryTab()
    end)

    for i = 1, 12 do
        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(840, 22)
        row:SetPoint("TOPLEFT", 4, -30 - ((i - 1) * 24))
        NS.ApplyThemedSurface(row, "row")

        row.timeFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.timeFS:SetPoint("LEFT", 8, 0)

        row.altFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.altFS:SetPoint("LEFT", 155, 0)

        row.itemFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.itemFS:SetPoint("RIGHT", -10, 0)

        table.insert(rowFrames, row)
    end

    NS.RegisterCallback("HISTORY_CHANGED", NS.RefreshHistoryTab)
    return panel
end
