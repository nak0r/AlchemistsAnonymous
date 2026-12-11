local addonName, NS = ...

-- State machine: IDLE | PREPARING | SENDING | BACKOFF | PAUSED
local state = {
    mode = "IDLE",
    queue = {},
    pos = 1,
    stackSize = 5,
    totalSent = 0,
    retryCount = 0,
    statusText = "Idle",
    currentTarget = nil,
    pendingAction = nil,
    timerElapsed = 0,
    timerDuration = 0,
}

local function SetStatus(text)
    state.statusText = text
    NS.FireCallback("MAILER_STATE_CHANGED", state)
end

function NS.GetMailerState()
    return state
end

function NS.GetScarletRubyBagCount()
    local total = 0
    for bag = 0, 4 do
        local numSlots = GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local itemID = GetContainerItemID(bag, slot)
            if itemID == NS.SCARLET_RUBY_ID then
                local _, count = GetContainerItemInfo(bag, slot)
                total = total + (count or 0)
            end
        end
    end
    return total
end

function NS.GetFreeGeneralBagSlots()
    local freeTotal = 0
    for bag = 0, 4 do
        local freeSlots, bagType = GetContainerNumFreeSlots(bag)
        if freeSlots and (bagType == 0 or bagType == nil) then
            freeTotal = freeTotal + freeSlots
        end
    end
    return freeTotal
end

local function IsGeneralBag(bag)
    if bag == 0 then return true end
    local _, bagType = GetContainerNumFreeSlots(bag)
    return bagType == 0 or bagType == nil
end

local function FindSlotWithExactCount(targetCount)
    for bag = 0, 4 do
        if IsGeneralBag(bag) then
            local numSlots = GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                if GetContainerItemID(bag, slot) == NS.SCARLET_RUBY_ID then
                    local _, count, locked = GetContainerItemInfo(bag, slot)
                    if not locked and count == targetCount then
                        return bag, slot, count
                    end
                end
            end
        end
    end
    return nil
end

local function FindSlotGreaterThan(minCount)
    for bag = 0, 4 do
        if IsGeneralBag(bag) then
            local numSlots = GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                if GetContainerItemID(bag, slot) == NS.SCARLET_RUBY_ID then
                    local _, count, locked = GetContainerItemInfo(bag, slot)
                    if not locked and count and count > minCount then
                        return bag, slot, count
                    end
                end
            end
        end
    end
    return nil
end

local function FindPartialSlot(maxCount)
    for bag = 0, 4 do
        if IsGeneralBag(bag) then
            local numSlots = GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                if GetContainerItemID(bag, slot) == NS.SCARLET_RUBY_ID then
                    local _, count, locked = GetContainerItemInfo(bag, slot)
                    if not locked and count and count > 0 and count < maxCount then
                        return bag, slot, count
                    end
                end
            end
        end
    end
    return nil
end

local function FindEmptyGeneralSlot()
    for bag = 0, 4 do
        if IsGeneralBag(bag) then
            local numSlots = GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                if not GetContainerItemID(bag, slot) then
                    return bag, slot
                end
            end
        end
    end
    return nil
end

function NS.CanStartBatch()
    if not MailFrame or not MailFrame:IsShown() then
        return false, "Open Mailbox first"
    end
    local active = NS.GetActiveAlts()
    if #active == 0 then
        return false, "No active alts selected"
    end
    local s = NS.GetSettings()
    local stackSize = tonumber(s.stackSize) or 5
    local needed = #active * stackSize
    local available = NS.GetScarletRubyBagCount()
    if available < needed then
        return false, string.format("Need %d more Scarlet Rubies (%d/%d)", needed - available, available, needed)
    end
    if stackSize < 20 and NS.GetFreeGeneralBagSlots() < 1 then
        return false, "Need 1 free bag slot to split stacks"
    end
    return true, "Ready"
end

local function ClearCursorSafe()
    if CursorHasItem and CursorHasItem() then
        ClearCursor()
    end
end

