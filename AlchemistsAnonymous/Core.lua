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
    local s = DeepCopyDefaults(NS.DEFAULT_SETTINGS, AlchemistsAnonymousDB.settings)
    AlchemistsAnonymousDB.settings = s
    -- One-time fix: 0.1.0 saved "Scarlet Ruby x{amount}" as the subject, which hard-codes
    -- the item name. Later defaults never replaced it because saved values win.
    if not s.subjectFmtMigrated then
        if s.mailSubjectFmt == "Scarlet Ruby x{amount}" then
            s.mailSubjectFmt = NS.DEFAULT_SETTINGS.mailSubjectFmt
        end
        s.subjectFmtMigrated = true
    end
    return s
end

function NS.GetActiveTheme()
    local s = NS.GetSettings()
    local key = s.uiTheme or "slate"
    return NS.UI_THEMES[key] or NS.UI_THEMES.slate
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
    node.syncedChars = node.syncedChars or {} -- other accounts' chars (Sync.lua)
    node.roster = node.roster or {}
    node.history = node.history or {}
    node.mailQueue = node.mailQueue or {}
    return node
end

function NS.ResetSettingsToDefault()
    AlchemistsAnonymousDB.settings = DeepCopyDefaults(NS.DEFAULT_SETTINGS, {})
    NS.FireCallback("THEME_CHANGED", AlchemistsAnonymousDB.settings.uiTheme)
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
    elseif msg == "quick" or msg == "qt" then
        NS.FireCallback("TOGGLE_QUICK_TRANSMUTE")
    elseif msg == "clear" then
        if NS.ClearMailQueue then
            NS.ClearMailQueue()
        end
    elseif msg == "reset" then
        NS.ResetWindowPosition()
    elseif msg:match("^sync") then
        local target = msg:match("^sync%s+(%S+)") or NS.GetSettings().syncLastTarget
        if NS.StartSync then NS.StartSync(target) end
    else
        NS.Print("Commands: /aa (toggle), /aa show|hide, /aa quick, /aa log, /aa settings, /aa export, /aa import, /aa sync <name>, /aa reset")
    end
end


SLASH_ALCHEMISTSANONYMOUS1 = "/aa"
SLASH_ALCHEMISTSANONYMOUS2 = "/alchemistsanonymous"
SlashCmdList["ALCHEMISTSANONYMOUS"] = HandleSlashCommand

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("SKILL_LINES_CHANGED")
eventFrame:RegisterEvent("MAIL_SHOW")
eventFrame:RegisterEvent("MAIL_CLOSED")
eventFrame:RegisterEvent("TRADE_SKILL_SHOW")
eventFrame:RegisterEvent("TRADE_SKILL_CLOSE")
eventFrame:RegisterEvent("TRADE_SKILL_UPDATE")
eventFrame:RegisterEvent("BAG_UPDATE")
eventFrame:RegisterEvent("SPELL_UPDATE_COOLDOWN")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        AlchemistsAnonymousDB = AlchemistsAnonymousDB or { profileVersion = 1 }
        AlchemistsAnonymousDB.profileVersion = AlchemistsAnonymousDB.profileVersion or 1
        if arg1 == addonName then
            NS.GetSettings()
            NS.GetRealmData()
            if NS.SyncStagedQueueFromSaved then
                NS.SyncStagedQueueFromSaved()
            end
            NS.FireCallback("ADDON_READY")
        end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" or event == "SKILL_LINES_CHANGED" then
        if NS.RecordCurrentCharacter then
            NS.RecordCurrentCharacter()
        end
        if event == "PLAYER_LOGIN" then
            if NS.SyncStagedQueueFromSaved then
                NS.SyncStagedQueueFromSaved()
            end
            if NS.PruneOldHistory then
                NS.PruneOldHistory()
            end
            NS.FireCallback("PLAYER_READY")
        end
    elseif event == "MAIL_SHOW" then
        NS.FireCallback("MAIL_OPENED")
    elseif event == "MAIL_CLOSED" then
        NS.FireCallback("MAIL_ENDED")
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" then
        if NS.RecordCurrentCharacter and event == "TRADE_SKILL_SHOW" then
            NS.RecordCurrentCharacter()
        end
        if NS.SyncCurrentCharacterCooldowns then
            NS.SyncCurrentCharacterCooldowns()
        end
        if NS.ProcessPendingRecipe then
            NS.ProcessPendingRecipe()
        end
        NS.FireCallback("TRADESKILL_CHANGED")
    elseif event == "TRADE_SKILL_CLOSE" then
        NS.FireCallback("TRADESKILL_CHANGED")
    elseif event == "BAG_UPDATE" then
        NS.FireCallback("BAGS_CHANGED", arg1)
    elseif event == "SPELL_UPDATE_COOLDOWN" then
        if NS.SyncCurrentCharacterCooldowns then
            NS.SyncCurrentCharacterCooldowns()
        end
        NS.FireCallback("TRADESKILL_CHANGED")
    elseif event == "PLAYER_ENTERING_WORLD" then
        if NS.SyncCurrentCharacterCooldowns then
            NS.SyncCurrentCharacterCooldowns()
        end
    end
end)
