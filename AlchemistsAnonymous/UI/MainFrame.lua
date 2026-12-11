local addonName, NS = ...

local mainFrame
local tabPanels = {}
local tabButtons = {}
local transmuteButtons = {}
local rosterRows = {}
local cdLabel, stockLabel, reqLabel, statusLabel, queueLabel, sendBtn, retryBtn, skipBtn, stackDropdown, stackValueText, addEditBox, alchOnlyBox

local function RefreshTransmutes()
    if not mainFrame or not mainFrame:IsShown() then return end
    local onCD, rem = NS.GetSharedTransmuteCooldown()
    if cdLabel then
        if onCD then
            cdLabel:SetText("CD: " .. NS.FormatCooldown(rem))
            cdLabel:SetTextColor(1.0, 0.25, 0.25)
        else
            cdLabel:SetText("Transmute CD: Ready")
            cdLabel:SetTextColor(0.12, 1.0, 0.0)
        end
    end

    local alchemyOpen = NS.IsAlchemyOpen and NS.IsAlchemyOpen()
    for i = 1, #transmuteButtons do
        local b = transmuteButtons[i]
        local recipe = b.recipe
        local count = NS.GetTransmuteCraftableCount(recipe)
        local countColor = count > 0 and "|cff1eff00" or "|cffff2020"
        b:SetText(string.format("%s %s(%d)|r", recipe.shortLabel, countColor, count))
        if (not onCD) and alchemyOpen and count > 0 then
            b:Enable()
        else
            b:Disable()
        end
    end
end

local function RefreshRoster()
    if not mainFrame or not mainFrame:IsShown() then return end
    local node = NS.GetRealmData()
    local settings = NS.GetSettings()
    if alchOnlyBox then
        alchOnlyBox:SetChecked(settings.alchemistsOnly and true or false)
    end

    local activeCount = 0
    for i = 1, #node.roster do
        if node.roster[i].enabled then
            activeCount = activeCount + 1
        end
    end

    for i = 1, #rosterRows do
        local row = rosterRows[i]
        local entry = node.roster[i]
        if entry then
            row:Show()
            row.check:SetChecked(entry.enabled and true or false)
            local charInfo = node.knownChars and node.knownChars[entry.name]
            local classHex = (charInfo and charInfo.classFile and NS.CLASS_COLORS[charInfo.classFile]) or "E6CC80"
            local nameColor = entry.enabled and ("|cff" .. classHex) or "|cff6e6e75"
            row.nameFS:SetText(nameColor .. entry.name .. "|r")

            local src = entry.source or "Manual"
            local srcHex = NS.SOURCE_COLORS[src] or "9D9D9D"
            row.srcFS:SetText("|cff" .. srcHex .. "[" .. src .. "]|r")
        else
            row:Hide()
        end
    end

    local stackSize = tonumber(settings.stackSize) or 5
    if stackValueText then
        stackValueText:SetText(tostring(stackSize))
    end
    local needed = activeCount * stackSize
    local available = NS.GetScarletRubyBagCount()

    if reqLabel then
        reqLabel:SetText(string.format("Required: |cffffffff%d|r |cff9d9d9d(%d x %d)|r", needed, activeCount, stackSize))
    end
    if stockLabel then
        local okStock = available >= needed and activeCount > 0
        local col = okStock and "|cff1eff00" or "|cffff2020"
        stockLabel:SetText(string.format("In Bags: %s%d|r", col, available))
    end

    local mState = NS.GetMailerState()
    if mState.mode == "IDLE" then
        local canStart, reason = NS.CanStartBatch()
        if canStart then
            sendBtn:Enable()
            sendBtn:SetText("Send It!")
        else
            sendBtn:Disable()
            sendBtn:SetText(reason)
        end
        retryBtn:Hide()
        skipBtn:Hide()
        if statusLabel then
            statusLabel:SetText("Status: " .. mState.statusText)
        end
    elseif mState.mode == "PAUSED" then
        sendBtn:Hide()
        retryBtn:Show()
        skipBtn:Show()
        if statusLabel then
            statusLabel:SetText("|cffff3b3b" .. mState.statusText .. "|r")
        end
    else
        sendBtn:Show()
        sendBtn:Enable()
        sendBtn:SetText("Pause")
        retryBtn:Hide()
        skipBtn:Hide()
        if statusLabel then
            statusLabel:SetText("|cffffd100" .. mState.statusText .. "|r")
        end
    end

    if queueLabel then
        local totalQ = #(mState.queue or {})
        if totalQ > 0 then
            queueLabel:SetText(string.format("Queue: %d / %d sent", mState.totalSent or 0, totalQ))
        else
            queueLabel:SetText(string.format("Active Alts: %d", activeCount))
        end
    end
