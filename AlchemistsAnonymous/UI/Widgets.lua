local addonName, NS = ...

local styledFrames = setmetatable({}, { __mode = "k" })

local function GuardSkinning(frame)
    if not frame then return end
    frame._NoElvUISkin = true
    frame.skipElvUISkin = true
end

-- Role can be "window", "panel", "row", "input", or "custom"
function NS.ApplyThemedSurface(frame, role, customBg, customBorder)
    GuardSkinning(frame)
    local theme = NS.GetActiveTheme()
    role = role or "panel"

    local bg = customBg
    local bdr = customBorder
    if not bg then
        if role == "window" then
            bg = theme.bgColor
        elseif role == "row" then
            bg = theme.rowColor
        elseif role == "input" then
            bg = theme.btnNormal
        else
            bg = theme.panelColor
        end
    end
    if not bdr then
        if role == "window" then
            bdr = theme.borderColor
        else
            bdr = theme.subBorder
        end
    end

    if frame.SetBackdrop then
        frame:SetBackdrop(nil)
    end

    if not frame._aaBg then
        local tex = frame:CreateTexture(nil, "BACKGROUND")
        tex:SetPoint("TOPLEFT", 1, -1)
        tex:SetPoint("BOTTOMRIGHT", -1, 1)
        frame._aaBg = tex
    end
    frame._aaBg:SetTexture(bg[1], bg[2], bg[3], bg[4] or 0.94)

    if not frame._aaBorders then
        local top = frame:CreateTexture(nil, "BORDER")
        top:SetPoint("TOPLEFT", 0, 0)
        top:SetPoint("TOPRIGHT", 0, 0)
        top:SetHeight(1)

        local bottom = frame:CreateTexture(nil, "BORDER")
        bottom:SetPoint("BOTTOMLEFT", 0, 0)
        bottom:SetPoint("BOTTOMRIGHT", 0, 0)
        bottom:SetHeight(1)

        local left = frame:CreateTexture(nil, "BORDER")
        left:SetPoint("TOPLEFT", 0, 0)
        left:SetPoint("BOTTOMLEFT", 0, 0)
        left:SetWidth(1)

        local right = frame:CreateTexture(nil, "BORDER")
        right:SetPoint("TOPRIGHT", 0, 0)
        right:SetPoint("BOTTOMRIGHT", 0, 0)
        right:SetWidth(1)

        frame._aaBorders = { top, bottom, left, right }
    end

    frame.SetFlatBorderColor = function(self, cr, cg, cb, ca)
        if not self._aaBorders then return end
        for i = 1, 4 do
            self._aaBorders[i]:SetTexture(cr, cg, cb, ca or 1)
        end
    end

    frame.SetSurfaceFill = function(self, fr, fg, fb, fa)
        if self._aaBg then
            self._aaBg:SetTexture(fr, fg, fb, fa or 0.94)
        end
    end

    frame.SetHorizontalGradient = function(self, leftRGBA, rightRGBA)
        if not self._aaGrad then
            local g = self:CreateTexture(nil, "ARTWORK")
            g:SetPoint("TOPLEFT", 1, -1)
            g:SetPoint("BOTTOMRIGHT", -1, 1)
            g:SetTexture(1, 1, 1, 1)
            self._aaGrad = g
        end
        if leftRGBA and rightRGBA then
            self._aaGrad:Show()
            self._aaGrad:SetGradientAlpha(
                "HORIZONTAL",
                leftRGBA[1], leftRGBA[2], leftRGBA[3], leftRGBA[4] or 0.72,
                rightRGBA[1], rightRGBA[2], rightRGBA[3], rightRGBA[4] or 0.72
            )
        else
            self._aaGrad:Hide()
        end
    end

    frame:SetFlatBorderColor(bdr[1], bdr[2], bdr[3], bdr[4] or 1)
    frame._aaRole = role
    styledFrames[frame] = true
end

function NS.ApplyDarkFrameStyle(frame, borderColor, bgAlpha)
    local bg = bgAlpha and { 0.09, 0.10, 0.12, bgAlpha } or nil
    NS.ApplyThemedSurface(frame, "panel", bg, borderColor)
end

function NS.RefreshAllThemedWidgets()
    for frame in pairs(styledFrames) do
        if frame and frame._aaRole and not frame._aaCustomStyled then
            NS.ApplyThemedSurface(frame, frame._aaRole)
        elseif frame and frame.RefreshTheme then
            frame:RefreshTheme()
        end
    end
