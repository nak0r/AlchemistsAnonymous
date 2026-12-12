local addonName, NS = ...

-- ---------------------------------------------------------------------------
-- Quick Mail panel: a small window that mirrors Step 3 (shared report from
-- UI/QueueReport.lua). Opened from the "AA Queue" button on the mailbox inbox,
-- and shown automatically at the mailbox when the main window is closed
-- (Settings: "Auto-open Quick Mail panel at Mailbox").
-- ---------------------------------------------------------------------------
local panel, report, inboxBtn

local function ApplyPosition()
    local pos = NS.GetSettings().quickMailPos
    panel:ClearAllPoints()
    if pos and pos.point then
        panel:SetPoint(pos.point, UIParent, pos.relativePoint or pos.point, pos.x or 0, pos.y or 0)
    elseif MailFrame then
        panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, 0)
    else
        panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function BuildPanel()
    if panel then return panel end
    local t = NS.GetActiveTheme()

    local p = CreateFrame("Frame", "AlchemistsAnonymousQuickMailFrame", UIParent)
    p:SetSize(224, 270)
    p:SetMovable(true)
    p:EnableMouse(true)
    p:SetClampedToScreen(true)
    p:SetFrameStrata("DIALOG")
    NS.RegisterWindow(p)
    NS.ApplyThemedSurface(p, "window", t.bgColor, t.accentColor)
    p:Hide()

    p:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then self:StartMoving() end
    end)
    p:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        NS.GetSettings().quickMailPos = { point = point, relativePoint = relPoint, x = x, y = y }
    end)

    local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -12)
    title:SetText("|cff" .. t.headerGold .. "MAIL QUEUE|r")
    p.titleFS = title

    local closeBtn = NS.CreateWoWButton(p, 18, 18, "x", false)
    closeBtn:SetPoint("TOPRIGHT", -8, -9)
    closeBtn._customFill = { 0, 0, 0, 0 }
    closeBtn._customBorder = { 0, 0, 0, 0 }
    closeBtn:RefreshTheme()
    closeBtn:SetScript("OnClick", function() p:Hide() end)

    local fullBtn = NS.CreateWoWButton(p, 52, 18, "Full UI", false)
    fullBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    fullBtn:SetScript("OnClick", function()
        p:Hide()
        NS.FireCallback("OPEN_TAB", "batch")
    end)

    report = NS.CreateQueueReport(p, p)

    p:SetScript("OnShow", function() report:Refresh() end)
    p:SetScript("OnHide", function()
        -- The Details popout opens beside this panel; close it with us unless
        -- the main window is the one using it.
        local main = AlchemistsAnonymousMainFrame
        if NS.IsQueuePopoutShown and NS.IsQueuePopoutShown() and not (main and main:IsShown()) then
            NS.SetQueuePopoutShown(false)
        end
    end)

    panel = p
    return p
end

function NS.ShowQuickMail()
    local p = BuildPanel()
    ApplyPosition()
    p:Show()
    NS.PlaceWindowClear(p)
    report:Refresh()
end

function NS.ToggleQuickMail()
    local p = BuildPanel()
    if p:IsShown() then
        p:Hide()
    else
        NS.ShowQuickMail()
    end
end

-- "AA Queue" button on the mailbox Inbox tab
local function CreateInboxButton()
    if inboxBtn or not InboxFrame then return end
    inboxBtn = NS.CreateWoWButton(InboxFrame, 70, 20, "AA Queue", true)
    -- Outside the window's top-right edge, above the dropdown and x buttons,
    -- nudged left of the curved corner. Anchored to the close button, which
    -- marks the visible corner in both the default UI and ElvUI.
    local closeBtn = InboxCloseButton or MailFrameCloseButton
    if closeBtn then
        inboxBtn:SetPoint("BOTTOMRIGHT", closeBtn, "TOPRIGHT", -12, 4)
    elseif MailFrame then
        inboxBtn:SetPoint("BOTTOMRIGHT", MailFrame, "TOPRIGHT", -40, 0)
    end
    inboxBtn:SetFrameLevel(InboxFrame:GetFrameLevel() + 5)
    inboxBtn:SetScript("OnClick", function() NS.ToggleQuickMail() end)
    inboxBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("AlchemistsAnonymous Mail Queue", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Opens the Quick Mail panel (same as Step 3).", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    inboxBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

NS.RegisterCallback("ADDON_READY", CreateInboxButton)

-- Registered after MainFrame.lua's handler (load order), so the main window
-- has already decided whether to auto-open by the time this runs.
NS.RegisterCallback("MAIL_OPENED", function()
    CreateInboxButton()
    local main = AlchemistsAnonymousMainFrame
    if NS.GetSettings().quickMailAutoOpen ~= false and not (main and main:IsShown()) then
        NS.ShowQuickMail()
    end
end)

NS.RegisterCallback("MAIL_ENDED", function()
    if panel then panel:Hide() end
end)

NS.RegisterCallback("THEME_CHANGED", function()
    if not panel then return end
    local t = NS.GetActiveTheme()
    NS.ApplyThemedSurface(panel, "window", t.bgColor, t.accentColor)
    panel.titleFS:SetText("|cff" .. t.headerGold .. "MAIL QUEUE|r")
    report:Refresh()
end)
