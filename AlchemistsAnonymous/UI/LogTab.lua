local addonName, NS = ...

local logPanel, summaryFS, filterBox, clearBtn, rowFrames = nil, nil, nil, nil, {}

function NS.RefreshHistoryTab()
    if not logPanel or not logPanel:IsShown() then return end
    local todayC, weekC, allC = NS.GetHistorySummary()
    summaryFS:SetText(string.format(
        "|cffe6cc80Scarlet Rubies Sent:|r  Today: |cff1eff00%d|r  |  7 Days: |cffffd100%d|r  |  Total: |cffffffff%d|r",
        todayC, weekC, allC
    ))

    local entries = NS.GetFilteredHistory(filterBox and filterBox:GetText() or "")
    for i = 1, #rowFrames do
        local row = rowFrames[i]
        local e = entries[i]
        if e then
            row:Show()
            local dt = date("%Y-%m-%d %H:%M", e.ts or time())
            row.timeFS:SetText("|cff9d9d9d" .. dt .. "|r")
            row.altFS:SetText("|cffffd100" .. (e.recipient or "?") .. "|r")
            row.itemFS:SetText("|cff0070dd" .. (e.item or NS.SCARLET_RUBY_NAME) .. "|r |cff1eff00x" .. tostring(e.amount or 0) .. "|r")
        else
            row:Hide()
        end
    end
end

function NS.BuildHistoryTab(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", 14, -46)
    panel:SetPoint("BOTTOMRIGHT", -14, 14)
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
        row:SetSize(704, 22)
        row:SetPoint("TOPLEFT", 4, -30 - ((i - 1) * 24))
        NS.ApplyDarkFrameStyle(row, { 0.18, 0.18, 0.22 }, 0.85)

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