end

function NS.CreateWoWButton(parent, width, height, label, isPrimary)
    local btn = CreateFrame("Button", nil, parent)
    GuardSkinning(btn)
    btn:SetSize(width, height)
    btn._isPrimary = isPrimary and true or false
    btn._aaCustomStyled = true

    local iconTex = btn:CreateTexture(nil, "OVERLAY")
    iconTex:SetSize(14, 14)
    iconTex:SetPoint("LEFT", 6, 0)
    iconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    iconTex:Hide()
    btn.icon = iconTex

    local labelFS = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    labelFS:SetPoint("CENTER", 0, 0)
    labelFS:SetText(label or "")
    btn.label = labelFS

    function btn:SetIcon(texturePath)
        if texturePath then
            self.icon:SetTexture(texturePath)
            self.icon:Show()
            self.label:ClearAllPoints()
            self.label:SetPoint("LEFT", self.icon, "RIGHT", 2, 0)
            self.label:SetPoint("RIGHT", self, "RIGHT", -1, 0)
            self.label:SetJustifyH("LEFT")
        else
            self.icon:Hide()
            self.label:ClearAllPoints()
            self.label:SetPoint("LEFT", self, "LEFT", 4, 0)
            self.label:SetPoint("RIGHT", self, "RIGHT", -4, 0)
            self.label:SetJustifyH("CENTER")
        end
    end

    btn.RefreshTheme = function(self)
        local t = NS.GetActiveTheme()
        local fill = self._customFill or (self._isPrimary and t.btnPrimary or t.btnNormal)
        local bdr = self._customBorder or (self._isPrimary and t.accentColor or t.subBorder)
        NS.ApplyThemedSurface(self, "custom", fill, bdr)
        self._aaCustomStyled = true

        if self:IsEnabled() then
            if self._gradFrom and self._gradTo then
                self:SetHorizontalGradient(self._gradFrom, self._gradTo)
            elseif self.SetHorizontalGradient then
                self:SetHorizontalGradient(nil, nil)
            end
            self.label:SetTextColor(0.95, 0.94, 0.90)
            if self.icon then
                self.icon:SetDesaturated(false)
                self.icon:SetAlpha(1.0)
            end
        else
            if self.SetHorizontalGradient then
                self:SetHorizontalGradient(nil, nil)
            end
            self:SetSurfaceFill(0.13, 0.13, 0.15, 0.65)
            self:SetFlatBorderColor(0.25, 0.25, 0.28, 0.65)
            self.label:SetTextColor(0.45, 0.47, 0.51)
            -- Icons stay in full colour; only the fill and border show disabled.
            if self.icon then
                self.icon:SetDesaturated(false)
                self.icon:SetAlpha(1.0)
            end
        end
    end

    btn:RefreshTheme()

    btn:SetScript("OnEnter", function(self)
        if not self:IsEnabled() then return end
        local t = NS.GetActiveTheme()
        local hi = self._customHoverFill or (self._isPrimary and t.btnPrimHi or t.btnNormalHi)
        self:SetSurfaceFill(hi[1], hi[2], hi[3], hi[4] or 0.96)
        if self._gradFrom and self._gradTo then
            local hiFrom = { math.min(1, self._gradFrom[1] * 1.25), math.min(1, self._gradFrom[2] * 1.25), math.min(1, self._gradFrom[3] * 1.25), 0.90 }
            local hiTo   = { math.min(1, self._gradTo[1] * 1.25),   math.min(1, self._gradTo[2] * 1.25),   math.min(1, self._gradTo[3] * 1.25),   0.90 }
            self:SetHorizontalGradient(hiFrom, hiTo)
        end
        self:SetFlatBorderColor(t.accentColor[1], t.accentColor[2], t.accentColor[3], 0.95)
    end)

    btn:SetScript("OnLeave", function(self)
        self:RefreshTheme()
    end)

    local origDisable = btn.Disable
    btn.Disable = function(self)
        origDisable(self)
        self:RefreshTheme()
    end

    local origEnable = btn.Enable
    btn.Enable = function(self)
        origEnable(self)
        self:RefreshTheme()
    end

    function btn:SetText(txt)
        self.label:SetText(txt)
    end

    return btn
end

