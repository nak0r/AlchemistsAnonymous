local addonName, NS = ...

local settingsPanel, delayValueFS, themeBtn, boxes = nil, nil, nil, {}
local subjectBox

-- Alt roster manager (right column): every alt with Sync and x (remove)
local ROSTER_ROWS = 14
local rosterRowsUI = {}
local rosterOffset = 0
local rosterCountFS, rosterScrollFS, rosterScrollBar

-- Account sync controls
local syncEnableBox, syncStatusFS, autoSyncBox

local function FormatAgo(at)
    local d = math.max(0, time() - (tonumber(at) or 0))
    if d < 60 then return "just now" end
    if d < 3600 then return string.format("%dm ago", math.floor(d / 60)) end
    if d < 86400 then return string.format("%dh ago", math.floor(d / 3600)) end
    return string.format("%dd ago", math.floor(d / 86400))
end

local function RefreshSyncStatus()
    if not syncStatusFS then return end
    local last = NS.GetLastSync and NS.GetLastSync()
    if last and last.name and last.at then
        local mode = (last.auto == true and "auto") or (last.auto == false and "manual") or nil
        local when = date("%Y%m%d", last.at) == date("%Y%m%d") and date("%H:%M", last.at) or date("%b %d %H:%M", last.at)
        syncStatusFS:SetText(string.format("|cff8e939eLast sync:|r |cffe6e8ed%s|r%s |cff8e939e· %s · %s|r",
            last.name, mode and (" |cff8e939e(" .. mode .. ")|r") or "", when, FormatAgo(last.at)))
    else
        syncStatusFS:SetText("|cff8e939eLast sync: never|r")
    end
end

local function RefreshSyncSection()
    if not syncEnableBox then return end
    syncEnableBox:SetChecked((NS.IsSyncEnabled and NS.IsSyncEnabled()) and true or false)
    if autoSyncBox then
        autoSyncBox:SetChecked(NS.GetSettings().autoSync ~= false)
        if NS.IsSyncEnabled and NS.IsSyncEnabled() then autoSyncBox:Enable() else autoSyncBox:Disable() end
    end
    RefreshSyncStatus()
end

local function RefreshRosterList()
    if #rosterRowsUI == 0 then return end
    local node = NS.GetRealmData()
    local roster = (node and node.roster) or {}
    local total = #roster
    local maxOffset = math.max(0, total - ROSTER_ROWS)
    if rosterOffset > maxOffset then rosterOffset = maxOffset end
    if rosterOffset < 0 then rosterOffset = 0 end

    local sorted = NS.GetOrderedRosterView()

    for i = 1, ROSTER_ROWS do
        local row = rosterRowsUI[i]
        local idx = i + rosterOffset
        local entry = sorted[idx] and sorted[idx].entry
        if entry then
            local charInfo = NS.GetCharInfo(entry.name)
            local classHex = (charInfo and charInfo.classFile and NS.CLASS_COLORS[charInfo.classFile]) or "D8DCE3"
            row.nameFS:SetText(string.format("|cff%s%s|r", classHex, entry.name))
            row.syncBtn.altName = entry.name
            if NS.IsSyncEnabled and NS.IsSyncEnabled() then row.syncBtn:Enable() else row.syncBtn:Disable() end
            row.syncBtn:SetScript("OnClick", function()
                NS.StartSync(entry.name)
            end)
            row.delBtn.altName = entry.name
            row.delBtn:SetScript("OnClick", function()
                -- Look the name up again in case the roster changed under us
                local r = NS.GetRealmData().roster or {}
                for k = 1, #r do
                    if r[k].name == entry.name then
                        NS.RemoveAltFromRoster(k)
                        break
                    end
                end
            end)
            row:Show()
        else
            row:Hide()
        end
    end

    if rosterCountFS then
        rosterCountFS:SetText(string.format("|cff8e939e(%d alt%s)|r", total, total == 1 and "" or "s"))
    end
    if rosterScrollBar then
        rosterScrollBar:SetScrollState(rosterOffset, maxOffset, ROSTER_ROWS, total)
    end
    if rosterScrollFS then
        if total > ROSTER_ROWS then
            rosterScrollFS:SetText(string.format("|cff8e939e%d-%d/%d (Scroll)|r", rosterOffset + 1, math.min(total, rosterOffset + ROSTER_ROWS), total))
        elseif total == 0 then
            rosterScrollFS:SetText("|cff8e939eNo alts yet. Add them in Step 2 or with Import.|r")
        else
            rosterScrollFS:SetText("")
        end
    end
