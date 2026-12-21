local addonName, NS = ...

local popupFrame, editBox, titleFS, actionBtn, copyBtn, infoFS, currentMode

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

    -- WoW addons can't write to the system clipboard, so Copy selects the string
    -- and the player presses Ctrl+C.
    copyBtn = NS.CreateWoWButton(p, 90, 26, "Copy", false)
    copyBtn:SetPoint("LEFT", actionBtn, "RIGHT", 8, 0)
    copyBtn:SetScript("OnClick", function()
        editBox:SetFocus()
        editBox:HighlightText()
        NS.Print("Alt roster string selected. Press Ctrl+C to copy it.")
    end)
    copyBtn:Hide()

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
        local str = NS.ExportAltsString()
        -- A space after each comma lets the box wrap between names. Without it,
        -- the unbroken string overflows the box and the selection band runs off
        -- the window. The importer treats spaces as separators, so it still works.
        editBox:SetText((str:gsub(",", ", ")))
        editBox:SetFocus()
        editBox:HighlightText()
        actionBtn:SetText("Select All")
        copyBtn:Show()
    else
        titleFS:SetText("|cff" .. t.headerGold .. "Import Alt Roster String|r")
        infoFS:SetText("Paste an AA1:<Realm>:<Faction>:<Names> string from an alt account:")
        editBox:SetText("")
        editBox:SetFocus()
        actionBtn:SetText("Import")
        copyBtn:Hide()
    end
    p:Show()
end)

-- ---------------------------------------------------------------------------
-- Import Acct: pick which of this account's characters to add to the roster
-- ---------------------------------------------------------------------------
local PICK_ROWS = 12
local picker

local function BuildPicker()
    if picker then return picker end

    local t = NS.GetActiveTheme()
    local p = CreateFrame("Frame", "AlchemistsAnonymousImportPicker", UIParent)
    p:SetSize(320, PICK_ROWS * 22 + 118)
    p:SetPoint("CENTER", 0, 60)
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    p:EnableMouse(true)
    NS.ApplyThemedSurface(p, "window", t.bgColor, t.accentColor)
    p:Hide()

    p.titleFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.titleFS:SetPoint("TOPLEFT", 14, -12)

    local countFS = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    countFS:SetPoint("TOPLEFT", 14, -32)
    countFS:SetTextColor(0.75, 0.77, 0.82)

    local list = CreateFrame("Frame", nil, p)
    list:SetPoint("TOPLEFT", 14, -50)
    list:SetSize(292, PICK_ROWS * 22 + 6)
    NS.ApplyThemedSurface(list, "input")

    local chars, selected, offset = {}, {}, 0
    local boxes, scrollBar, importBtn = {}, nil, nil

    local function Refresh()
        local total = #chars
        local maxOffset = math.max(0, total - PICK_ROWS)
        offset = math.max(0, math.min(offset, maxOffset))
        for i = 1, PICK_ROWS do
            local box = boxes[i]
            local c = chars[i + offset]
            if c then
                local classHex = (c.classFile and NS.CLASS_COLORS[c.classFile]) or "D8DCE3"
                box.charName = c.name
                box:SetLabel(string.format("|cff%s%s|r", classHex, c.name))
                box:SetChecked(selected[c.name] and true or false)
                box:Show()
            else
                box:Hide()
            end
        end
        local picked = 0
        for _, c in ipairs(chars) do
            if selected[c.name] then picked = picked + 1 end
        end
        if total == 0 then
            countFS:SetText("No characters left to add. Log into one to list it here.")
        else
            countFS:SetText(string.format("%d of %d selected", picked, total))
        end
        if picked > 0 then importBtn:Enable() else importBtn:Disable() end
        scrollBar:SetScrollState(offset, maxOffset, PICK_ROWS, total)
    end

    for i = 1, PICK_ROWS do
        local box
        box = NS.CreateDarkCheckbox(list, "", function(v)
            selected[box.charName] = v
            Refresh()
        end)
        box:SetPoint("TOPLEFT", 10, -7 - ((i - 1) * 22))
        boxes[i] = box
    end

    scrollBar = NS.CreateFlatScrollbar(list, 6, PICK_ROWS * 22 - 2, function(newOffset)
        offset = newOffset
        Refresh()
    end)
    scrollBar:SetPoint("TOPLEFT", 280, -4)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        offset = offset - delta
        Refresh()
    end)

    local function SetAll(v)
        for _, c in ipairs(chars) do selected[c.name] = v end
        Refresh()
    end

    local allBtn = NS.CreateWoWButton(p, 46, 26, "All", false)
    allBtn:SetPoint("BOTTOMLEFT", 14, 14)
    allBtn:SetScript("OnClick", function() SetAll(true) end)

    local noneBtn = NS.CreateWoWButton(p, 50, 26, "None", false)
    noneBtn:SetPoint("LEFT", allBtn, "RIGHT", 6, 0)
    noneBtn:SetScript("OnClick", function() SetAll(false) end)

    local cancelBtn = NS.CreateWoWButton(p, 72, 26, "Cancel", false)
    cancelBtn:SetPoint("BOTTOMRIGHT", -14, 14)
    cancelBtn:SetScript("OnClick", function() p:Hide() end)

    importBtn = NS.CreateWoWButton(p, 96, 26, "Import", true)
    importBtn:SetPoint("RIGHT", cancelBtn, "LEFT", -6, 0)
    importBtn:SetScript("OnClick", function()
        local added = 0
        for _, c in ipairs(chars) do
            if selected[c.name] and NS.AddAltToRoster(c.name, "Local") then
                added = added + 1
            end
        end
        NS.Print(string.format("Imported %d same-account alt(s).", added))
        p:Hide()
    end)

    -- Reload on every open, with everything selected
    function p:Load()
        chars, selected, offset = NS.GetImportableChars(), {}, 0
        SetAll(true)
    end

    picker = p
    return p
end

NS.RegisterCallback("OPEN_ACCOUNT_IMPORT", function()
    local p = BuildPicker()
    local t = NS.GetActiveTheme()
    NS.ApplyThemedSurface(p, "window", t.bgColor, t.accentColor)
    p.titleFS:SetText("|cff" .. t.headerGold .. "Import Account Characters|r")
    p:Load()
    p:Show()
end)
