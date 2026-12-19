local addonName, NS = ...

NS.name = addonName
NS.version = "0.4.53"
NS.SCARLET_RUBY_ID = 36918
-- Per-alt custom item overrides are disabled: Step 2 always sends the Step 1 item.
-- Set to true to re-enable the Step 2 item picker (code kept intact).
NS.ALLOW_ALT_ITEM_OVERRIDE = false
NS.SCARLET_RUBY_NAME = "Scarlet Ruby"

-- Quick Transmute & Cooldown buttons in top panel
-- Epic gem transmutes use full names and each associated epic gem icon
NS.TRANSMUTES = {
    {
        key = "cardinal", category = "Gem", shortLabel = "Cardinal Ruby",
        spellID = 66659, spellName = "Transmute: Cardinal Ruby",
        resultItemID = 36919, fallbackIcon = "Interface\\Icons\\INV_Jewelcrafting_Gem_31",
        reagents = { { id = 36918, count = 1 }, { id = 36860, count = 1 } }, -- Scarlet Ruby, Eternal Fire
        btnFill   = { 0.34, 0.11, 0.14, 0.92 },
        btnHover  = { 0.45, 0.15, 0.19, 0.96 },
        btnBorder = { 0.72, 0.24, 0.28, 0.90 },
    },
    {
        key = "kingsamber", category = "Gem", shortLabel = "King's Amber",
        spellID = 66660, spellName = "Transmute: King's Amber",
        resultItemID = 36922, fallbackIcon = "Interface\\Icons\\INV_Jewelcrafting_Gem_36",
        reagents = { { id = 36921, count = 1 }, { id = 35625, count = 1 } }, -- Autumn's Glow, Eternal Life
        btnFill   = { 0.36, 0.26, 0.09, 0.92 },
        btnHover  = { 0.48, 0.35, 0.12, 0.96 },
        btnBorder = { 0.80, 0.60, 0.18, 0.90 },
    },
    {
        key = "ametrine", category = "Gem", shortLabel = "Ametrine",
        spellID = 66658, spellName = "Transmute: Ametrine",
        resultItemID = 36931, fallbackIcon = "Interface\\Icons\\INV_Jewelcrafting_Gem_33",
        reagents = { { id = 36930, count = 1 }, { id = 35627, count = 1 } }, -- Monarch Topaz, Eternal Shadow
        btnFill   = { 0.36, 0.18, 0.10, 0.92 },
        btnHover  = { 0.48, 0.24, 0.13, 0.96 },
        btnBorder = { 0.80, 0.42, 0.20, 0.90 },
    },
    {
        key = "dreadstone", category = "Gem", shortLabel = "Dreadstone",
        spellID = 66662, spellName = "Transmute: Dreadstone",
        resultItemID = 36928, fallbackIcon = "Interface\\Icons\\INV_Jewelcrafting_Gem_35",
        reagents = { { id = 36927, count = 1 }, { id = 35627, count = 1 } }, -- Twilight Opal, Eternal Shadow
        btnFill   = { 0.24, 0.14, 0.34, 0.92 },
        btnHover  = { 0.32, 0.19, 0.45, 0.96 },
        btnBorder = { 0.56, 0.34, 0.78, 0.90 },
    },
    {
        key = "zircon", category = "Gem", shortLabel = "Majestic Zircon",
        spellID = 66663, spellName = "Transmute: Majestic Zircon",
        resultItemID = 36925, fallbackIcon = "Interface\\Icons\\INV_Jewelcrafting_Gem_32",
        reagents = { { id = 36924, count = 1 }, { id = 35623, count = 1 } }, -- Sky Sapphire, Eternal Air
        btnFill   = { 0.11, 0.23, 0.36, 0.92 },
        btnHover  = { 0.15, 0.31, 0.48, 0.96 },
        btnBorder = { 0.26, 0.54, 0.82, 0.90 },
    },
    {
        key = "eyezul", category = "Gem", shortLabel = "Eye of Zul",
        spellID = 66664, spellName = "Transmute: Eye of Zul",
        resultItemID = 36934, fallbackIcon = "Interface\\Icons\\INV_Jewelcrafting_Gem_34",
        reagents = { { id = 36933, count = 3 } }, -- Forest Emerald
        btnFill   = { 0.12, 0.28, 0.17, 0.92 },
        btnHover  = { 0.16, 0.38, 0.23, 0.96 },
        btnBorder = { 0.26, 0.64, 0.38, 0.90 },
    },
    {
        key = "waterfire", category = "Eternal", shortLabel = "Water -> Fire",
        profession = "Alchemy",
        spellID = 53784, spellName = "Transmute: Eternal Water to Fire",
        resultItemID = 36860, fallbackIcon = "Interface\\Icons\\INV_Elemental_Eternal_Fire",
        reagents = { { id = 35622, count = 1 } }, -- Eternal Water
        gradFrom  = { 0.22, 0.56, 0.86, 0.72 },
        gradTo    = { 0.78, 0.26, 0.12, 0.72 },
        btnBorder = { 0.48, 0.44, 0.56, 0.90 },
    },
    {
        key = "lifefire", category = "Eternal", shortLabel = "Life -> Fire",
        profession = "Alchemy",
        spellID = 53773, spellName = "Transmute: Eternal Life to Fire",
        resultItemID = 36860, fallbackIcon = "Interface\\Icons\\INV_Elemental_Eternal_Fire",
        reagents = { { id = 35625, count = 1 } }, -- Eternal Life
        gradFrom  = { 0.22, 0.62, 0.28, 0.72 },
        gradTo    = { 0.78, 0.26, 0.12, 0.72 },
        btnBorder = { 0.52, 0.46, 0.22, 0.90 },
    },
    {
        key = "icyprism", category = "Jewelcrafting", shortLabel = "Icy Prism",
        profession = "Jewelcrafting",
        spellID = 62242, spellName = "Icy Prism",
        resultItemID = 44943, fallbackIcon = "Interface\\Icons\\INV_Enchant_PrismaticSphere",
        reagents = {
            { id = 43102, count = 1 }, -- Frozen Orb
            { id = 36923, count = 1 }, -- Chalcedony
            { id = 36926, count = 1 }, -- Shadow Crystal
            { id = 36932, count = 1 }, -- Dark Jade
        },
        btnFill   = { 0.12, 0.26, 0.38, 0.92 },
        btnHover  = { 0.16, 0.36, 0.52, 0.96 },
        btnBorder = { 0.34, 0.72, 0.94, 0.90 },
    },
}

