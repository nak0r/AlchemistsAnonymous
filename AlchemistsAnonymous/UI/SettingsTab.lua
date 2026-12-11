local addonName, NS = ...

local settingsPanel, delayValueFS, themeBtn, boxes = nil, nil, nil, {}

function NS.RefreshSettingsTab()
    if not settingsPanel or not settingsPanel:IsShown() then return end
    local s = NS.GetSettings()
    local t = NS.GetActiveTheme()
    if themeBtn then
        themeBtn:SetText(t.label)
    end
    if delayValueFS then
        delayValueFS:SetText(string.format("|cffb4b8c2Send Delay:|r |cffd9ba66%.1fs|r", s.baseDelay or 1.2))
    end
    if boxes.allowAllBagItems then boxes.allowAllBagItems:SetChecked(s.allowAllBagItems and true or false) end
    if boxes.autoOpenMail then boxes.autoOpenMail:SetChecked(s.autoOpenMail and true or false) end
    if boxes.dockToMail then boxes.dockToMail:SetChecked(s.dockToMail and true or false) end
    if boxes.autoOpenAlchemy then boxes.autoOpenAlchemy:SetChecked(s.autoOpenAlchemy and true or false) end
    if boxes.showQuickTransmuteOnLogin then boxes.showQuickTransmuteOnLogin:SetChecked(s.showQuickTransmuteOnLogin and true or false) end
    if boxes.autoDisableSent then boxes.autoDisableSent:SetChecked(s.autoDisableSent and true or false) end
    if boxes.autoSkipOnFail then boxes.autoSkipOnFail:SetChecked(s.autoSkipOnFail and true or false) end
end

function NS.BuildSettingsTab(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", 16, -48)
    panel:SetPoint("BOTTOMRIGHT", -16, 16)
    panel:Hide()
    settingsPanel = panel

    -- Appearance / UI Theme Selector (Design #2 Slate vs Design #1 Translucent Glass)
    local themeLbl = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    themeLbl:SetPoint("TOPLEFT", 12, -16)
    themeLbl:SetText("|cffb4b8c2Window Style:|r")

    themeBtn = NS.CreateWoWButton(panel, 210, 22, "Dark Slate (Editorial)", false)
    themeBtn:SetPoint("LEFT", themeLbl, "RIGHT", 12, 0)
    themeBtn:SetScript("OnClick", function()
        local s = NS.GetSettings()
        s.uiTheme = (s.uiTheme == "slate") and "glass" or "slate"
        NS.FireCallback("THEME_CHANGED", s.uiTheme)
        NS.RefreshSettingsTab()
    end)

    -- Inventory item filter toggle (Testing mode: allow any mailable item in bags)
    boxes.allowAllBagItems = NS.CreateDarkCheckbox(panel, "Allow selecting any item from bags (testing mode)", function(v)
        NS.GetSettings().allowAllBagItems = v
        NS.FireCallback("BAGS_CHANGED")
    end)
    boxes.allowAllBagItems:SetPoint("TOPLEFT", 12, -48)

    boxes.autoOpenMail = NS.CreateDarkCheckbox(panel, "Auto-open window at Mailbox", function(v)
        NS.GetSettings().autoOpenMail = v
    end)
    boxes.autoOpenMail:SetPoint("TOPLEFT", 12, -82)

    boxes.dockToMail = NS.CreateDarkCheckbox(panel, "Dock beside Mailbox frame when open", function(v)
        NS.GetSettings().dockToMail = v
    end)
    boxes.dockToMail:SetPoint("TOPLEFT", 12, -110)

    boxes.autoOpenAlchemy = NS.CreateDarkCheckbox(panel, "Auto-show window when opening Alchemy", function(v)
        NS.GetSettings().autoOpenAlchemy = v
    end)
    boxes.autoOpenAlchemy:SetPoint("TOPLEFT", 12, -138)

    boxes.showQuickTransmuteOnLogin = NS.CreateDarkCheckbox(panel, "Show Quick Transmute panel once on login", function(v)
        NS.GetSettings().showQuickTransmuteOnLogin = v
    end)
    boxes.showQuickTransmuteOnLogin:SetPoint("TOPLEFT", 12, -166)

    boxes.autoDisableSent = NS.CreateDarkCheckbox(panel, "Uncheck alt automatically after sending stack", function(v)
        NS.GetSettings().autoDisableSent = v
    end)
    boxes.autoDisableSent:SetPoint("TOPLEFT", 12, -194)

    boxes.autoSkipOnFail = NS.CreateDarkCheckbox(panel, "Auto-skip alt after max retries (instead of pausing)", function(v)
        NS.GetSettings().autoSkipOnFail = v
    end)
    boxes.autoSkipOnFail:SetPoint("TOPLEFT", 12, -222)

    delayValueFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    delayValueFS:SetPoint("TOPLEFT", 12, -256)

    local decBtn = NS.CreateWoWButton(panel, 36, 22, "-0.2", false)
    decBtn:SetPoint("TOPLEFT", 180, -251)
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

    local rosterToolsLbl = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rosterToolsLbl:SetPoint("TOPLEFT", 12, -292)
    rosterToolsLbl:SetText("|cffb4b8c2Roster Import / Export:|r")

    local btnImpAcct = NS.CreateWoWButton(panel, 114, 22, "Import Acct", true)
    btnImpAcct:SetPoint("TOPLEFT", 12, -314)
    btnImpAcct:SetScript("OnClick", function()
        local added, skipped = NS.ImportCurrentAccount(false)
        NS.Print(string.format("Imported %d same-account alt(s) (%d skipped).", added, skipped))
        NS.FireCallback("ROSTER_CHANGED")
    end)

    local btnImpStr = NS.CreateWoWButton(panel, 118, 22, "Import String", true)
    btnImpStr:SetPoint("LEFT", btnImpAcct, "RIGHT", 8, 0)
    btnImpStr:SetScript("OnClick", function()
        NS.FireCallback("OPEN_POPUP", "import")
    end)

    local btnExpStr = NS.CreateWoWButton(panel, 114, 22, "Export Alts", false)
    btnExpStr:SetPoint("LEFT", btnImpStr, "RIGHT", 8, 0)
    btnExpStr:SetScript("OnClick", function()
        NS.FireCallback("OPEN_POPUP", "export")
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
