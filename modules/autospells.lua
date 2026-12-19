ErzbaroneUI = ErzbaroneUI or {}
ErzbaroneUI.AutoSpells = {}

local CVAR = "AutoPushSpellToActionBar"
local ready = false

function ErzbaroneUI.AutoSpells:Update()
    if not ready then
        return false
    end
    local current = C_CVar.GetCVar(CVAR)
    if current ~= "0" and current ~= "1" then
        print("ErzbaroneUI: Automatic spell placement setting is unavailable.")
        return false
    end
    local target = ErzbaroneUISettings.preventAutoSpellPlacement and "0" or "1"
    if current ~= target and (not C_CVar.SetCVar(CVAR, target) or C_CVar.GetCVar(CVAR) ~= target) then
        print("ErzbaroneUI: Could not change automatic spell placement.")
        return false
    end
    return true
end

function ErzbaroneUI.AutoSpells:Initialize()
    -- Early addon-load writes can be overwritten by the client's saved CVars.
    EventUtil.ContinueOnVariablesLoaded(function()
        ready = true
        self:Update()
    end)
end
