local addonName, NS = ...

local state = {
    mode = "IDLE",
    stagedQueue = nil, -- nil until initialized; table of queued alt entries when IDLE
    queue = {},
    pos = 1,
    itemID = NS.SCARLET_RUBY_ID,
    itemName = NS.SCARLET_RUBY_NAME,
    stackSize = 5,
    totalSent = 0,
    retryCount = 0,
    statusText = "Idle",
    currentTarget = nil,
    pendingAction = nil,
    timerElapsed = 0,
    timerDuration = 0,
    sentThisAlt = false,
}

local function SetStatus(text)
    state.statusText = text
    NS.FireCallback("MAILER_STATE_CHANGED", state)
end


local function EnsureStagedQueueInitialized()
    if state.stagedQueue == nil then
        state.stagedQueue = NS.GetActiveAlts()
    end
    return state.stagedQueue
end

function NS.AddSelectedAltsToQueue()
    if state.mode ~= "IDLE" then
        NS.Print("Cannot modify queue while dispatch is active.")
        return 0
    end
    local sq = EnsureStagedQueueInitialized()
    local active = NS.GetActiveAlts()
    if #active == 0 then
        NS.Print("No alts checked in Step 2.")
        return 0
    end

    local byName = {}
    for i = 1, #sq do
        if sq[i].name then
            byName[sq[i].name:lower()] = i
        end
    end

    local added, updated = 0, 0
    for i = 1, #active do
        local alt = active[i]
        local key = alt.name:lower()
        local existingIdx = byName[key]
        if existingIdx then
            sq[existingIdx] = alt
            updated = updated + 1
        else
            table.insert(sq, alt)
            byName[key] = #sq
            added = added + 1
        end
    end

    SetStatus(string.format("Queue: %d alt(s) ready", #sq))
    NS.FireCallback("MAILER_STATE_CHANGED", state)
    return added, updated
end

function NS.ClearMailQueue()
    if state.mode ~= "IDLE" then return end
    state.stagedQueue = {}
    SetStatus("Queue cleared")
    NS.FireCallback("MAILER_STATE_CHANGED", state)
end

function NS.RemoveStagedQueueIndex(idx)
    if state.mode ~= "IDLE" then return end
    local sq = EnsureStagedQueueInitialized()
    if idx >= 1 and idx <= #sq then
        table.remove(sq, idx)
        NS.FireCallback("MAILER_STATE_CHANGED", state)
    end
end

function NS.GetMailerState()
    return state
end

function NS.EnsureSendMailTabOpen()
    if not MailFrame or not MailFrame:IsShown() then
        return false
    end
    if SendMailFrame and SendMailFrame:IsShown() then
        return true
    end
    if MailFrameTab2 and MailFrameTab2.Click then
        MailFrameTab2:Click()
    elseif MailFrameTab_OnClick then
        MailFrameTab_OnClick(MailFrameTab2, 2)
    end
    return SendMailFrame and SendMailFrame:IsShown() or false
end

local function SetSendMailRecipient(recipientName)
    if not SendMailNameEditBox then return end
    SendMailNameEditBox:SetText("")
    SendMailNameEditBox:SetText(recipientName or "")
    SendMailNameEditBox:ClearFocus()
end

function NS.GetCatalogEntry(itemID)
    for i = 1, #NS.DISPATCH_CATALOG do
        if NS.DISPATCH_CATALOG[i].id == itemID then
            return NS.DISPATCH_CATALOG[i]
        end
    end
    local liveName, _, liveQuality, _, _, _, _, liveMaxStack, _, liveIcon = GetItemInfo(itemID)
    return {
        id = itemID,
        name = liveName or ("Item #" .. tostring(itemID)),
        quality = liveQuality or 1,
        maxStack = liveMaxStack or 20,
        icon = liveIcon,
    }
end

local function GetRawContainerItemCount(itemID)
    local total = 0
    for bag = 0, 4 do
        local numSlots = GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            if GetContainerItemID(bag, slot) == itemID then
                local _, count = GetContainerItemInfo(bag, slot)
                total = total + (count or 0)
            end
        end
    end
    return total
end

function NS.GetItemBagCount(itemID)
    itemID = itemID or NS.GetSettings().dispatchItemID or NS.SCARLET_RUBY_ID
    local total = GetRawContainerItemCount(itemID)
    if state.mode ~= "IDLE" and state.itemID == itemID then
        -- While a mail is in flight after SendMail(), the client may briefly still report
        -- the stack in bags until BAG_UPDATE finalizes; deduct sentThisAlt count once.
        if state.mode == "SENDING" and state.sentThisAlt then
            local sentAmt = tonumber(state.stackSize) or 0
            if sentAmt > 0 then
                total = math.max(0, total - sentAmt)
            end
        end
    end
    return total
end

function NS.GetScarletRubyBagCount()
    return NS.GetItemBagCount(NS.SCARLET_RUBY_ID)
end

-- Check whether a container item can be mailed (hides soulbound, quest, BoA, conjured, and duration items)
local scanTip
local function IsContainerItemMailable(bag, slot)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "AlchemistsAnonymousScanTip", nil, "GameTooltipTemplate")
        scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    scanTip:ClearLines()
    scanTip:SetBagItem(bag, slot)
    local numLines = scanTip:NumLines() or 0
    for line = 2, math.min(numLines, 8) do
        local left = _G["AlchemistsAnonymousScanTipTextLeft" .. line]
        local txt = left and left:GetText()
        if txt then
            if txt == ITEM_SOULBOUND
               or txt == ITEM_BIND_QUEST
               or txt == ITEM_ACCOUNTBOUND
               or txt == ITEM_BIND_ON_PICKUP
               or txt == ITEM_CONJURED
               or (ITEM_DURATION and txt:find(ITEM_DURATION:gsub("%%s", ""), 1, true))
               or txt:find("Soulbound", 1, true)
               or txt:find("Binds to account", 1, true)
               or txt:find("Binds when picked up", 1, true)
               or txt:find("Quest Item", 1, true)
               or txt:find("Conjured Item", 1, true) then
                return false
            end
        end
    end
    return true
end

-- Returns selectable mailable items currently in bags:
-- Prioritizes Scarlet Ruby and WotLK transmute items at the top, followed by all other mailable bag items.
function NS.GetAvailableDispatchItems()
    local settings = NS.GetSettings()
    local allowAll = settings.allowAllBagItems and true or false
    local foundById = {}
    local mailableById = {}
    local fallbackMetaById = {}

    for bag = 0, 4 do
        local numSlots = GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local itemID = GetContainerItemID(bag, slot)
            if itemID then
                local tex, count, _, quality = GetContainerItemInfo(bag, slot)
                if not fallbackMetaById[itemID] then
                    local link = GetContainerItemLink(bag, slot)
                    local linkName = link and link:match("%[(.-)%]")
                    fallbackMetaById[itemID] = {
                        name = linkName,
                        icon = tex,
                        quality = quality,
                    }
                end
                if IsContainerItemMailable(bag, slot) then
                    foundById[itemID] = (foundById[itemID] or 0) + (count or 0)
                    mailableById[itemID] = true
                elseif mailableById[itemID] == nil then
                    mailableById[itemID] = false
                end
            end
        end
    end

    local list = {}
    local seen = {}

    -- 1. First list WotLK transmute catalog items found in bags (only if mailable)
    for i = 1, #NS.DISPATCH_CATALOG do
        local entry = NS.DISPATCH_CATALOG[i]
        local cnt = foundById[entry.id] or 0
        if cnt > 0 and mailableById[entry.id] then
            local liveName, _, liveQuality, _, _, _, _, liveMaxStack, _, liveIcon = GetItemInfo(entry.id)
            local fb = fallbackMetaById[entry.id]
            table.insert(list, {
                id = entry.id,
                name = liveName or (fb and fb.name) or entry.name,
                quality = liveQuality or (fb and fb.quality) or entry.quality or 1,
                maxStack = liveMaxStack or 20,
                icon = liveIcon or (fb and fb.icon),
                count = cnt,
                isTransmute = true,
            })
            seen[entry.id] = true
        end
    end

    -- 2. Include all other mailable items in bags (using GetContainerItemLink fallback if GetItemInfo isn't cached yet)
    if allowAll then
        local extras = {}
        for itemID, cnt in pairs(foundById) do
            if cnt > 0 and not seen[itemID] and mailableById[itemID] then
                local liveName, _, liveQuality, _, _, _, _, liveMaxStack, _, liveIcon = GetItemInfo(itemID)
                local fb = fallbackMetaById[itemID]
                local resolvedName = liveName or (fb and fb.name) or ("Item #" .. tostring(itemID))
                table.insert(extras, {
                    id = itemID,
                    name = resolvedName,
                    quality = liveQuality or (fb and fb.quality) or 1,
                    maxStack = liveMaxStack or 20,
                    icon = liveIcon or (fb and fb.icon),
                    count = cnt,
                    isTransmute = false,
                })
                seen[itemID] = true
            end
        end
        table.sort(extras, function(a, b)
            return (a.name or "") < (b.name or "")
        end)
        for i = 1, #extras do
            table.insert(list, extras[i])
        end
    end

    -- 3. Always ensure currently selected item is represented even when count == 0
    local selID = settings.dispatchItemID or NS.SCARLET_RUBY_ID
    if not seen[selID] then
        local cat = NS.GetCatalogEntry(selID)
        local _, _, _, _, _, _, _, liveMaxStack, _, liveIcon = GetItemInfo(selID)
        table.insert(list, 1, {
            id = cat.id,
            name = cat.name,
            quality = cat.quality,
            maxStack = liveMaxStack or cat.maxStack or 20,
            icon = liveIcon or cat.icon,
            count = foundById[selID] or 0,
            isTransmute = true,
        })
    end

    return list
end

function NS.SelectDispatchItem(itemID)
    if state.mode ~= "IDLE" then
        NS.Print("Cannot change dispatch item while batch is active.")
        return
    end
    itemID = tonumber(itemID) or itemID
    local s = NS.GetSettings()
    s.dispatchItemID = itemID
    local _, _, _, _, _, _, _, maxStack = GetItemInfo(itemID)
    if maxStack and maxStack >= 1 and (tonumber(s.stackSize) or 1) > maxStack then
        s.stackSize = maxStack
    end
    NS.FireCallback("DISPATCH_ITEM_CHANGED", itemID)
end

function NS.CycleDispatchItem(delta)
    local items = NS.GetAvailableDispatchItems()
    if #items == 0 then return end
    local curID = NS.GetSettings().dispatchItemID or NS.SCARLET_RUBY_ID
    local curIdx = 1
    for i = 1, #items do
        if items[i].id == curID then
            curIdx = i
            break
        end
    end
    local nextIdx = curIdx + (delta or 1)
    if nextIdx < 1 then
        nextIdx = #items
    elseif nextIdx > #items then
        nextIdx = 1
    end
    NS.SelectDispatchItem(items[nextIdx].id)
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

local function FindSlotWithExactCount(itemID, targetCount)
    for bag = 0, 4 do
        if IsGeneralBag(bag) then
            local numSlots = GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                if GetContainerItemID(bag, slot) == itemID then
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

local function FindSlotGreaterThan(itemID, minCount)
    for bag = 0, 4 do
        if IsGeneralBag(bag) then
            local numSlots = GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                if GetContainerItemID(bag, slot) == itemID then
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

local function GetAllPartialSlots(itemID, maxCount)
    local partials = {}
    for bag = 0, 4 do
        if IsGeneralBag(bag) then
            local numSlots = GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                if GetContainerItemID(bag, slot) == itemID then
                    local _, count, locked = GetContainerItemInfo(bag, slot)
                    if count and count > 0 and count < maxCount then
                        table.insert(partials, {
                            bag = bag,
                            slot = slot,
                            count = count,
                            locked = locked and true or false,
                        })
                    end
                end
            end
        end
    end
    table.sort(partials, function(a, b)
        return a.count > b.count
    end)
    return partials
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

function NS.GetBatchRequirementSummary()
    local isRunning = (state.mode ~= "IDLE" and state.queue and #state.queue > 0)
    local active = isRunning and state.queue or EnsureStagedQueueInitialized()
    local s = NS.GetSettings()
    local defaultItemID = s.dispatchItemID or NS.SCARLET_RUBY_ID
    local defaultStack = tonumber(s.stackSize) or 5

    local neededByItem = {}
    local order = {}
    local needsSplit = false

    local startIdx = isRunning and math.max(1, tonumber(state.pos) or 1) or 1
    for i = startIdx, #active do
        local alt = active[i]
        local itemID = alt.itemID or defaultItemID
        local stack = tonumber(alt.stackSize) or defaultStack
        if not neededByItem[itemID] then
            neededByItem[itemID] = 0
            table.insert(order, itemID)
        end
        neededByItem[itemID] = neededByItem[itemID] + stack
        local cat = NS.GetCatalogEntry(itemID)
        local maxStack = cat.maxStack or 20
        if stack < maxStack and stack > 1 then
            needsSplit = true
        end
    end

    local totalNeeded = 0
    local totalAvailableForNeeded = 0
    local allStockOk = (#active > 0)
    local firstShortageText = nil

    for i = 1, #order do
        local itemID = order[i]
        local req = neededByItem[itemID]
        local have = NS.GetItemBagCount(itemID)
        totalNeeded = totalNeeded + req
        totalAvailableForNeeded = totalAvailableForNeeded + math.min(have, req)
        if have < req then
            allStockOk = false
            if not firstShortageText then
                local cat = NS.GetCatalogEntry(itemID)
                firstShortageText = string.format("Need %d more %s (%d/%d)", req - have, cat.name, have, req)
            end
        end
    end

    return {
        activeCount = #active,
        distinctItems = #order,
        order = order,
        neededByItem = neededByItem,
        totalNeeded = totalNeeded,
        totalAvailableForNeeded = totalAvailableForNeeded,
        allStockOk = allStockOk,
        firstShortageText = firstShortageText,
        needsSplit = needsSplit,
    }
end


function NS.GetMailQueueReportData()
    local s = NS.GetSettings()
    local defaultItemID = s.dispatchItemID or NS.SCARLET_RUBY_ID
    local defaultStack = tonumber(s.stackSize) or 5
    local summary = NS.GetBatchRequirementSummary()

    local breakdown = {}
    for i = 1, #summary.order do
        local itemID = summary.order[i]
        local req = summary.neededByItem[itemID] or 0
        local have = NS.GetItemBagCount(itemID)
        local cat = NS.GetCatalogEntry(itemID)
        table.insert(breakdown, {
            itemID = itemID,
            name = cat.name,
            quality = cat.quality or 1,
            icon = GetItemIcon(itemID) or cat.icon or "Interface\\Icons\\INV_Misc_Gem_Ruby_02",
            needed = req,
            have = have,
            ok = have >= req,
        })
    end

    local isRunning = (state.mode ~= "IDLE" and state.queue and #state.queue > 0)
    local sourceList = isRunning and state.queue or EnsureStagedQueueInitialized()
    local node = NS.GetRealmData()
    local entries = {}

    for i = 1, #sourceList do
        local alt = sourceList[i]
        local itemID = alt.itemID or defaultItemID
        local stack = tonumber(alt.stackSize) or defaultStack
        local cat = NS.GetCatalogEntry(itemID)
        local have = NS.GetItemBagCount(itemID)
        local stockOk = have >= stack
        local isCustom = (alt.itemID ~= nil or alt.stackSize ~= nil)
        local charInfo = node.knownChars and node.knownChars[alt.name]

        local statusText, statusHex
        if isRunning then
            if i < state.pos then
                statusText = "Sent"
                statusHex = "6BD184"
            elseif i == state.pos then
                statusText = (state.mode == "PAUSED") and "Paused" or "Sending..."
                statusHex = (state.mode == "PAUSED") and "D96B6B" or "D9BA66"
            else
                statusText = "Queued"
                statusHex = "8E939E"
            end
        else
            if stockOk then
                statusText = "Queued: Ready"
                statusHex = "6BD184"
            else
                statusText = string.format("Queued: Short (%d/%d)", have, stack)
                statusHex = "D96B6B"
            end
        end

        table.insert(entries, {
            rosterIndex = alt.index,
            name = alt.name,
            classFile = charInfo and charInfo.classFile,
            itemID = itemID,
            itemName = cat.name,
            quality = cat.quality or 1,
            icon = GetItemIcon(itemID) or cat.icon or "Interface\\Icons\\INV_Misc_Gem_Ruby_02",
            stackSize = stack,
            isCustom = isCustom,
            bagCount = have,
            stockOk = stockOk,
            statusText = statusText,
            statusHex = statusHex,
        })
    end

    return {
        queuedCount = #entries,
        breakdown = breakdown,
        totalNeeded = summary.totalNeeded,
        totalAvailable = summary.totalAvailableForNeeded,
        allStockOk = summary.allStockOk,
        firstShortageText = summary.firstShortageText,
        entries = entries,
        isRunning = isRunning,
    }
end

function NS.CanStartBatch()
    if not MailFrame or not MailFrame:IsShown() then
        return false, "Open Mailbox first"
    end
    local summary = NS.GetBatchRequirementSummary()
    if summary.activeCount == 0 then
        return false, "Queue is empty"
    end
    if not summary.allStockOk then
        return false, summary.firstShortageText or "Missing bag items"
    end
    if summary.needsSplit and NS.GetFreeGeneralBagSlots() < 1 then
        return false, "Need 1 free bag slot to split stacks"
    end
    return true, "Ready"
end

local function ClearCursorSafe()
    if CursorHasItem and CursorHasItem() then
        ClearCursor()
    end
end

local function HasAnyLockedSlot(itemID)
    for bag = 0, 4 do
        local numSlots = GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            if GetContainerItemID(bag, slot) == itemID then
                local _, _, locked = GetContainerItemInfo(bag, slot)
                if locked then
                    return true
                end
            end
        end
    end
    return false
end

local function GetSendMailAttachmentInfo()
    if not GetSendMailItem then return nil, 0 end
    local name, _, count = GetSendMailItem(1)
    if name then
        local link = GetSendMailItemLink and GetSendMailItemLink(1)
        local attachedID = link and tonumber(link:match("item:(%d+)"))
        return name, count or 1, attachedID
    end
    return nil, 0, nil
end

local function AttachItemToSendSlot()
    ClearCursorSafe()
    local targetID = state.itemID
    local targetSize = state.stackSize

    -- 0. Check if the Send Mail slot already has an attachment from a retry/transient error
    local attachedName, attachedCount, attachedID = GetSendMailAttachmentInfo()
    if attachedName then
        if (attachedID == targetID or attachedName == state.itemName) and attachedCount == targetSize then
            return true
        end
        -- Wrong item or wrong count stuck in Send Mail slot: return it to bags first
        ClickSendMailItemButton()
        ClearCursorSafe()
        return false, "Clearing attachment slot (pending)"
    end

    -- Wait if a split/merge operation is still locked in bags
    if HasAnyLockedSlot(targetID) then
        return false, "Bag update pending"
    end

    -- 1. Exact stack already exists in bags
    local exactBag, exactSlot = FindSlotWithExactCount(targetID, targetSize)
    if exactBag then
        PickupContainerItem(exactBag, exactSlot)
        ClickSendMailItemButton()
        ClearCursorSafe()
        return true
    end

    -- 2. Larger stack exists in bags: split targetSize into a free bag slot
    local bigBag, bigSlot = FindSlotGreaterThan(targetID, targetSize)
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
        return false, "Splitting stack (pending)"
    end

    -- 3. Combine partial stacks (handles 4+4=8, 3+3+2=8, or splitting a donor stack <= targetSize)
    local partials = GetAllPartialSlots(targetID, targetSize)
    if #partials >= 2 then
        local dst = partials[1]
        local src = partials[2]
        local neededTopUp = targetSize - dst.count

        if src.count <= neededTopUp then
            -- Whole donor stack fits into destination stack (e.g., 4 + 4 -> 8)
            PickupContainerItem(src.bag, src.slot)
            if CursorHasItem() then
                PickupContainerItem(dst.bag, dst.slot)
                ClearCursorSafe()
            end
            return false, "Merging stacks (pending)"
        else
            -- Donor stack has more than neededTopUp (e.g., 6 + 4 when target is 8 -> split 2 from 4 onto 6)
            SplitContainerItem(src.bag, src.slot, neededTopUp)
            if CursorHasItem() then
                PickupContainerItem(dst.bag, dst.slot)
                ClearCursorSafe()
            end
            return false, "Merging partial stack (pending)"
        end
    end

    return false, "Unable to assemble stack of " .. tostring(targetSize)
end

local function ScheduleTimer(delaySeconds, actionName)
    state.timerElapsed = 0
    state.timerDuration = math.max(0.15, delaySeconds or 1.2)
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

    if not (SendMailFrame and SendMailFrame:IsShown()) then
        NS.EnsureSendMailTabOpen()
        ScheduleTimer(0.15, "STEP")
        SetStatus("Switching to Send Mail tab...")
        return
    end

    local alt = state.queue[state.pos]
    if not alt then
        state.mode = "IDLE"
        state.pendingAction = nil
        state.stagedQueue = {}
        NS.PrintSummary(string.format("Batch finished: %d/%d alts sent.", state.totalSent, #state.queue))
        SetStatus(string.format("Completed (%d/%d sent)", state.totalSent, #state.queue))
        return
    end

    local settings = NS.GetSettings()
    local targetItemID = alt.itemID or settings.dispatchItemID or NS.SCARLET_RUBY_ID
    local targetCat = NS.GetCatalogEntry(targetItemID)
    local targetStack = tonumber(alt.stackSize) or tonumber(settings.stackSize) or 5

    state.itemID = targetItemID
    state.itemName = targetCat.name
    state.stackSize = targetStack

    if NS.GetItemBagCount(state.itemID) < state.stackSize then
        state.mode = "IDLE"
        state.pendingAction = nil
        NS.PrintSummary("Out of " .. state.itemName .. " — batch stopped.")
        SetStatus("Stopped: Out of " .. state.itemName)
        return
    end

    state.currentTarget = alt
    SetSendMailRecipient(alt.name)

    local ok, errReason = AttachItemToSendSlot()
    if not ok then
        if errReason and errReason:find("pending") then
            ScheduleTimer(0.25, "STEP")
            SetStatus("Assembling stack for " .. alt.name .. "...")
            return
        end
        state.mode = "PAUSED"
        state.pendingAction = nil
        SetStatus("Paused on " .. alt.name .. ": " .. (errReason or "Attachment error"))
        return
    end

    local attachedName, attachedCount, attachedID = GetSendMailAttachmentInfo()
    if attachedName and attachedName ~= "" then
        state.itemName = attachedName
        if attachedCount and attachedCount > 0 then
            state.stackSize = attachedCount
        end
        if attachedID then
            state.itemID = attachedID
        end
    end

    local fmt = settings.mailSubjectFmt or "{item} x{amount}"
    local subj = fmt:gsub("{item}", state.itemName):gsub("{amount}", tostring(state.stackSize))
    if SendMailSubjectEditBox then
        SendMailSubjectEditBox:SetText(subj)
    end

    SetSendMailRecipient(alt.name)

    state.mode = "SENDING"
    state.sentThisAlt = false
    state.pendingAction = nil
    SetStatus(string.format("Sending %s x%d to %s (%d/%d)...", state.itemName, state.stackSize, alt.name, state.pos, #state.queue))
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
        local selID = settings.dispatchItemID or NS.SCARLET_RUBY_ID
        local cat = NS.GetCatalogEntry(selID)

        local sq = EnsureStagedQueueInitialized()
        state.queue = {}
        for i = 1, #sq do
            table.insert(state.queue, sq[i])
        end
        state.pos = 1
        state.itemID = selID
        state.itemName = cat.name
        state.stackSize = tonumber(settings.stackSize) or 5
        state.totalSent = 0
        state.retryCount = 0
        state.sentThisAlt = false
        NS.PrintSummary(string.format("Starting batch dispatch for %d active alt(s).", #state.queue))
        state.mode = "PREPARING"
        NS.EnsureSendMailTabOpen()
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
    state.sentThisAlt = false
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
    state.sentThisAlt = false
    state.pos = state.pos + 1
    if state.pos > #state.queue then
        state.mode = "IDLE"
        state.pendingAction = nil
        state.stagedQueue = {}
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
        -- Guard against duplicate MAIL_SEND_SUCCESS firings per mail in 3.3.5a
        if state.mode ~= "SENDING" or state.sentThisAlt then return end
        state.sentThisAlt = true

        local alt = state.queue[state.pos]
        if alt then
            state.totalSent = state.totalSent + 1
            if NS.RecordMailHistory then
                NS.RecordMailHistory(alt.name, state.itemName, state.itemID, state.stackSize)
            end
            local settings = NS.GetSettings()
            if settings.autoDisableSent and NS.ToggleAltEnabled then
                NS.ToggleAltEnabled(alt.index, false)
            end
            NS.PrintVerbose(string.format("Sent %s x%d to %s.", state.itemName, state.stackSize, alt.name))
        end

        state.retryCount = 0
        state.pos = state.pos + 1
        NS.FireCallback("BAGS_CHANGED")
        NS.FireCallback("MAILER_STATE_CHANGED", state)
        if state.pos > #state.queue then
            state.mode = "IDLE"
            state.pendingAction = nil
            state.stagedQueue = {}
            NS.PrintSummary(string.format("Batch finished: %d/%d alts sent.", state.totalSent, #state.queue))
            SetStatus(string.format("Completed (%d/%d sent)", state.totalSent, #state.queue))
        else
            local settings = NS.GetSettings()
            state.mode = "PREPARING"
            ScheduleTimer(settings.baseDelay or 1.2, "STEP")
            SetStatus(string.format("Sent %d/%d — pacing next send...", state.totalSent, #state.queue))
        end
    elseif event == "UI_ERROR_MESSAGE" and type(arg1) == "string" then
        if state.mode == "IDLE" or state.mode == "PAUSED" then return end
        -- Ignore stray UI errors after a mail already succeeded for this alt
        if state.sentThisAlt then return end

        local lower = arg1:lower()
        local isDbError = lower:find("internal mail database error", 1, true) ~= nil
        local alt = state.queue[state.pos]
        local altName = alt and alt.name or "alt"

        if isDbError then
            local deferredAlt = table.remove(state.queue, state.pos)
            if deferredAlt then
                table.insert(state.queue, deferredAlt)
                NS.PrintVerbose("Mail DB busy for " .. altName .. " — moved to back of queue.")
            end
            state.retryCount = 0
            state.sentThisAlt = false
            state.pendingAction = nil
            if ClearSendMailAttachment then
                ClearSendMailAttachment()
            end
            if #state.queue == 0 or state.pos > #state.queue then
                state.mode = "IDLE"
                state.stagedQueue = {}
                SetStatus(string.format("Completed (%d/%d sent)", state.totalSent, #state.queue))
                NS.FireCallback("MAILER_STATE_CHANGED", state)
                return
            end
            local settings = NS.GetSettings()
            state.mode = "PREPARING"
            ScheduleTimer(settings.baseDelay or 1.2, "STEP")
            SetStatus(string.format("Mail DB busy (%s) — moved to back, trying next...", altName))
            NS.FireCallback("MAILER_STATE_CHANGED", state)
            return
        end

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
            if state.queue and state.queue[state.pos] ~= nil and state.mode == "BACKOFF" then
                state.mode = "PREPARING"
                StepDispatch()
            end
        end
    end
end)

NS.RegisterCallback("MAIL_ENDED", function()
    if state.mode ~= "IDLE" then
        state.mode = "IDLE"
        state.pendingAction = nil
        state.sentThisAlt = false
        SetStatus("Mailbox closed")
    end
end)
