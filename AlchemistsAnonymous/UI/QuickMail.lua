local addonName, NS = ...

-- ---------------------------------------------------------------------------
-- Quick Mail panel: a small window that mirrors Step 3 (shared report from
-- UI/QueueReport.lua). Opened from the "AA Queue" button in the mailbox tab row,
-- and shown beside the mailbox automatically when the main window is closed
-- (Settings: "Auto-open Quick Mail panel at Mailbox").
-- ---------------------------------------------------------------------------
local panel, report, inboxBtn

-- Top-aligned with the mailbox's visible edge, not its larger frame.
local function AnchorBesideMailbox()
    local region, _, ir, it = NS.GetVisibleRegion(MailFrame)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", region, "TOPRIGHT", 6 - ir, -it)
end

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
    p:SetSize(224, 290)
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

    -- "Never show": stops the panel auto-opening at the mailbox (the AA Queue
    -- button still opens it). Checking it turns off Auto-open in Settings, and
    -- turning Auto-open back on clears it.
    local neverBox = NS.CreateDarkCheckbox(p, "Never show", function(v)
        local s = NS.GetSettings()
        s.quickMailNeverShow = v
        if v then s.quickMailAutoOpen = false end
        NS.FireCallback("SETTINGS_CHANGED")
    end)
    neverBox:SetPoint("TOPLEFT", 10, -242)
    p.neverBox = neverBox

    p:SetScript("OnShow", function()
        neverBox:SetChecked(NS.GetSettings().quickMailNeverShow and true or false)
        report:Refresh()
    end)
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

-- At the mailbox (auto-open or the AA Queue button) the panel always opens
-- next to it; if that spot is taken, other spots around the mailbox are tried
-- before spots beside our other windows. The saved dragged position is only a
-- fallback when the mailbox isn't open.
function NS.ShowQuickMail()
    local p = BuildPanel()
    local atMailbox = MailFrame and MailFrame:IsShown()
    if atMailbox then AnchorBesideMailbox() else ApplyPosition() end
    p:Show()
    NS.PlaceWindowClear(p, atMailbox and { prefer = MailFrame } or nil)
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

-- "AA Queue" button in the mailbox's bottom tab row (Inbox / Send Mail and
-- any tabs other addons add, e.g. a History tab). It sits right of whichever
-- tab in that row is rightmost, re-checked each time the mailbox opens, so it
-- never covers a tab added by another addon.
-- True if f is anchored (directly or through a chain) to our button; anchoring
-- the button to such a frame would be circular.
local function AnchoredToButton(f)
    for _ = 1, 10 do
        local found
        for n = 1, f:GetNumPoints() do
            local _, rel = f:GetPoint(n)
            if rel == inboxBtn then return true end
            if rel and rel ~= UIParent and rel ~= MailFrame then found = rel end
        end
        if not found then return false end
        f = found
    end
    return false
end

local function FindRightmostMailTab()
    local tab1 = MailFrameTab1
    if not tab1 or not tab1:GetBottom() then return nil end
    local rowB, rowT = tab1:GetBottom(), tab1:GetTop()
    local best, bestR
    local function consider(f)
        if not f or f == inboxBtn or not f:IsShown() or AnchoredToButton(f) then return end
        local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
        if not (l and r and b and t) then return end
        local mid = (b + t) / 2
        if mid >= rowB and mid <= rowT and l >= tab1:GetLeft() - 1 and (not bestR or r > bestR) then
            best, bestR = f, r
        end
    end
    local i = 1
    while _G["MailFrameTab" .. i] do
        consider(_G["MailFrameTab" .. i])
        i = i + 1
    end
    -- Tabs other addons parent to the mailbox under their own names.
    local kids = { MailFrame:GetChildren() }
    for k = 1, #kids do
        if kids[k]:IsObjectType("Button") then consider(kids[k]) end
    end
    return best
end

local function PositionInboxButton()
    if not inboxBtn then return end
    inboxBtn:ClearAllPoints()
    local tab = FindRightmostMailTab()
    if tab then
        inboxBtn:SetPoint("LEFT", tab, "RIGHT", 4, 0)
    else
        inboxBtn:SetPoint("BOTTOMLEFT", MailFrame, "BOTTOMLEFT", 180, 50)
    end
end

local function CreateInboxButton()
    if inboxBtn or not MailFrame then return end
    inboxBtn = NS.CreateWoWButton(MailFrame, 70, 20, "AA Queue", true)
    inboxBtn:SetFrameLevel(MailFrame:GetFrameLevel() + 5)
    inboxBtn:SetScript("OnClick", function() NS.ToggleQuickMail() end)
    inboxBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("AlchemistsAnonymous Mail Queue", 0.92, 0.84, 0.52)
        GameTooltip:AddLine("Opens the Quick Mail panel (same as Step 3).", 0.78, 0.80, 0.85, true)
        GameTooltip:Show()
    end)
    inboxBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    PositionInboxButton()
end

NS.RegisterCallback("ADDON_READY", CreateInboxButton)

-- Mailbox open work runs a moment after MAIL_SHOW, once the mailbox and any
-- tabs other addons add on MAIL_SHOW are laid out.
local MAIL_SETTLE = 0.05
local pendingAutoOpen = false
local settle = CreateFrame("Frame")
settle:Hide()
settle:SetScript("OnUpdate", function(self, elapsed)
    self.t = (self.t or 0) + elapsed
    if self.t < MAIL_SETTLE then return end
    self:Hide()
    if not (MailFrame and MailFrame:IsShown()) then return end
    PositionInboxButton()
    if pendingAutoOpen then
        pendingAutoOpen = false
        local main = AlchemistsAnonymousMainFrame
        if not (main and main:IsShown()) then NS.ShowQuickMail() end
    end
end)

-- Registered after MainFrame.lua's handler (load order), so the main window
-- has already decided whether to auto-open by the time this runs.
NS.RegisterCallback("MAIL_OPENED", function()
    CreateInboxButton()
    local s = NS.GetSettings()
    pendingAutoOpen = s.quickMailAutoOpen ~= false and not s.quickMailNeverShow
    settle.t = 0
    settle:Show()
end)

NS.RegisterCallback("MAIL_ENDED", function()
    pendingAutoOpen = false
    if panel then panel:Hide() end
end)

NS.RegisterCallback("SETTINGS_CHANGED", function()
    if panel and panel.neverBox then
        panel.neverBox:SetChecked(NS.GetSettings().quickMailNeverShow and true or false)
    end
end)

NS.RegisterCallback("THEME_CHANGED", function()
    if not panel then return end
    local t = NS.GetActiveTheme()
    NS.ApplyThemedSurface(panel, "window", t.bgColor, t.accentColor)
    panel.titleFS:SetText("|cff" .. t.headerGold .. "MAIL QUEUE|r")
    report:Refresh()
end)