end

local function SelectTab(tabKey)
    for k, panel in pairs(tabPanels) do
        if k == tabKey then
            panel:Show()
        else
            panel:Hide()
        end
    end
    for k, btn in pairs(tabButtons) do
        if k == tabKey then
            btn:SetBackdropBorderColor(1.0, 0.82, 0.0, 1)
            btn.label:SetTextColor(1.0, 0.82, 0.0)
        else
            btn:SetBackdropBorderColor(0.35, 0.29, 0.17, 1)
            btn.label:SetTextColor(0.62, 0.62, 0.62)
        end
    end
    if tabKey == "log" and NS.RefreshHistoryTab then
        NS.RefreshHistoryTab()
    elseif tabKey == "settings" and NS.RefreshSettingsTab then
        NS.RefreshSettingsTab()
    else
        RefreshTransmutes()
        RefreshRoster()
    end
end

local function ApplyWindowPosition()
    if not mainFrame then return end
    local s = NS.GetSettings()
    mainFrame:ClearAllPoints()
    if s.dockToMail and MailFrame and MailFrame:IsShown() then
        mainFrame:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, 0)
    else
        local pos = s.windowPos or {}
        mainFrame:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or "CENTER", pos.x or 0, pos.y or 0)
    end
end

local function BuildMainFrame()
    if mainFrame then return mainFrame end

    local f = CreateFrame("Frame", "AlchemistsAnonymousMainFrame", UIParent)
    f:SetSize(740, 430)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("DIALOG")
    NS.ApplyDarkFrameStyle(f, { 0.43, 0.36, 0.23 }, 0.97)
    f:Hide()

    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            self:StartMoving()
        end
    end)
    f:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
        local s = NS.GetSettings()
        if not (s.dockToMail and MailFrame and MailFrame:IsShown()) then
            local point, _, relPoint, xOfs, yOfs = self:GetPoint()
            s.windowPos = { point = point, relativePoint = relPoint, x = xOfs, y = yOfs }
        end
    end)

    -- Header Bar
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -13)
    title:SetText("|cffffd100AlchemistsAnonymous|r |cff9d9d9dv" .. NS.version .. "|r")

    local closeBtn = NS.CreateWoWButton(f, 22, 22, "x", true)
    closeBtn:SetPoint("TOPRIGHT", -12, -11)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local btnBatch = NS.CreateWoWButton(f, 130, 22, "Batch & Transmute", false)
    btnBatch:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
    btnBatch:SetScript("OnClick", function() SelectTab("batch") end)
    tabButtons.batch = btnBatch

    local btnLog = NS.CreateWoWButton(f, 92, 22, "History Log", false)
    btnLog:SetPoint("RIGHT", btnBatch, "LEFT", -6, 0)
    btnLog:SetScript("OnClick", function() SelectTab("log") end)
    tabButtons.log = btnLog

    local btnSettings = NS.CreateWoWButton(f, 80, 22, "Settings", false)
    btnSettings:SetPoint("RIGHT", btnLog, "LEFT", -6, 0)
    btnSettings:SetScript("OnClick", function() SelectTab("settings") end)
    tabButtons.settings = btnSettings

    local divider = f:CreateTexture(nil, "ARTWORK")
    divider:SetTexture("Interface\Buttons\WHITE8x8")
    divider:SetVertexColor(0.35, 0.29, 0.17, 1)
    divider:SetSize(708, 1)
    divider:SetPoint("TOPLEFT", 16, -40)

    -- ================= TAB 1: BATCH & TRANSMUTE =================
    local batchPanel = CreateFrame("Frame", nil, f)
    batchPanel:SetPoint("TOPLEFT", 14, -46)
    batchPanel:SetPoint("BOTTOMRIGHT", -14, 14)
    tabPanels.batch = batchPanel

    -- Quick Transmutes Box
    local txBox = CreateFrame("Frame", nil, batchPanel)
    txBox:SetSize(712, 114)
    txBox:SetPoint("TOPLEFT", 0, 0)
    NS.ApplyDarkFrameStyle(txBox, { 0.25, 0.25, 0.28 }, 0.95)

    local txTitle = txBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    txTitle:SetPoint("TOPLEFT", 10, -8)
    txTitle:SetText("|cffffd100QUICK TRANSMUTES|r")

    cdLabel = txBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cdLabel:SetPoint("TOPRIGHT", -10, -8)
    cdLabel:SetText("Transmute CD: Ready")

    local gemLbl = txBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    gemLbl:SetPoint("TOPLEFT", 10, -32)
    gemLbl:SetText("|cffe6cc80Gems:|r")

    local etLbl = txBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    etLbl:SetPoint("TOPLEFT", 10, -72)
    etLbl:SetText("|cffe6cc80Eternals:|r")

    local gemX = 66
    local etX = 66
    for i = 1, #NS.TRANSMUTES do
        local recipe = NS.TRANSMUTES[i]
        if recipe.category == "Gem" then
            local btn = NS.CreateWoWButton(txBox, 104, 26, recipe.shortLabel, false)
            btn:SetPoint("TOPLEFT", gemX, -26)
            btn:SetBackdropBorderColor(0.64, 0.21, 0.93, 1)
            btn.recipe = recipe
            btn:SetScript("OnClick", function(self)
                NS.TriggerTransmute(self.recipe)
                RefreshTransmutes()
                RefreshRoster()
            end)
            btn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(self.recipe.spellName, 1, 0.82, 0)
                GameTooltip:AddLine("Click to transmute 1 (Alchemy window open)", 0.85, 0.85, 0.85)
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            table.insert(transmuteButtons, btn)
            gemX = gemX + 107
        else
            local btn = NS.CreateWoWButton(txBox, 150, 26, recipe.shortLabel, false)
            btn:SetPoint("TOPLEFT", etX, -66)
            btn:SetBackdropBorderColor(0.12, 1.0, 0.0, 1)
            btn.recipe = recipe
            btn:SetScript("OnClick", function(self)
                NS.TriggerTransmute(self.recipe)
                RefreshTransmutes()
                RefreshRoster()
            end)
            btn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(self.recipe.spellName, 1, 0.82, 0)
                GameTooltip:AddLine("Click to transmute 1 (Alchemy window open)", 0.85, 0.85, 0.85)
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            table.insert(transmuteButtons, btn)
            etX = etX + 155
        end
    end

    -- Bottom Left: Alt Roster Box
    local rosterBox = CreateFrame("Frame", nil, batchPanel)
    rosterBox:SetSize(392, 246)
    rosterBox:SetPoint("TOPLEFT", 0, -122)
    NS.ApplyDarkFrameStyle(rosterBox, { 0.25, 0.25, 0.28 }, 0.95)

    local rTitle = rosterBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rTitle:SetPoint("TOPLEFT", 10, -10)
    rTitle:SetText("|cffffd100ALT ROSTER|r")

    alchOnlyBox = NS.CreateDarkCheckbox(rosterBox, "Alchemists only", function(checked)
        NS.GetSettings().alchemistsOnly = checked
    end)
    alchOnlyBox:SetPoint("TOPRIGHT", -105, -8)

    local btnImpAcct = NS.CreateWoWButton(rosterBox, 92, 20, "Import Acct", true)
    btnImpAcct:SetPoint("TOPLEFT", 10, -28)
    btnImpAcct:SetScript("OnClick", function()
        local s = NS.GetSettings()
        local added, skipped = NS.ImportCurrentAccount(s.alchemistsOnly)
        NS.Print(string.format("Imported %d same-account alt(s) (%d skipped).", added, skipped))
        RefreshRoster()
    end)

    local btnImpStr = NS.CreateWoWButton(rosterBox, 96, 20, "Import String", true)
    btnImpStr:SetPoint("LEFT", btnImpAcct, "RIGHT", 6, 0)
    btnImpStr:SetScript("OnClick", function() NS.FireCallback("OPEN_POPUP", "import") end)

    local btnExpStr = NS.CreateWoWButton(rosterBox, 86, 20, "Export Alts", false)
    btnExpStr:SetPoint("LEFT", btnImpStr, "RIGHT", 6, 0)
    btnExpStr:SetScript("OnClick", function() NS.FireCallback("OPEN_POPUP", "export") end)

    -- Roster Rows (up to 5 visible compact rows)
    for i = 1, 5 do
        local row = CreateFrame("Frame", nil, rosterBox)
        row:SetSize(372, 24)
        row:SetPoint("TOPLEFT", 10, -54 - ((i - 1) * 26))
        NS.ApplyDarkFrameStyle(row, { 0.18, 0.18, 0.22 }, 0.85)

        local chk = NS.CreateDarkCheckbox(row, "", function(checked)
            NS.ToggleAltEnabled(i, checked)
            RefreshRoster()
        end)
        chk:SetPoint("LEFT", 6, 0)
        row.check = chk

        local nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nameFS:SetPoint("LEFT", chk, "RIGHT", 8, 0)
        row.nameFS = nameFS

        local srcFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        srcFS:SetPoint("RIGHT", -68, 0)
        row.srcFS = srcFS

        local delBtn = CreateFrame("Button", nil, row)
        delBtn:SetSize(16, 16)
        delBtn:SetPoint("RIGHT", -4, 0)
        local delFS = delBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        delFS:SetPoint("CENTER")
        delFS:SetText("|cffff3b3bx|r")
        delBtn:SetScript("OnClick", function()
            NS.RemoveAltFromRoster(i)
            RefreshRoster()
        end)

        local downBtn = CreateFrame("Button", nil, row)
        downBtn:SetSize(16, 16)
        downBtn:SetPoint("RIGHT", delBtn, "LEFT", -2, 0)
        local downFS = downBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        downFS:SetPoint("CENTER")
        downFS:SetText("|cffffd100v|r")
        downBtn:SetScript("OnClick", function()
            NS.MoveAlt(i, 1)
            RefreshRoster()
        end)

        local upBtn = CreateFrame("Button", nil, row)
        upBtn:SetSize(16, 16)
        upBtn:SetPoint("RIGHT", downBtn, "LEFT", -2, 0)
        local upFS = upBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        upFS:SetPoint("CENTER")
        upFS:SetText("|cffffd100^|r")
        upBtn:SetScript("OnClick", function()
            NS.MoveAlt(i, -1)
            RefreshRoster()
        end)

        table.insert(rosterRows, row)
    end

    -- Manual Quick-Add Input
    addEditBox = NS.CreateDarkEditBox(rosterBox, 288, 24, false)
    addEditBox:SetPoint("BOTTOMLEFT", 10, 10)
    addEditBox:SetScript("OnEnterPressed", function(self)
        local added = NS.AddMultipleAlts(self:GetText(), "Manual")
        if added > 0 then
            self:SetText("")
            RefreshRoster()
        end
        self:ClearFocus()
    end)

    local addBtn = NS.CreateWoWButton(rosterBox, 76, 24, "+ Add", true)
    addBtn:SetPoint("LEFT", addEditBox, "RIGHT", 6, 0)
    addBtn:SetScript("OnClick", function()
        local added = NS.AddMultipleAlts(addEditBox:GetText(), "Manual")
        if added > 0 then
            addEditBox:SetText("")
            RefreshRoster()
        end
        addEditBox:ClearFocus()
    end)

    -- Bottom Right: Scarlet Ruby Dispatch Box
    local mailBox = CreateFrame("Frame", nil, batchPanel)
    mailBox:SetSize(312, 246)
    mailBox:SetPoint("TOPRIGHT", 0, -122)
    NS.ApplyDarkFrameStyle(mailBox, { 0.25, 0.25, 0.28 }, 0.95)

    local mTitle = mailBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mTitle:SetPoint("TOPLEFT", 10, -10)
    mTitle:SetText("|cffffd100SCARLET RUBY DISPATCH|r")

    local itemStrip = CreateFrame("Frame", nil, mailBox)
    itemStrip:SetSize(292, 24)
    itemStrip:SetPoint("TOPLEFT", 10, -28)
    NS.ApplyDarkFrameStyle(itemStrip, { 0.0, 0.44, 0.87 }, 0.9)

    local itemFS = itemStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    itemFS:SetPoint("LEFT", 8, 0)
    itemFS:SetText("|cff0070dd[Scarlet Ruby]|r")

    local idFS = itemStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    idFS:SetPoint("RIGHT", -8, 0)
    idFS:SetText("|cff9d9d9dID: 36919|r")

    local stackLbl = mailBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    stackLbl:SetPoint("TOPLEFT", 10, -64)
    stackLbl:SetText("|cffe6cc80Stack Size (1-20):|r")

    stackDropdown = NS.CreateWoWButton(mailBox, 84, 22, "5 v", false)
    stackDropdown:SetPoint("TOPRIGHT", -10, -59)
    stackValueText = stackDropdown.label
    stackDropdown:SetScript("OnClick", function(self)
        local cur = tonumber(NS.GetSettings().stackSize) or 5
        local nxt = (cur % 20) + 1
        NS.GetSettings().stackSize = nxt
        RefreshRoster()
    end)
    stackDropdown:SetScript("OnMouseWheel", function(self, delta)
        local cur = tonumber(NS.GetSettings().stackSize) or 5
        local nxt = cur + delta
        if nxt < 1 then nxt = 20 elseif nxt > 20 then nxt = 1 end
        NS.GetSettings().stackSize = nxt
        RefreshRoster()
    end)
    stackDropdown:EnableMouseWheel(true)

    reqLabel = mailBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    reqLabel:SetPoint("TOPLEFT", 10, -92)

    stockLabel = mailBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    stockLabel:SetPoint("TOPLEFT", 10, -112)

    sendBtn = NS.CreateWoWButton(mailBox, 292, 32, "Send It!", true)
    sendBtn:SetPoint("TOPLEFT", 10, -134)
    sendBtn:SetScript("OnClick", function()
        NS.StartOrToggleBatch()
        RefreshRoster()
    end)

    retryBtn = NS.CreateWoWButton(mailBox, 142, 32, "Retry Alt", true)
    retryBtn:SetPoint("TOPLEFT", 10, -134)
    retryBtn:SetScript("OnClick", function()
        NS.RetryCurrentAlt()
        RefreshRoster()
    end)
    retryBtn:Hide()

    skipBtn = NS.CreateWoWButton(mailBox, 142, 32, "Skip Alt", false)
    skipBtn:SetPoint("TOPRIGHT", -10, -134)
    skipBtn:SetScript("OnClick", function()
        NS.SkipCurrentAlt()
        RefreshRoster()
    end)
    skipBtn:Hide()

    local statusBox = CreateFrame("Frame", nil, mailBox)
    statusBox:SetSize(292, 54)
    statusBox:SetPoint("BOTTOMLEFT", 10, 10)
    NS.ApplyDarkFrameStyle(statusBox, { 0.18, 0.18, 0.22 }, 0.9)

    statusLabel = statusBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statusLabel:SetPoint("TOPLEFT", 8, -8)
    statusLabel:SetText("Status: Idle")

    queueLabel = statusBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    queueLabel:SetPoint("TOPLEFT", 8, -26)
    queueLabel:SetText("Queue: 0 / 0 sent")

    -- Tab 2 & Tab 3 Containers
    if NS.BuildHistoryTab then
        tabPanels.log = NS.BuildHistoryTab(f)
    end
    if NS.BuildSettingsTab then
        tabPanels.settings = NS.BuildSettingsTab(f)
    end

    mainFrame = f
    SelectTab("batch")
    return f