function NS.CreateDarkCheckbox(parent, labelText, onToggle)
    local box = CreateFrame("CheckButton", nil, parent)
    GuardSkinning(box)
    box:SetSize(15, 15)
    box._aaCustomStyled = true
    NS.ApplyThemedSurface(box, "input")

    -- High-visibility inner fill block when checked so state is unmistakable at a glance
    local fillTex = box:CreateTexture(nil, "ARTWORK")
    fillTex:SetPoint("TOPLEFT", 3, -3)
    fillTex:SetPoint("BOTTOMRIGHT", -3, 3)
    fillTex:SetTexture(0.28, 0.78, 0.44, 0.95)
    fillTex:Hide()
    box.fillTex = fillTex

    -- Crisp checkmark overlay on top of the green fill
    local checkTex = box:CreateTexture(nil, "OVERLAY")
    checkTex:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    checkTex:SetPoint("TOPLEFT", -2, 2)
    checkTex:SetPoint("BOTTOMRIGHT", 2, -2)
    checkTex:SetVertexColor(0.95, 1.0, 0.95, 1)
    checkTex:Hide()
    box.checkTex = checkTex

    local function SyncVisualState(self)
        local t = NS.GetActiveTheme()
        local isChecked = self:GetChecked() and true or false
        if isChecked then
            self.fillTex:Show()
            self.checkTex:Show()
            self:SetSurfaceFill(0.14, 0.30, 0.20, 0.96)
            self:SetFlatBorderColor(0.35, 0.85, 0.50, 1.0)
        else
            self.fillTex:Hide()
            self.checkTex:Hide()
            self:SetSurfaceFill(t.btnNormal[1], t.btnNormal[2], t.btnNormal[3], t.btnNormal[4] or 0.95)
            self:SetFlatBorderColor(t.subBorder[1], t.subBorder[2], t.subBorder[3], 0.95)
        end
    end

    box.RefreshTheme = SyncVisualState

    local origSetChecked = box.SetChecked
    box.SetChecked = function(self, state)
        origSetChecked(self, state)
        SyncVisualState(self)
    end

    local textFS = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    textFS:SetPoint("LEFT", box, "RIGHT", 6, 0)
    textFS:SetTextColor(0.84, 0.85, 0.88)
    textFS:SetText(labelText or "")
    box.text = textFS

    box:SetScript("OnClick", function(self)
        local checked = self:GetChecked() and true or false
        SyncVisualState(self)
        if onToggle then
            onToggle(checked)
        end
    end)

    box:SetScript("OnShow", SyncVisualState)
    SyncVisualState(box)

    function box:SetLabel(txt)
        self.text:SetText(txt)
    end

    return box
end

function NS.CreateDarkEditBox(parent, width, height, isMultiLine)
    local eb = CreateFrame("EditBox", nil, parent)
    GuardSkinning(eb)
    eb:SetSize(width, height)
    NS.ApplyThemedSurface(eb, "input")
    eb:SetFontObject("ChatFontNormal")
    eb:SetTextColor(0.90, 0.91, 0.93)
    eb:SetTextInsets(7, 7, 4, 4)
    eb:SetAutoFocus(false)
    if isMultiLine then
        eb:SetMultiLine(true)
    end
    eb:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    return eb
end

-- ---------------------------------------------------------------------------
-- Window stacking & placement
-- Our windows share the DIALOG strata, so each one is made toplevel (a click or
-- a fresh open brings it to the front), and a window that opens on top of
-- another visible window is moved beside it when there is room on screen.
-- ---------------------------------------------------------------------------
local WINDOW_GAP = 6
local managedWindows = {}
local EXTERNAL_OBSTACLES = { "MailFrame", "TradeSkillFrame" }

function NS.RegisterWindow(frame)
    frame:SetToplevel(true)
    managedWindows[frame] = true
end

-- Frame rect in UIParent units: left, bottom, right, top.
local function GetRect(frame)
    local l, b, w, h = frame:GetRect()
    if not l then return nil end
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return l * k, b * k, (l + w) * k, (b + h) * k
end

-- The mailbox frame is bigger than what's drawn (empty space on the right and
-- top of the Blizzard art). Skins like ElvUI draw a .backdrop over the visible
-- part; without one, these insets match the default art.
local VISIBLE_INSETS = { MailFrame = { 11, 32, 12, 76 } } -- left, right, top, bottom