end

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
    if boxes.quickMailAutoOpen then boxes.quickMailAutoOpen:SetChecked(s.quickMailAutoOpen ~= false) end
    if boxes.showQuickTransmuteOnLogin then boxes.showQuickTransmuteOnLogin:SetChecked(s.showQuickTransmuteOnLogin and true or false) end
    if boxes.quickTransmuteOnlyIfProfession then boxes.quickTransmuteOnlyIfProfession:SetChecked(s.quickTransmuteOnlyIfProfession and true or false) end
    if boxes.quickTransmuteOnlyIfReady then boxes.quickTransmuteOnlyIfReady:SetChecked(s.quickTransmuteOnlyIfReady and true or false) end
    if boxes.autoDisableSent then boxes.autoDisableSent:SetChecked(s.autoDisableSent and true or false) end
    if boxes.autoSkipOnFail then boxes.autoSkipOnFail:SetChecked(s.autoSkipOnFail and true or false) end
    if subjectBox and not subjectBox:HasFocus() then subjectBox:SetText(s.mailSubjectFmt or "") end
    RefreshRosterList()
    RefreshSyncSection()
end

function NS.BuildSettingsTab(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", 40, -48) -- 784 wide, centered in the 864 window
    panel:SetPoint("BOTTOMRIGHT", -40, 16)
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

    boxes.quickMailAutoOpen = NS.CreateDarkCheckbox(panel, "Auto-open Quick Mail at Mailbox (if main window is closed)", function(v)
        local s = NS.GetSettings()
        s.quickMailAutoOpen = v
        if v then s.quickMailNeverShow = false end
        NS.FireCallback("SETTINGS_CHANGED")
    end)
    boxes.quickMailAutoOpen:SetPoint("TOPLEFT", 12, -48)

    boxes.showQuickTransmuteOnLogin = NS.CreateDarkCheckbox(panel, "Show Quick Transmute panel once on login", function(v)
        NS.GetSettings().showQuickTransmuteOnLogin = v
    end)
    boxes.showQuickTransmuteOnLogin:SetPoint("TOPLEFT", 12, -76)

    boxes.quickTransmuteOnlyIfProfession = NS.CreateDarkCheckbox(panel, "Only if character has Alchemy or Jewelcrafting", function(v)
        NS.GetSettings().quickTransmuteOnlyIfProfession = v and true or false
    end)
    boxes.quickTransmuteOnlyIfProfession:SetPoint("TOPLEFT", 32, -104)

    boxes.quickTransmuteOnlyIfReady = NS.CreateDarkCheckbox(panel, "Only if relevant cooldowns are ready", function(v)
        NS.GetSettings().quickTransmuteOnlyIfReady = v and true or false
    end)
    boxes.quickTransmuteOnlyIfReady:SetPoint("TOPLEFT", 32, -132)

    boxes.autoDisableSent = NS.CreateDarkCheckbox(panel, "Uncheck alt automatically after sending stack", function(v)
        NS.GetSettings().autoDisableSent = v
    end)
    boxes.autoDisableSent:SetPoint("TOPLEFT", 12, -160)

    boxes.autoSkipOnFail = NS.CreateDarkCheckbox(panel, "Auto-skip alt after max retries (instead of pausing)", function(v)
        NS.GetSettings().autoSkipOnFail = v
    end)
    boxes.autoSkipOnFail:SetPoint("TOPLEFT", 12, -188)

    delayValueFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    delayValueFS:SetPoint("TOPLEFT", 12, -222)

    local decBtn = NS.CreateWoWButton(panel, 36, 22, "-0.2", false)
    decBtn:SetPoint("TOPLEFT", 180, -217)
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
    rosterToolsLbl:SetPoint("TOPLEFT", 12, -258)
    rosterToolsLbl:SetText("|cffb4b8c2Roster Import / Export:|r")

    local btnImpAcct = NS.CreateWoWButton(panel, 114, 22, "Import Acct", true)
    btnImpAcct:SetPoint("TOPLEFT", 12, -280)
    btnImpAcct:SetScript("OnClick", function()
        NS.FireCallback("OPEN_ACCOUNT_IMPORT")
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

    -- Batch mail subject template
    local subjectLbl = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    subjectLbl:SetPoint("TOPLEFT", 12, -318)
    subjectLbl:SetText("|cffb4b8c2Batch Mail Subject:|r")

    subjectBox = NS.CreateDarkEditBox(panel, 362, 22, false)
    subjectBox:SetPoint("TOPLEFT", 12, -336)
    subjectBox:SetMaxLetters(64)
    subjectBox:SetScript("OnTextChanged", function(self, userInput)
        if userInput then NS.GetSettings().mailSubjectFmt = self:GetText() end
    end)
    subjectBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    subjectBox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Batch Mail Subject", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("{item} becomes the item name, {amount} the stack size. Mails with several items list each one (e.g. \"Scarlet Ruby x5, Autumn's Glow x3\") and {amount} is the total. Leave empty to use just the item name.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    subjectBox:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local subjectHint = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    subjectHint:SetPoint("TOPLEFT", subjectBox, "BOTTOMLEFT", 2, -4)
    subjectHint:SetText("|cff8e939eUse {item} and {amount}. Empty = item name only.|r")

    -- Alt Roster manager (right column)
    local rosterLbl = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rosterLbl:SetPoint("TOPLEFT", 396, -16)
    rosterLbl:SetText("|cffb4b8c2Alt Roster:|r")

    rosterCountFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rosterCountFS:SetPoint("LEFT", rosterLbl, "RIGHT", 6, 0)

    local list = CreateFrame("Frame", nil, panel)
    list:SetPoint("TOPLEFT", 396, -36)
    list:SetSize(372, ROSTER_ROWS * 22 + 6)
    NS.ApplyThemedSurface(list, "input")
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        rosterOffset = rosterOffset - delta
        RefreshRosterList()
    end)

    for i = 1, ROSTER_ROWS do
        local row = CreateFrame("Frame", nil, list)
        row:SetSize(348, 20)
        row:SetPoint("TOPLEFT", 6, -4 - ((i - 1) * 22))
        NS.ApplyThemedSurface(row, "row")

        row.nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.nameFS:SetPoint("LEFT", 8, 0)
        row.nameFS:SetJustifyH("LEFT")

        local delBtn = CreateFrame("Button", nil, row)
        delBtn:SetSize(16, 16)
        delBtn:SetPoint("RIGHT", -4, 0)
        local delFS = delBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        delFS:SetPoint("CENTER")
        delFS:SetText("|cffd96b6bx|r")
        delBtn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("Remove " .. (self.altName or "alt") .. " from roster", 0.90, 0.55, 0.45)
            GameTooltip:Show()
        end)
        delBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.delBtn = delBtn

        local syncBtn = NS.CreateWoWButton(row, 42, 16, "Sync", false)
        syncBtn:SetPoint("RIGHT", delBtn, "LEFT", -6, 0)
        syncBtn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("Sync with " .. (self.altName or "this alt"), 0.92, 0.84, 0.52)
            GameTooltip:AddLine("Swaps class and cooldown info with this character. It must be online on your other account (same realm and faction), and that account must have this character in its roster.", 0.78, 0.80, 0.85, true)
            GameTooltip:Show()
        end)
        syncBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.syncBtn = syncBtn

        row:Hide()
        rosterRowsUI[i] = row
    end

    rosterScrollBar = NS.CreateFlatScrollbar(list, 6, ROSTER_ROWS * 22 - 2, function(newOffset)
        rosterOffset = newOffset
        RefreshRosterList()
    end)
    rosterScrollBar:SetPoint("TOPLEFT", 360, -4)

    rosterScrollFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rosterScrollFS:SetPoint("TOP", list, "BOTTOM", 0, -4)

    -- Account Sync header: enable toggle + last-sync status (right column, under the roster)
    local syncLbl = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    syncLbl:SetPoint("TOPLEFT", 396, -382)
    syncLbl:SetText("|cffb4b8c2Account Sync:|r")

    syncEnableBox = NS.CreateDarkCheckbox(panel, "Enabled", function(v)
        NS.GetSettings().syncEnabled = v and true or false
        RefreshSyncSection()
        RefreshRosterList()
    end)
    syncEnableBox:SetPoint("LEFT", syncLbl, "RIGHT", 10, 0)
    syncEnableBox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Account Sync", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Shares class, cooldown and transmute history info only, using the Sync button beside each alt. Transmute history you have from other accounts' alts is passed along too, so every synced account ends up with the same counts. Syncs are accepted only from alts in your roster. When off, this account ignores incoming syncs.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    syncEnableBox:SetScript("OnLeave", function() GameTooltip:Hide() end)

    autoSyncBox = NS.CreateDarkCheckbox(panel, "Auto-sync", function(v)
        NS.GetSettings().autoSync = v and true or false
        if v and NS.AutoSyncPing then NS.AutoSyncPing() end
    end)
    autoSyncBox:SetPoint("LEFT", syncEnableBox, "RIGHT", 70, 0)
    autoSyncBox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Auto-sync", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("On login and after crafting. On login, quietly checks which roster alts from your other accounts are online and syncs with them. After you craft, the new cooldown is sent to those alts. Each account needs the other's characters in its roster.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    autoSyncBox:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Small status text: when the last sync happened and with whom
    syncStatusFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    syncStatusFS:SetPoint("TOPLEFT", panel, "TOPLEFT", 396, -402)
    syncStatusFS:SetJustifyH("LEFT")
    -- Keep the "x m ago" fresh while the tab is open
    local statusTicker = CreateFrame("Frame", nil, panel)
    local tick = 0
    statusTicker:SetScript("OnUpdate", function(self, elapsed)
        tick = tick + elapsed
        if tick >= 30 then
            tick = 0
            RefreshSyncStatus()
        end
    end)

    local resetBtn = NS.CreateWoWButton(panel, 130, 26, "Reset Defaults", false)
    resetBtn:SetPoint("BOTTOMLEFT", 12, 12)
    resetBtn:SetScript("OnClick", function()
        NS.ResetSettingsToDefault()
        NS.RefreshSettingsTab()
    end)

    -- Transmute history reset: first click arms it, a second within 4s resets
    local histBtn = NS.CreateWoWButton(panel, 130, 26, "Reset History", false)
    histBtn:SetPoint("LEFT", resetBtn, "RIGHT", 8, 0)
    local armedAt
    local function Disarm()
        armedAt = nil
        histBtn:SetScript("OnUpdate", nil)
        histBtn.label:SetText("Reset History")
    end
    histBtn:SetScript("OnClick", function(self)
        if armedAt then
            Disarm()
            if NS.ResetTransmuteStats then NS.ResetTransmuteStats() end
            NS.Print("Transmute history (incl. Icy Prism contents) reset. Your other accounts reset on their next sync.")
            return
        end
        armedAt = GetTime()
        self.label:SetText("Click to confirm")
        self:SetScript("OnUpdate", function()
            if armedAt and GetTime() - armedAt > 4 then Disarm() end
        end)
    end)
    histBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Reset Transmute History", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Clears the transmute counts and Icy Prism contents for all characters and starts counting from today. Synced accounts reset too on their next sync.", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    histBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    NS.RegisterCallback("SETTINGS_CHANGED", NS.RefreshSettingsTab)
    NS.RegisterCallback("ROSTER_CHANGED", NS.RefreshSettingsTab)
    return panel
end