end

NS.RegisterCallback("ADDON_READY", function()
    BuildMainFrame()
end)

NS.RegisterCallback("TOGGLE_MAIN_FRAME", function()
    local f = BuildMainFrame()
    if f:IsShown() then
        f:Hide()
    else
        ApplyWindowPosition()
        f:Show()
        RefreshTransmutes()
        RefreshRoster()
    end
end)

NS.RegisterCallback("SET_MAIN_FRAME_SHOWN", function(show)
    local f = BuildMainFrame()
    if show then
        ApplyWindowPosition()
        f:Show()
        RefreshTransmutes()
        RefreshRoster()
    else
        f:Hide()
    end
end)

NS.RegisterCallback("OPEN_TAB", function(tabKey)
    local f = BuildMainFrame()
    ApplyWindowPosition()
    f:Show()
    SelectTab(tabKey or "batch")
end)

NS.RegisterCallback("MAIL_OPENED", function()
    if NS.GetSettings().autoOpenMail then
        local f = BuildMainFrame()
        ApplyWindowPosition()
        f:Show()
        SelectTab("batch")
    end
end)

NS.RegisterCallback("MAIL_ENDED", function()
    RefreshRoster()
end)

NS.RegisterCallback("TRADESKILL_CHANGED", function()
    RefreshTransmutes()
end)

NS.RegisterCallback("BAGS_CHANGED", function()
    RefreshTransmutes()
    RefreshRoster()
end)

NS.RegisterCallback("ROSTER_CHANGED", function()
    RefreshRoster()
end)

NS.RegisterCallback("MAILER_STATE_CHANGED", function()
    RefreshRoster()
end)

NS.RegisterCallback("WINDOW_POS_RESET", function()
    ApplyWindowPosition()
end)