-- Returns the frame to anchor to for the visible edge of a window, plus the
-- insets (left, right, top, bottom) from that frame to the visible edge.
function NS.GetVisibleRegion(frame)
    local bd = frame and frame.backdrop
    if bd and bd.GetRect and bd:IsShown() and bd:GetRect() then
        return bd, 0, 0, 0, 0
    end
    local ins = frame and VISIBLE_INSETS[frame:GetName() or ""]
    if ins then return frame, ins[1], ins[2], ins[3], ins[4] end
    return frame, 0, 0, 0, 0
end

-- Rect of the visible part of a frame, in UIParent units.
local function GetVisibleRect(frame)
    local region, il, ir, it, ib = NS.GetVisibleRegion(frame)
    local l, b, r, t = GetRect(region)
    if not l then return nil end
    local k = region:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return l + il * k, b + ib * k, r - ir * k, t - it * k
end

local function OverlapArea(al, ab, ar, at, bl, bb, br, bt)
    local w = math.min(ar, br) - math.max(al, bl)
    local h = math.min(at, bt) - math.max(ab, bb)
    if w <= 0 or h <= 0 then return 0 end
    return w * h
end

local function CollectObstacles(frame, ignore, prefer)
    local list, seen = {}, {}
    local function add(f)
        if f and not seen[f] and f ~= frame and f ~= ignore and f:IsShown() then
            seen[f] = true
            local l, b, r, t = GetVisibleRect(f)
            if l then list[#list + 1] = { l, b, r, t } end
        end
    end
    -- Preferred frame first, so its spots are tried before any other window's.
    add(prefer)
    for f in pairs(managedWindows) do add(f) end
    for _, name in ipairs(EXTERNAL_OBSTACLES) do add(_G[name]) end
    return list
end

local function TotalOverlap(l, b, r, t, obstacles)
    local sum = 0
    for i = 1, #obstacles do
        local o = obstacles[i]
        sum = sum + OverlapArea(l, b, r, t, o[1], o[2], o[3], o[4])
    end
    return sum
end

-- Moves a shown window so it doesn't cover our other visible windows (or the
-- mailbox / tradeskill window). Keeps its current spot when that's already
-- clear; otherwise tries spots beside each obstacle and takes the first that
-- fits on screen with no overlap (or, failing that, the least overlap).
-- opts.attachTo: anchor the result relative to this frame so it follows it.
-- opts.ignore: a frame not to avoid.
-- opts.noRaise: don't bring the window to the front.
-- opts.prefer: try spots beside this frame first (e.g. the mailbox).
-- Returns true if the window was moved.
function NS.PlaceWindowClear(frame, opts)
    if not frame or not frame:IsShown() then return false end
    opts = opts or {}
    if not opts.noRaise then frame:Raise() end

    local l, b, r, t = GetRect(frame)
    if not l then return false end
    local w, h = r - l, t - b
    local obstacles = CollectObstacles(frame, opts.ignore, opts.prefer)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local bestOverlap = TotalOverlap(l, b, r, t, obstacles)
    -- Partly off screen: clamping will push it back over whatever is beside it.
    local offScreen = l < 0 or b < 0 or r > sw or t > sh
    if bestOverlap == 0 and not offScreen then return false end
    if offScreen then bestOverlap = math.huge end

    local bestL, bestT
    local g = WINDOW_GAP
    for i = 1, #obstacles do
        local o = obstacles[i]
        local ol, ob, or_, ot = o[1], o[2], o[3], o[4]
        local candidates = {
            { or_ + g, ot }, { or_ + g, ob + h },     -- right, top/bottom aligned
            { ol - g - w, ot }, { ol - g - w, ob + h }, -- left
            { ol, ob - g }, { or_ - w, ob - g },       -- below, left/right aligned
            { ol, ot + g + h }, { or_ - w, ot + g + h }, -- above
        }
        for c = 1, #candidates do
            local cl, ct = candidates[c][1], candidates[c][2]
            if cl >= 0 and ct <= sh and cl + w <= sw and ct - h >= 0 then
                local ov = TotalOverlap(cl, ct - h, cl + w, ct, obstacles)
                if ov < bestOverlap then
                    bestOverlap, bestL, bestT = ov, cl, ct
                    if ov == 0 then break end
                end
            end
        end
        if bestOverlap == 0 then break end
    end
    if not bestL then return false end

    frame:ClearAllPoints()
    local anchor = opts.attachTo
    local al, ab
    if anchor then al, ab = GetRect(anchor) end
    if al then
        frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", bestL - al, bestT - ab)
    else
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", bestL, bestT)
    end
    return true
end

