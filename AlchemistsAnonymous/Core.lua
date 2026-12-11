local addonName, NS = ...

local function DeepCopyDefaults(defaults, target)
    if type(target) ~= "table" then
        target = {}
    end
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            target[k] = DeepCopyDefaults(v, target[k])
        elseif target[k] == nil then
            target[k] = v
        end
    end
    return target
end

function NS.GetPlayerContext()
    local name = UnitName("player") or "Unknown"
    local realm = GetRealmName() or "Realm"
    local faction = UnitFactionGroup("player") or "Neutral"
    local _, classFile = UnitClass("player")
    return name, realm, faction, classFile
end

function NS.GetSettings()
    AlchemistsAnonymousDB = AlchemistsAnonymousDB or {}
    AlchemistsAnonymousDB.settings = DeepCopyDefaults(NS.DEFAULT_SETTINGS, AlchemistsAnonymousDB.settings)
    return AlchemistsAnonymousDB.settings
end

function NS.GetRealmData(realm, faction)
    AlchemistsAnonymousDB = AlchemistsAnonymousDB or {}
    AlchemistsAnonymousDB.realms = AlchemistsAnonymousDB.realms or {}

    local _, curRealm, curFaction = NS.GetPlayerContext()
    realm = realm or curRealm
    faction = faction or curFaction

    AlchemistsAnonymousDB.realms[realm] = AlchemistsAnonymousDB.realms[realm] or {}
    AlchemistsAnonymousDB.realms[realm][faction] = AlchemistsAnonymousDB.realms[realm][faction] or {}

    local node = AlchemistsAnonymousDB.realms[realm][faction]
    node.knownChars = node.knownChars or {}
    node.roster = node.roster or {}
    node.history = node.history or {}
    return node
end

function NS.ResetSettingsToDefault()
    AlchemistsAnonymousDB.settings = DeepCopyDefaults(NS.DEFAULT_SETTINGS, {})
    NS.FireCallback("SETTINGS_CHANGED", AlchemistsAnonymousDB.settings)
    NS.Print("Settings reset to defaults.")
end

function NS.ResetWindowPosition()
    local s = NS.GetSettings()
    s.windowPos = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 }
    NS.FireCallback("WINDOW_POS_RESET", s.windowPos)
    NS.Print("Window position reset to center.")
end

local function HandleSlashCommand(msg)
    msg = (msg or ""):match("^%s*(.-)%s*$"):lower()
    if msg == "" then
        NS.FireCallback("TOGGLE_MAIN_FRAME")
    elseif msg == "show" then
        NS.FireCallback("SET_MAIN_FRAME_SHOWN", true)
    elseif msg == "hide" then
        NS.FireCallback("SET_MAIN_FRAME_SHOWN", false)
    elseif msg == "log" then
        NS.FireCallback("OPEN_TAB", "log")
    elseif msg == "settings" or msg == "options" then
        NS.FireCallback("OPEN_TAB", "settings")
    elseif msg == "export" then
        NS.FireCallback("OPEN_POPUP", "export")
    elseif msg == "import" then
        NS.FireCallback("OPEN_POPUP", "import")
    elseif msg == "reset" then
        NS.ResetWindowPosition()
    else
        NS.Print("Commands: /aa (toggle), /aa show|hide, /aa log, /aa settings, /aa export, /aa import, /aa reset")
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("MAIL_SHOW")
eventFrame:RegisterEvent("MAIL_CLOSED")
eventFrame:RegisterEvent("TRADE_SKILL_SHOW")
eventFrame:RegisterEvent("TRADE_SKILL_CLOSE")
eventFrame:RegisterEvent("TRADE_SKILL_UPDATE")
eventFrame:RegisterEvent("BAG_UPDATE")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        AlchemistsAnonymousDB = AlchemistsAnonymousDB or { profileVersion = 1 }
        AlchemistsAnonymousDB.profileVersion = AlchemistsAnonymousDB.profileVersion or 1
        NS.GetSettings()
        NS.GetRealmData()

        SLASH_ALCHEMISTSANONYMOUS1 = "/aa"
        SLASH_ALCHEMISTSANONYMOUS2 = "/alchemistsanonymous"
        SlashCmdList["ALCHEMISTSANONYMOUS"] = HandleSlashCommand

        NS.FireCallback("ADDON_READY")
    elseif event == "PLAYER_LOGIN" then
        if NS.RecordCurrentCharacter then
            NS.RecordCurrentCharacter()
        end
        if NS.PruneOldHistory then
            NS.PruneOldHistory()
        end
        NS.FireCallback("PLAYER_READY")
    elseif event == "MAIL_SHOW" then
        NS.FireCallback("MAIL_OPENED")
        local s = NS.GetSettings()
        if s.autoOpenMail then
            NS.FireCallback("OPEN_TAB", "batch")
        end
    elseif event == "MAIL_CLOSED" then
        NS.FireCallback("MAIL_ENDED")
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" then
        if NS.RecordCurrentCharacter and event == "TRADE_SKILL_SHOW" then
            NS.RecordCurrentCharacter()
        end
        NS.FireCallback("TRADESKILL_CHANGED")
        local s = NS.GetSettings()
        if event == "TRADE_SKILL_SHOW" and s.autoOpenAlchemy and NS.IsAlchemyOpen and NS.IsAlchemyOpen() then
            NS.FireCallback("SET_MAIN_FRAME_SHOWN", true)
        end
    elseif event == "TRADE_SKILL_CLOSE" then
        NS.FireCallback("TRADESKILL_CHANGED")
    elseif event == "BAG_UPDATE" then
        NS.FireCallback("BAGS_CHANGED", arg1)
    end
end)