local function AttachItemToSendSlot()
    ClearCursorSafe()
    local targetSize = state.stackSize
    local exactBag, exactSlot = FindSlotWithExactCount(targetSize)
    if exactBag then
        PickupContainerItem(exactBag, exactSlot)
        ClickSendMailItemButton()
        ClearCursorSafe()
        return true
    end

    local bigBag, bigSlot, bigCount = FindSlotGreaterThan(targetSize)
    if bigBag then
        local emptyBag, emptySlot = FindEmptyGeneralSlot()
        if not emptyBag then
            return false, "No free bag slot for split"
        end
        SplitContainerItem(bigBag, bigSlot, targetSize)
        if CursorHasItem() then
            PickupContainerItem(emptyBag, emptySlot)
            ClearCursorSafe()
        end
        local postBag, postSlot = FindSlotWithExactCount(targetSize)
        if postBag then
            PickupContainerItem(postBag, postSlot)
            ClickSendMailItemButton()
            ClearCursorSafe()
            return true
        end
        return false, "Split pending bag update"
    end

    -- Top up partial stacks if needed
    local pBag, pSlot, pCount = FindPartialSlot(targetSize)
    if pBag then
        local neededTopUp = targetSize - pCount
        local donorBag, donorSlot, donorCount = FindSlotGreaterThan(neededTopUp)
        if donorBag then
            SplitContainerItem(donorBag, donorSlot, neededTopUp)
            if CursorHasItem() then
                PickupContainerItem(pBag, pSlot)
                ClearCursorSafe()
            end
        end
        local topBag, topSlot = FindSlotWithExactCount(targetSize)
        if topBag then
            PickupContainerItem(topBag, topSlot)
            ClickSendMailItemButton()
            ClearCursorSafe()
            return true
        end
    end

    return false, "Unable to assemble stack of " .. tostring(targetSize)
end

local function ScheduleTimer(delaySeconds, actionName)
    state.timerElapsed = 0
    state.timerDuration = math.max(0.2, delaySeconds or 1.2)
    state.pendingAction = actionName
end