-- Thin themed scrollbar. onScroll(newOffset) is called when the user drags the
-- thumb or clicks the track; the owner clamps, stores the offset and refreshes.
-- Call sb:SetScrollState(offset, maxOffset, visible, total) on every refresh;
-- the bar hides itself when maxOffset <= 0.
function NS.CreateFlatScrollbar(parent, width, height, onScroll)
    local sb = CreateFrame("Frame", nil, parent)
    sb:SetSize(width, height)
    sb:SetFrameLevel(parent:GetFrameLevel() + 5)
    sb:EnableMouse(true)
    sb.offset, sb.maxOffset, sb.visible, sb.total = 0, 0, 0, 0

    sb.bg = sb:CreateTexture(nil, "BACKGROUND")
    sb.bg:SetAllPoints()

    local thumb = CreateFrame("Button", nil, sb)
    thumb:SetWidth(width)
    thumb:SetPoint("TOP", 0, 0)
    thumb.tex = thumb:CreateTexture(nil, "ARTWORK")
    thumb.tex:SetAllPoints()
    sb.thumb = thumb

    function sb:UpdateLook()
        local t = NS.GetActiveTheme()
        self.bg:SetTexture(t.borderColor[1], t.borderColor[2], t.borderColor[3], 0.6)
        local a = thumb.dragging and 1 or (thumb.hover and 0.95 or 0.7)
        thumb.tex:SetTexture(t.accentColor[1], t.accentColor[2], t.accentColor[3], a)
    end

    function sb:SetScrollState(offset, maxOffset, visible, total)
        self.offset, self.maxOffset, self.visible, self.total = offset, maxOffset, visible, total
        if maxOffset <= 0 then
            self:Hide()
            return
        end
        self:UpdateLook()
        local trackH = self:GetHeight()
        local thumbH = math.max(16, math.floor(trackH * visible / math.max(total, 1)))
        if thumbH > trackH then thumbH = trackH end
        thumb:SetHeight(thumbH)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", self, "TOP", 0, -((trackH - thumbH) * offset / maxOffset))
        self:Show()
    end

    sb:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or self.maxOffset <= 0 then return end
        local _, cy = GetCursorPosition()
        cy = cy / self:GetEffectiveScale()
        local page = math.max(1, self.visible)
        local top, bottom = thumb:GetTop(), thumb:GetBottom()
        if top and cy > top then
            onScroll(self.offset - page)
        elseif bottom and cy < bottom then
            onScroll(self.offset + page)
        end
    end)

    local function StopDrag(self)
        self.dragging = nil
        self:SetScript("OnUpdate", nil)
        sb:UpdateLook()
    end
    thumb:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or sb.maxOffset <= 0 then return end
        local _, cy = GetCursorPosition()
        self.dragging = true
        self.startY = cy / self:GetEffectiveScale()
        self.startPos = (sb:GetTop() or 0) - (self:GetTop() or 0)
        sb:UpdateLook()
        self:SetScript("OnUpdate", function(selfT)
            local _, y = GetCursorPosition()
            y = y / selfT:GetEffectiveScale()
            local range = sb:GetHeight() - selfT:GetHeight()
            if range <= 0 then return end
            local pos = math.max(0, math.min(range, selfT.startPos + (selfT.startY - y)))
            local newOffset = math.floor(pos / range * sb.maxOffset + 0.5)
            if newOffset ~= sb.offset then
                onScroll(newOffset)
            end
        end)
    end)
    thumb:SetScript("OnMouseUp", StopDrag)
    thumb:SetScript("OnHide", function(self) if self.dragging then StopDrag(self) end end)
    thumb:SetScript("OnEnter", function(self) self.hover = true; sb:UpdateLook() end)
    thumb:SetScript("OnLeave", function(self) self.hover = nil; sb:UpdateLook() end)

    sb:Hide()
    return sb
end

-- Status text for an alt's cooldown: red time left, green "Ready", or grey
-- "Ready?" when the cooldown ran out without the addon seeing the alt since.
NS.READY_UNVERIFIED_TIP = "Ready? = saved cooldown has ended, but this alt hasn't been logged on since. Log on to confirm."
function NS.FormatCooldownStatus(onCD, rem, unverified, readyText)
    if onCD then return "|cffe56666" .. NS.FormatCooldown(rem) .. "|r" end
    readyText = readyText or "Ready"
    if unverified then return "|cff8e939e" .. readyText .. "?|r" end
    return "|cff6bd184" .. readyText .. "|r"
end
