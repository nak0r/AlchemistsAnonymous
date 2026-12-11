local addonName, NS = ...

function NS.RecordMailHistory(recipient, itemName, itemID, amount)
    local node = NS.GetRealmData()
    local sender = UnitName("player") or "Unknown"
    table.insert(node.history, 1, {
        ts = time(),
        sender = sender,
        recipient = recipient,
        item = itemName or NS.SCARLET_RUBY_NAME,
        itemID = itemID or NS.SCARLET_RUBY_ID,
        amount = tonumber(amount) or 1,
    })
    NS.FireCallback("HISTORY_CHANGED")
end

function NS.PruneOldHistory()
    local settings = NS.GetSettings()
    local days = tonumber(settings.retentionDays) or 30
    if days <= 0 then return end

    local cutoff = time() - (days * 86400)
    local node = NS.GetRealmData()
    local kept = {}
    local removed = 0
    for i = 1, #node.history do
        local entry = node.history[i]
        if entry.ts and entry.ts >= cutoff then
            table.insert(kept, entry)
        else
            removed = removed + 1
        end
    end
    if removed > 0 then
        node.history = kept
        NS.FireCallback("HISTORY_CHANGED")
    end
end

function NS.ClearHistory()
    local node = NS.GetRealmData()
    wipe(node.history)
    NS.FireCallback("HISTORY_CHANGED")
    NS.Print("Send history cleared.")
end

function NS.GetFilteredHistory(filterText)
    local node = NS.GetRealmData()
    local needle = (filterText or ""):match("^%s*(.-)%s*$"):lower()
    local out = {}
    for i = 1, #node.history do
        local entry = node.history[i]
        if needle == "" or (entry.recipient and entry.recipient:lower():find(needle, 1, true)) then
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
        local amt = e.amount or 0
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
