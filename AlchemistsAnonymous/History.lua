local addonName, NS = ...

local function NormalizeBundleItems(items, fallbackItemName, fallbackItemID, fallbackAmount)
    local out = {}
    if type(items) == "table" and #items > 0 then
        for i = 1, #items do
            local it = items[i]
            if type(it) == "table" then
                local id = tonumber(it.itemID) or fallbackItemID or NS.SCARLET_RUBY_ID
                local cat = NS.GetCatalogEntry and NS.GetCatalogEntry(id)
                local name = it.itemName or it.item or (cat and cat.name) or fallbackItemName or NS.SCARLET_RUBY_NAME
                local amt = tonumber(it.stackSize) or tonumber(it.amount) or 1
                local qual = tonumber(it.quality) or (cat and cat.quality) or 1
                table.insert(out, {
                    itemID = id,
                    itemName = name,
                    amount = amt,
                    quality = qual,
                })
            end
        end
    end

    if #out == 0 then
        local id = tonumber(fallbackItemID) or NS.SCARLET_RUBY_ID
        local cat = NS.GetCatalogEntry and NS.GetCatalogEntry(id)
        local name = fallbackItemName or (cat and cat.name) or NS.SCARLET_RUBY_NAME
        local amt = tonumber(fallbackAmount) or 1
        local qual = (cat and cat.quality) or 1
        table.insert(out, {
            itemID = id,
            itemName = name,
            amount = amt,
            quality = qual,
        })
    end

    return out
end

function NS.GetHistoryEntryItems(entry)
    if type(entry) ~= "table" then return {} end
    if type(entry.items) == "table" and #entry.items > 0 then
        return NormalizeBundleItems(entry.items, entry.item, entry.itemID, entry.amount)
    end
    return NormalizeBundleItems(nil, entry.item, entry.itemID, entry.amount)
end

function NS.GetHistoryEntryTotalAmount(entry)
    if type(entry) ~= "table" then return 0 end
    if type(entry.items) == "table" and #entry.items > 0 then
        local total = 0
        local items = NS.GetHistoryEntryItems(entry)
        for i = 1, #items do
            total = total + (tonumber(items[i].amount) or 0)
        end
        return total
    end
    return tonumber(entry.amount) or 0
end

function NS.RecordMailHistory(recipient, itemName, itemID, amount, bundleItems)
    local node = NS.GetRealmData()
    local sender = UnitName("player") or "Unknown"
    local items = NormalizeBundleItems(bundleItems, itemName, itemID, amount)
    local primary = items[1]
    local totalAmount = 0
    for i = 1, #items do
        totalAmount = totalAmount + (tonumber(items[i].amount) or 0)
    end

    local record = {
        ts = time(),
        sender = sender,
        recipient = recipient,
        item = primary.itemName,
        itemID = primary.itemID,
        amount = (#items > 1) and totalAmount or primary.amount,
    }
    if #items > 1 then
        record.items = {}
        for i = 1, #items do
            local it = items[i]
            table.insert(record.items, {
                itemID = it.itemID,
                itemName = it.itemName,
                amount = it.amount,
                quality = it.quality,
            })
        end
        record.bundleCount = #items
    end

    table.insert(node.history, 1, record)
    NS.FireCallback("HISTORY_CHANGED")
end

function NS.PruneOldHistory()
    -- History persists indefinitely until explicitly cleared by the user
    return
end

function NS.ClearHistory()
    local node = NS.GetRealmData()
    wipe(node.history)
    NS.FireCallback("HISTORY_CHANGED")
    NS.Print("Send history cleared.")
end

local function EntryMatchesNeedle(entry, needle)
    if not needle or needle == "" then
        return true
    end
    local ts = tonumber(entry.ts) or time()
    local dtStr = date("%Y-%m-%d %H:%M", ts):lower()
    local dtSecStr = date("%Y-%m-%d %H:%M:%S", ts):lower()
    local items = NS.GetHistoryEntryItems(entry)

    local parts = {}
    for i = 1, #items do
        local it = items[i]
        table.insert(parts, string.format("%s x%d", it.itemName, it.amount))
        table.insert(parts, it.itemName:lower())
        table.insert(parts, ("x" .. tostring(it.amount)):lower())
        table.insert(parts, tostring(it.amount):lower())
        table.insert(parts, tostring(it.itemID):lower())
    end
    if #items > 1 then
        table.insert(parts, "bundle")
        table.insert(parts, tostring(#items) .. " items")
        table.insert(parts, tostring(#items) .. "-item mail")
    end

    local fields = {
        dtStr,
        dtSecStr,
        entry.sender and tostring(entry.sender):lower() or "",
        entry.recipient and tostring(entry.recipient):lower() or "",
        table.concat(parts, " "),
    }

    for i = 1, #fields do
        local val = fields[i]
        if val ~= "" and val:find(needle, 1, true) then
            return true
        end
    end
    return false
end

function NS.GetFilteredHistory(filterText)
    local node = NS.GetRealmData()
    local needle = (filterText or ""):match("^%s*(.-)%s*$"):lower()
    local out = {}
    for i = 1, #node.history do
        local entry = node.history[i]
        if EntryMatchesNeedle(entry, needle) then
            table.insert(out, entry)
        end
    end
    return out
end

function NS.GetHistorySummary()
    local node = NS.GetRealmData()
    local now = time()
    local dayAgo = now - 86400
    local weekAgo = now - (7 * 86400)
    local todayCount, weekCount, allTimeCount = 0, 0, 0

    for i = 1, #node.history do
        local e = node.history[i]
        local amt = NS.GetHistoryEntryTotalAmount(e)
        allTimeCount = allTimeCount + amt
        if e.ts and e.ts >= dayAgo then
            todayCount = todayCount + amt
        end
        if e.ts and e.ts >= weekAgo then
            weekCount = weekCount + amt
        end
    end
    return todayCount, weekCount, allTimeCount
end
