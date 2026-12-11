local addonName, NS = ...

-- Prevent unintended ElvUI auto-skinning unless opted in
local function GuardSkinning(frame)
    if not frame then return end
    frame._NoElvUISkin = true
    frame.skipElvUISkin = true
end

function NS.ApplyDarkFrameStyle(frame, borderColor, bgAlpha)
    GuardSkinning(frame)
    local r, g, b = unpack(borderColor or { 0.43, 0.36, 0.23 })
    frame:SetBackdrop({
        bgFile = "Interface\Buttons\WHITE8x8",
        edgeFile = "Interface\Tooltips\UI-Tooltip-Border",
        tile = true,
        tileSize = 8,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(0.02, 0.02, 0.03, bgAlpha or 0.96)
    frame:SetBackdropBorderColor(r, g, b, 1)
end

function NS.CreateWoWButton(parent, width, height, label, isPrimary)
    local btn = CreateFrame("Button", nil, parent)
    GuardSkinning(btn)
    btn:SetSize(width, height)

    NS.ApplyDarkFrameStyle(btn, isPrimary and { 1.0, 0.82, 0.0 } or { 0.35, 0.29, 0.17 }, 1.0)

    local grad = btn:CreateTexture(nil, "ARTWORK")
    grad:SetPoint("TOPLEFT", 2, -2)
    grad:SetPoint("BOTTOMRIGHT", -2, 2)
    if isPrimary then
        grad:SetTexture("Interface\Buttons\WHITE8x8")
        grad:SetGradientAlpha("VERTICAL", 0.22, 0.03, 0.03, 0.95, 0.55, 0.12, 0.12, 0.95)
    else
        grad:SetTexture("Interface\Buttons\WHITE8x8")
        grad:SetGradientAlpha("VERTICAL", 0.06, 0.06, 0.08, 0.9, 0.14, 0.14, 0.18, 0.9)
    end
    btn._bgGrad = grad

    local labelFS = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    labelFS:SetPoint("CENTER", 0, 0)
    labelFS:SetTextColor(1.0, 0.82, 0.0)
    labelFS:SetText(label or "")
    btn.label = labelFS

    btn:SetScript("OnEnter", function(self)
        if self:IsEnabled() then
            self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if self:IsEnabled() then
            local cr, cg, cb = unpack(isPrimary and { 1.0, 0.82, 0.0 } or { 0.35, 0.29, 0.17 })
            self:SetBackdropBorderColor(cr, cg, cb, 1)
        end
    end)

    local origDisable = btn.Disable
    btn.Disable = function(self)
        origDisable(self)
        self:SetBackdropBorderColor(0.25, 0.25, 0.28, 0.9)
        self.label:SetTextColor(0.55, 0.55, 0.58)
        if self._bgGrad then
            self._bgGrad:SetGradientAlpha("VERTICAL", 0.05, 0.05, 0.06, 0.8, 0.10, 0.10, 0.12, 0.8)
        end
    end

    local origEnable = btn.Enable
    btn.Enable = function(self)
        origEnable(self)
        local cr, cg, cb = unpack(isPrimary and { 1.0, 0.82, 0.0 } or { 0.35, 0.29, 0.17 })
        self:SetBackdropBorderColor(cr, cg, cb, 1)
        self.label:SetTextColor(1.0, 0.82, 0.0)
        if self._bgGrad then
            if isPrimary then
                self._bgGrad:SetGradientAlpha("VERTICAL", 0.22, 0.03, 0.03, 0.95, 0.55, 0.12, 0.12, 0.95)
            else
                self._bgGrad:SetGradientAlpha("VERTICAL", 0.06, 0.06, 0.08, 0.9, 0.14, 0.14, 0.18, 0.9)
            end
        end
    end

    function btn:SetText(txt)
        self.label:SetText(txt)
    end

    return btn
end

function NS.CreateDarkCheckbox(parent, labelText, onToggle)
    local box = CreateFrame("CheckButton", nil, parent)
    GuardSkinning(box)
    box:SetSize(16, 16)
    NS.ApplyDarkFrameStyle(box, { 0.55, 0.45, 0.29 }, 1.0)

    local checkTex = box:CreateTexture(nil, "OVERLAY")
    checkTex:SetTexture("Interface\Buttons\UI-CheckBox-Check")
    checkTex:SetPoint("TOPLEFT", -2, 2)
    checkTex:SetPoint("BOTTOMRIGHT", 2, -2)
    checkTex:SetVertexColor(0.12, 1.0, 0.0, 1)
    box:SetCheckedTexture(checkTex)

    local textFS = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    textFS:SetPoint("LEFT", box, "RIGHT", 6, 0)
    textFS:SetTextColor(0.90, 0.80, 0.50)
    textFS:SetText(labelText or "")
    box.text = textFS

    box:SetScript("OnClick", function(self)
        local checked = self:GetChecked() and true or false
        if onToggle then
            onToggle(checked)
        end
    end)

    function box:SetLabel(txt)
        self.text:SetText(txt)
    end

    return box
end

function NS.CreateDarkEditBox(parent, width, height, isMultiLine)
    local eb = CreateFrame("EditBox", nil, parent)
    GuardSkinning(eb)
    eb:SetSize(width, height)
    NS.ApplyDarkFrameStyle(eb, { 0.35, 0.29, 0.17 }, 1.0)
    eb:SetFontObject("ChatFontNormal")
    eb:SetTextInsets(6, 6, 4, 4)
    eb:SetAutoFocus(false)
    if isMultiLine then
        eb:SetMultiLine(true)
    end
    eb:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    return eb
end
