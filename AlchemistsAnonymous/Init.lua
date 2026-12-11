local addonName, NS = ...

NS.name = addonName
NS.version = "0.1.0"
NS.SCARLET_RUBY_ID = 36919
NS.SCARLET_RUBY_NAME = "Scarlet Ruby"

NS.TRANSMUTES = {
    { key = "cardinal",   category = "Gem",     shortLabel = "Cardinal",    spellName = "Transmute: Cardinal Ruby",      reagentIDs = { 36919 } },
    { key = "kingsamber", category = "Gem",     shortLabel = "King's",      spellName = "Transmute: King's Amber",       reagentIDs = { 36922 } },
    { key = "ametrine",   category = "Gem",     shortLabel = "Ametrine",    spellName = "Transmute: Ametrine",           reagentIDs = { 36925 } },
    { key = "dreadstone", category = "Gem",     shortLabel = "Dreadstone",  spellName = "Transmute: Dreadstone",         reagentIDs = { 36931 } },
    { key = "zircon",     category = "Gem",     shortLabel = "Zircon",      spellName = "Transmute: Majestic Zircon",    reagentIDs = { 36934 } },
    { key = "eyezul",     category = "Gem",     shortLabel = "Eye Zul",     spellName = "Transmute: Eye of Zul",         reagentIDs = { 36928 } },
    { key = "waterfire",  category = "Eternal", shortLabel = "Water -> Fire", spellName = "Transmute: Eternal Water to Fire", reagentIDs = { 35627 } },
    { key = "lifefire",   category = "Eternal", shortLabel = "Life -> Fire",  spellName = "Transmute: Eternal Life to Fire",  reagentIDs = { 35624 } },
}

NS.DEFAULT_SETTINGS = {
    stackSize        = 5,
    alchemistsOnly   = true,
    autoDisableSent  = false,
    autoSkipOnFail   = false,
    mailSubjectFmt   = "Scarlet Ruby x{amount}",
    autoOpenMail     = true,
    dockToMail       = true,
    autoOpenAlchemy  = true,
    showMinimap      = true,
    useElvUISkin     = false,
    baseDelay        = 1.2,
    retryDelays      = { 3, 5, 8 },
    maxRetries       = 3,
    retentionDays    = 30,
    chatVerbosity    = "summary", -- "silent", "summary", "verbose"
    minimapAngle     = 225,
    windowPos        = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 },
}

NS.CLASS_COLORS = {
    WARRIOR     = "C79C6E",
    PALADIN     = "F58CBA",
    HUNTER      = "ABD473",
    ROGUE       = "FFF569",
    PRIEST      = "FFFFFF",
    DEATHKNIGHT = "C41F3B",
    SHAMAN      = "0070DE",
    MAGE        = "69CCF0",
    WARLOCK     = "9482C9",
    DRUID       = "FF7D0A",
}

NS.SOURCE_COLORS = {
    Local   = "00CCFF",
    AltAcct = "FF8000",
    Manual  = "9D9D9D",
}

NS.callbacks = NS.callbacks or {}

function NS.RegisterCallback(eventName, fn)
    NS.callbacks[eventName] = NS.callbacks[eventName] or {}
    table.insert(NS.callbacks[eventName], fn)
end

function NS.FireCallback(eventName, ...)
    local list = NS.callbacks[eventName]
    if not list then return end
    for i = 1, #list do
        list[i](...)
    end
end

function NS.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[AA]|r " .. tostring(msg))
end

function NS.PrintVerbose(msg)
    local db = NS.GetSettings and NS.GetSettings()
    if db and db.chatVerbosity == "verbose" then
        NS.Print(msg)
    end
end

function NS.PrintSummary(msg)
    local db = NS.GetSettings and NS.GetSettings()
    if db and (db.chatVerbosity == "summary" or db.chatVerbosity == "verbose") then
        NS.Print(msg)
    end
end