-- Items an Icy Prism can contain, in fixed order: the 6 rare gems first,
-- then the 6 epic gems, then Dragon's Eye. Stats.lua detection only credits
-- these items while a prism opening is being tracked, and the sync wire
-- format carries their counts in this order.
NS.ICY_PRISM_LOOT = {
    { id = 36918, name = "Scarlet Ruby",    quality = 3 }, -- rare
    { id = 36921, name = "Autumn's Glow",   quality = 3 },
    { id = 36924, name = "Sky Sapphire",    quality = 3 },
    { id = 36927, name = "Twilight Opal",   quality = 3 },
    { id = 36930, name = "Monarch Topaz",   quality = 3 },
    { id = 36933, name = "Forest Emerald",  quality = 3 },
    { id = 36919, name = "Cardinal Ruby",   quality = 4 }, -- epic
    { id = 36922, name = "King's Amber",    quality = 4 },
    { id = 36925, name = "Majestic Zircon", quality = 4 },
    { id = 36928, name = "Dreadstone",      quality = 4 },
    { id = 36931, name = "Ametrine",        quality = 4 },
    { id = 36934, name = "Eye of Zul",      quality = 4 },
    { id = 42225, name = "Dragon's Eye",    quality = 3 }, -- special
}

-- Canonical WotLK transmute & Jewelcrafting item ID -> name/quality lookup
NS.DISPATCH_CATALOG = {
    { id = 36918, name = "Scarlet Ruby",         quality = 3 },
    { id = 36919, name = "Cardinal Ruby",        quality = 4 },
    { id = 36922, name = "King's Amber",         quality = 4 },
    { id = 36931, name = "Ametrine",             quality = 4 },
    { id = 36928, name = "Dreadstone",           quality = 4 },
    { id = 36925, name = "Majestic Zircon",      quality = 4 },
    { id = 36934, name = "Eye of Zul",           quality = 4 },
    { id = 43102, name = "Frozen Orb",           quality = 3 },
    { id = 36926, name = "Shadow Crystal",       quality = 3 },
    { id = 36932, name = "Dark Jade",            quality = 3 },
    { id = 36923, name = "Chalcedony",           quality = 3 },
    { id = 36917, name = "Bloodstone",           quality = 3 },
    { id = 36929, name = "Huge Citrine",         quality = 3 },
    { id = 36920, name = "Sun Crystal",          quality = 3 },
    { id = 41334, name = "Earthsiege Diamond",   quality = 3 },
    { id = 41266, name = "Skyflare Diamond",     quality = 3 },
    { id = 42225, name = "Dragon's Eye",         quality = 3 },
    { id = 35622, name = "Eternal Water",        quality = 2 },
    { id = 35623, name = "Eternal Air",          quality = 2 },
    { id = 35624, name = "Eternal Earth",        quality = 2 },
    { id = 35625, name = "Eternal Life",         quality = 2 },
    { id = 35627, name = "Eternal Shadow",       quality = 2 },
    { id = 36860, name = "Eternal Fire",         quality = 2 },
    { id = 36913, name = "Saronite Bar",         quality = 1 },
    { id = 37663, name = "Titansteel Bar",       quality = 3 },
}

