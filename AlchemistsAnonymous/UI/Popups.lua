local addonName, NS = ...

local popupFrame, editBox, titleFS, actionBtn, infoFS, currentMode

local function BuildPopup()
    if popupFrame then return popupFrame end

    local t = NS.GetActiveTheme()
    local p = CreateFrame("Frame", "AlchemistsAnonymousPopup", UIParent)
    p:SetSize(460, 190)
    p:SetPoint("CENTER", 0, 60)
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    NS.ApplyThemedSurface(p, "window", t.bgColor, t.accentColor)
    p:Hide()

    titleFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleFS:SetPoint("TOPLEFT", 14, -12)

    infoFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    infoFS:SetPoint("TOPLEFT", 14, -32)
    infoFS:SetTextColor(0.75, 0.77, 0.82)

    editBox = NS.CreateDarkEditBox(p, 432, 64, true)
    editBox:SetPoint("TOPLEFT", 14, -52)

    actionBtn = NS.CreateWoWButton(p, 110, 26, "Import", true)
    actionBtn:SetPoint("BOTTOMLEFT", 14, 14)
    actionBtn:SetScript("OnClick", function()
        if currentMode == "import" then
            local ok, msg = NS.ImportAltsString(editBox:GetText())
            NS.Print(msg)
            if ok then
                p:Hide()
            end
        else
            editBox:HighlightText()
            editBox:SetFocus()
        end
    end)

    local closeBtn = NS.CreateWoWButton(p, 90, 26, "Close", false)
    closeBtn:SetPoint("BOTTOMRIGHT", -14, 14)
    closeBtn:SetScript("OnClick", function() p:Hide() end)

    popupFrame = p
    return p
end

NS.RegisterCallback("OPEN_POPUP", function(mode)
    local p = BuildPopup()
    local t = NS.GetActiveTheme()
    NS.ApplyThemedSurface(p, "window", t.bgColor, t.accentColor)
    currentMode = mode
    if mode == "export" then
        titleFS:SetText("|cff" .. t.headerGold .. "Export Alt Roster (AA1 String)|r")
        infoFS:SetText("Copy this string and import it on your master sender account:")
        local str = NS.ExportAltsString(false)
        editBox:SetText(str)
        editBox:SetFocus()
        editBox:HighlightText()
        actionBtn:SetText("Select All")
    else
        titleFS:SetText("|cff" .. t.headerGold .. "Import Alt Roster String|r")
        infoFS:SetText("Paste an AA1:<Realm>:<Faction>:<Names> string from an alt account:")
        editBox:SetText("")
        editBox:SetFocus()
        actionBtn:SetText("Import")
    end
    p:Show()
end)
