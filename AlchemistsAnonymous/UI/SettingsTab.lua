local addonName, NS = ...

local settingsPanel, delayValueFS, boxes = nil, nil, {}

function NS.RefreshSettingsTab()
    if not settingsPanel or not settingsPanel:IsShown() then return end
    local s = NS.GetSettings()
    if delayValueFS then
        delayValueFS:SetText(string.format("Send Delay: |cffffd100%.1fs|r", s.baseDelay or 1.2))
    end
    if boxes.autoOpenMail then boxes.autoOpenMail:SetChecked(s.autoOpenMail and true or false) end
    if boxes.dockToMail then boxes.dockToMail:SetChecked(s.dockToMail and true or false) end
    if boxes.autoOpenAlchemy then boxes.autoOpenAlchemy:SetChecked(s.autoOpenAlchemy and true or false) end
    if boxes.autoDisableSent then boxes.autoDisableSent:SetChecked(s.autoDisableSent and true or false) end
    if boxes.autoSkipOnFail then boxes.autoSkipOnFail:SetChecked(s.autoSkipOnFail and true or false) end
end

function NS.BuildSettingsTab(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", 14, -46)
    panel:SetPoint("BOTTOMRIGHT", -14, 14)
    panel:Hide()
    settingsPanel = panel

    boxes.autoOpenMail = NS.CreateDarkCheckbox(panel, "Auto-open window at Mailbox", function(v)
        NS.GetSettings().autoOpenMail = v
    end)
    boxes.autoOpenMail:SetPoint("TOPLEFT", 12, -16)

    boxes.dockToMail = NS.CreateDarkCheckbox(panel, "Dock beside Mailbox frame when open", function(v)
        NS.GetSettings().dockToMail = v
    end)
    boxes.dockToMail:SetPoint("TOPLEFT", 12, -44)

    boxes.autoOpenAlchemy = NS.CreateDarkCheckbox(panel, "Auto-show window when opening Alchemy", function(v)
        NS.GetSettings().autoOpenAlchemy = v
    end)
    boxes.autoOpenAlchemy:SetPoint("TOPLEFT", 12, -72)

    boxes.autoDisableSent = NS.CreateDarkCheckbox(panel, "Uncheck alt automatically after sending stack", function(v)
        NS.GetSettings().autoDisableSent = v
    end)
    boxes.autoDisableSent:SetPoint("TOPLEFT", 12, -108)

    boxes.autoSkipOnFail = NS.CreateDarkCheckbox(panel, "Auto-skip alt after max retries (instead of pausing)", function(v)
        NS.GetSettings().autoSkipOnFail = v
    end)
    boxes.autoSkipOnFail:SetPoint("TOPLEFT", 12, -136)

    delayValueFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    delayValueFS:SetPoint("TOPLEFT", 12, -176)

    local decBtn = NS.CreateWoWButton(panel, 36, 22, "-0.2", false)
    decBtn:SetPoint("TOPLEFT", 180, -171)
    decBtn:SetScript("OnClick", function()
        local s = NS.GetSettings()
        s.baseDelay = math.max(0.4, (tonumber(s.baseDelay) or 1.2) - 0.2)
        NS.RefreshSettingsTab()
    end)

    local incBtn = NS.CreateWoWButton(panel, 36, 22, "+0.2", false)
    incBtn:SetPoint("LEFT", decBtn, "RIGHT", 6, 0)
    incBtn:SetScript("OnClick", function()
        local s = NS.GetSettings()
        s.baseDelay = math.min(5.0, (tonumber(s.baseDelay) or 1.2) + 0.2)
        NS.RefreshSettingsTab()
    end)

    local resetBtn = NS.CreateWoWButton(panel, 130, 26, "Reset Defaults", false)
    resetBtn:SetPoint("BOTTOMLEFT", 12, 12)
    resetBtn:SetScript("OnClick", function()
        NS.ResetSettingsToDefault()
        NS.RefreshSettingsTab()
    end)

    NS.RegisterCallback("SETTINGS_CHANGED", NS.RefreshSettingsTab)
    return panel
end