NS.QUALITY_COLORS = {
    [0] = "9D9D9D",
    [1] = "FFFFFF",
    [2] = "1EFF00",
    [3] = "0070DD",
    [4] = "A335EE",
}

NS.UI_THEMES = {
    slate = {
        key         = "slate",
        label       = "Dark Slate (Editorial)",
        bgColor     = { 0.09, 0.10, 0.12, 0.96 },
        panelColor  = { 0.11, 0.12, 0.15, 0.92 },
        rowColor    = { 0.13, 0.14, 0.17, 0.85 },
        borderColor = { 0.20, 0.22, 0.26, 0.90 },
        subBorder   = { 0.17, 0.19, 0.23, 0.85 },
        accentColor = { 0.82, 0.69, 0.36, 1.00 },
        headerGold  = "D9BA66",
        textMuted   = "8E939E",
        btnNormal   = { 0.15, 0.16, 0.20, 0.95 },
        btnNormalHi = { 0.19, 0.21, 0.26, 0.98 },
        btnPrimary  = { 0.45, 0.15, 0.15, 0.95 },
        btnPrimHi   = { 0.58, 0.20, 0.20, 0.98 },
        pillGem     = { 0.22, 0.16, 0.28, 0.90 },
        pillGemBdr  = { 0.40, 0.28, 0.52, 0.85 },
        pillEt      = { 0.14, 0.23, 0.17, 0.90 },
        pillEtBdr   = { 0.24, 0.44, 0.30, 0.85 },
    },
    glass = {
        key         = "glass",
        label       = "Dark Glass (Translucent)",
        bgColor     = { 0.05, 0.06, 0.08, 0.84 },
        panelColor  = { 0.08, 0.09, 0.12, 0.78 },
        rowColor    = { 0.10, 0.11, 0.15, 0.74 },
        borderColor = { 0.45, 0.38, 0.24, 0.92 },
        subBorder   = { 0.28, 0.25, 0.20, 0.82 },
        accentColor = { 0.95, 0.78, 0.28, 1.00 },
        headerGold  = "F2C84B",
        textMuted   = "9CA3AF",
        btnNormal   = { 0.11, 0.12, 0.16, 0.88 },
        btnNormalHi = { 0.16, 0.18, 0.24, 0.94 },
        btnPrimary  = { 0.48, 0.14, 0.11, 0.92 },
        btnPrimHi   = { 0.64, 0.20, 0.15, 0.96 },
        pillGem     = { 0.16, 0.14, 0.22, 0.86 },
        pillGemBdr  = { 0.52, 0.30, 0.72, 0.90 },
        pillEt      = { 0.11, 0.19, 0.15, 0.86 },
        pillEtBdr   = { 0.20, 0.68, 0.36, 0.90 },
    },
}

NS.DEFAULT_SETTINGS = {
    uiTheme          = "slate",
    dispatchItemID   = 36918,
    stackSize        = 5,
    alchemistsOnly   = false,
    autoDisableSent  = false,
    autoSkipOnFail   = false,
    mailSubjectFmt   = "{item} x{amount}",
    showQuickTransmuteOnLogin = true,
    quickTransmuteOnlyIfProfession = false, -- startup popup needs Alchemy or Jewelcrafting
    quickTransmuteOnlyIfReady      = false, -- startup popup needs the relevant cooldowns ready
    showMinimap              = true,
    useElvUISkin     = false,
    baseDelay        = 1.2,
    retryDelays      = { 3, 5, 8 },
    maxRetries       = 3,
    retentionDays    = 30,
    chatVerbosity    = "summary",
    minimapAngle     = 225,
    windowPos        = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 },
    syncEnabled      = true,
    autoSync         = true,
    quickMailAutoOpen = true,
    quickMailNeverShow = false,
    quickTransmutePos = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 140 },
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
    Local   = "56B6C2",
    AltAcct = "D19A66",
    Manual  = "8E939E",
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
    DEFAULT_CHAT_FRAME:AddMessage("|cffd9ba66[AA]|r " .. tostring(msg))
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