local function StepDispatch()
    if state.mode == "PAUSED" or state.mode == "IDLE" then
        return
    end
    if not MailFrame or not MailFrame:IsShown() then
        state.mode = "IDLE"
        state.pendingAction = nil
        SetStatus("Mailbox closed — batch stopped")
        return
    end

    local alt = state.queue[state.pos]
    if not alt then
        state.mode = "IDLE"
        state.pendingAction = nil
        NS.PrintSummary(string.format("Batch finished: %d/%d alts sent Scarlet Ruby x%d.", state.totalSent, #state.queue, state.stackSize))
        SetStatus(string.format("Completed (%d/%d sent)", state.totalSent, #state.queue))
        return
    end

    -- Check if enough rubies remain for at least one stack
    if NS.GetScarletRubyBagCount() < state.stackSize then
        state.mode = "IDLE"
        state.pendingAction = nil
        NS.PrintSummary("Out of Scarlet Rubies — batch stopped.")
        SetStatus("Stopped: Out of Scarlet Rubies")
        return
    end

    state.currentTarget = alt
    if SendMailNameEditBox then
        SendMailNameEditBox:SetText(alt.name)
    end

    local ok, errReason = AttachItemToSendSlot()
    if not ok then
        -- Wait briefly on bag update or pause if blocked
        if errReason and errReason:find("pending") then
            ScheduleTimer(0.25, "STEP")
            SetStatus("Splitting stack for " .. alt.name .. "...")
            return
        end
        state.mode = "PAUSED"
        state.pendingAction = nil
        SetStatus("Paused on " .. alt.name .. ": " .. (errReason or "Attachment error"))
        return
    end

    local settings = NS.GetSettings()
    local subj = (settings.mailSubjectFmt or "Scarlet Ruby x{amount}"):gsub("{amount}", tostring(state.stackSize))
    if SendMailSubjectEditBox then
        SendMailSubjectEditBox:SetText(subj)
    end

    state.mode = "SENDING"
    state.pendingAction = nil
    SetStatus(string.format("Sending %d of %d to %s...", state.pos, #state.queue, alt.name))
    SendMail(alt.name, subj, "")
end

function NS.StartOrToggleBatch()
    if state.mode == "IDLE" then
        local ok, reason = NS.CanStartBatch()
        if not ok then
            SetStatus(reason)
            return
        end
        local settings = NS.GetSettings()
        state.queue = NS.GetActiveAlts()
        state.pos = 1
        state.stackSize = tonumber(settings.stackSize) or 5
        state.totalSent = 0
        state.retryCount = 0
        NS.PrintSummary(string.format("Starting Scarlet Ruby batch: %d alts x %d.", #state.queue, state.stackSize))
        StepDispatch()
    elseif state.mode == "PAUSED" then
        NS.RetryCurrentAlt()
    else
        state.mode = "PAUSED"
        state.pendingAction = nil
        SetStatus("Paused by user")
    end
end

function NS.RetryCurrentAlt()
    if not state.queue[state.pos] then return end
    state.retryCount = 0
    state.mode = "IDLE"
    SetStatus("Retrying " .. state.queue[state.pos].name .. "...")
    state.mode = "PREPARING"
    StepDispatch()
end

function NS.SkipCurrentAlt()
    local skipped = state.queue[state.pos]
    if skipped then
        NS.PrintVerbose("Skipped " .. skipped.name)
    end
    state.retryCount = 0
    state.pos = state.pos + 1
    if state.pos > #state.queue then
        state.mode = "IDLE"
        state.pendingAction = nil
        SetStatus(string.format("Completed (%d/%d sent)", state.totalSent, #state.queue))
        return
    end
    state.mode = "PREPARING"
    StepDispatch()
end

local mailEvents = CreateFrame("Frame")
mailEvents:RegisterEvent("MAIL_SEND_SUCCESS")
mailEvents:RegisterEvent("UI_ERROR_MESSAGE")
mailEvents:SetScript("OnEvent", function(self, event, arg1)
    if event == "MAIL_SEND_SUCCESS" then
        if state.mode == "IDLE" then return end
        local alt = state.queue[state.pos]
        if alt then
            state.totalSent = state.totalSent + 1
            if NS.RecordMailHistory then
                NS.RecordMailHistory(alt.name, NS.SCARLET_RUBY_NAME, NS.SCARLET_RUBY_ID, state.stackSize)
            end
            local settings = NS.GetSettings()
            if settings.autoDisableSent and NS.ToggleAltEnabled then
                NS.ToggleAltEnabled(alt.index, false)
            end
            NS.PrintVerbose(string.format("Sent Scarlet Ruby x%d to %s.", state.stackSize, alt.name))
        end

        state.retryCount = 0
        state.pos = state.pos + 1
        if state.pos > #state.queue then
            state.mode = "IDLE"
            state.pendingAction = nil
            NS.PrintSummary(string.format("Batch finished: %d/%d alts sent Scarlet Ruby x%d.", state.totalSent, #state.queue, state.stackSize))
            SetStatus(string.format("Completed (%d/%d sent)", state.totalSent, #state.queue))
        else
            local settings = NS.GetSettings()
            state.mode = "PREPARING"
            ScheduleTimer(settings.baseDelay or 1.2, "STEP")
            SetStatus(string.format("Sent %d/%d — pacing next send...", state.totalSent, #state.queue))
        end
    elseif event == "UI_ERROR_MESSAGE" and type(arg1) == "string" then
        if state.mode == "IDLE" or state.mode == "PAUSED" then return end
        local lower = arg1:lower()
        local isDbError = lower:find("internal mail database error", 1, true) ~= nil
        local alt = state.queue[state.pos]
        local altName = alt and alt.name or "alt"

        if isDbError then
            local settings = NS.GetSettings()
            local maxRetries = settings.maxRetries or 3
            local delays = settings.retryDelays or { 3, 5, 8 }
            if state.retryCount < maxRetries then
                state.retryCount = state.retryCount + 1
                local waitSec = delays[state.retryCount] or delays[#delays] or 5
                state.mode = "BACKOFF"
                ScheduleTimer(waitSec, "RETRY_SEND")
                SetStatus(string.format("Mail DB busy (%s) — retry %d/%d in %.1fs", altName, state.retryCount, maxRetries, waitSec))
                return
            end
        end

        -- Exhausted retries or non-retryable error
        local settings = NS.GetSettings()
        if settings.autoSkipOnFail then
            NS.Print("Auto-skipping " .. altName .. " after error: " .. arg1)
            NS.SkipCurrentAlt()
        else
            state.mode = "PAUSED"
            state.pendingAction = nil
            SetStatus("Paused on " .. altName .. ": " .. arg1)
        end
    end
end)

mailEvents:SetScript("OnUpdate", function(self, elapsed)
    if not state.pendingAction then return end
    state.timerElapsed = state.timerElapsed + elapsed
    if state.timerElapsed >= state.timerDuration then
        local action = state.pendingAction
        state.pendingAction = nil
        if action == "STEP" then
            StepDispatch()
        elseif action == "RETRY_SEND" then
            if altTargetValid() then
                StepDispatch()
            end
        end
    end
end)

function altTargetValid()
    return state.queue and state.queue[state.pos] ~= nil
end

NS.RegisterCallback("MAIL_ENDED", function()
    if state.mode ~= "IDLE" then
        state.mode = "IDLE"
        state.pendingAction = nil
        SetStatus("Mailbox closed")
    end
end)
