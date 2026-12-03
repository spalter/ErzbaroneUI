local root = (... or ".") .. "\\"

local function Widget()
    local widget = { shown = false }
    function widget:SetPoint(...) end
    function widget:SetShadowColor(...) end
    function widget:SetShadowOffset(...) end
    function widget:SetText(text) self.text = text end
    function widget:Show() self.shown = true end
    function widget:Hide() self.shown = false end
    function widget:CreateFontString()
        local text = Widget()
        self.fontString = text
        return text
    end
    return widget
end

local eventFrame
function CreateFrame()
    eventFrame = Widget()
    function eventFrame:RegisterEvent(event)
        self.events = self.events or {}
        self.events[event] = true
    end
    function eventFrame:SetScript(script, handler)
        self.scripts = self.scripts or {}
        self.scripts[script] = handler
    end
    return eventFrame
end

local plates = {}
local platesByUnit = {}
C_NamePlate = {
    GetNamePlates = function() return plates end,
    GetNamePlateForUnit = function(unit) return platesByUnit[unit] end,
}

local attackable = { nameplate1 = true, nameplate2 = false }
local health = { nameplate1 = 15420, nameplate2 = 800 }
local secretHealth = {}
local inCombat = false
function UnitCanAttack(_, unit) return attackable[unit] end
function UnitHealth(unit) return health[unit] end
function UnitAffectingCombat(unit)
    assert(unit == "player", "Nameplate visibility must use the player's combat state")
    return inCombat
end
function AbbreviateLargeNumbers(value)
    if value == secretHealth then
        return "compact:secret"
    end
    return "compact:" .. value
end

local function AddPlate(unit)
    local healthBar = Widget()
    local plate = {
        UnitFrame = {
            unit = unit,
            HealthBarsContainer = { healthBar = healthBar },
        },
    }
    plates[#plates + 1] = plate
    platesByUnit[unit] = plate
    return plate
end

local enemyPlate = AddPlate("nameplate1")
local friendlyPlate = AddPlate("nameplate2")
ErzbaroneUI = {}
ErzbaroneUISettings = { nameplateHealth = "always" }
dofile(root .. "modules\\nameplates.lua")
ErzbaroneUI.Nameplates:Initialize()

local enemyText = enemyPlate.UnitFrame.HealthBarsContainer.healthBar.ErzbaroneUIHealthText
local friendlyText = friendlyPlate.UnitFrame.HealthBarsContainer.healthBar.ErzbaroneUIHealthText
assert(enemyText and enemyText.shown and enemyText.text == "compact:15420",
    "Visible enemy nameplates show the abbreviated current health")
assert(not friendlyText, "Friendly nameplates do not get a health label")
assert(eventFrame.events.UNIT_HEALTH and eventFrame.events.NAME_PLATE_UNIT_ADDED
    and eventFrame.events.NAME_PLATE_UNIT_REMOVED and eventFrame.events.PLAYER_REGEN_DISABLED
    and eventFrame.events.PLAYER_REGEN_ENABLED and eventFrame.events.UNIT_FLAGS)

health.nameplate1 = secretHealth
eventFrame.scripts.OnEvent(eventFrame, "UNIT_HEALTH", "nameplate1")
assert(enemyText.text == "compact:secret", "Secret health values are passed directly to the Blizzard formatter")

health.nameplate1 = 9000
eventFrame.scripts.OnEvent(eventFrame, "UNIT_HEALTH", "nameplate1")
assert(enemyText.text == "compact:9000", "Health updates refresh the displayed number")

ErzbaroneUISettings.nameplateHealth = "off"
ErzbaroneUI.Nameplates:Update()
assert(not enemyText.shown and enemyText.text == "", "Disabling the setting clears and hides labels")

ErzbaroneUISettings.nameplateHealth = "always"
ErzbaroneUI.Nameplates:Update()
assert(enemyText.shown and enemyText.text == "compact:9000", "Enabling the setting refreshes visible plates")

ErzbaroneUISettings.nameplateHealth = "combat"
ErzbaroneUI.Nameplates:Update()
assert(not enemyText.shown, "Combat mode hides health outside combat")
inCombat = true
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_DISABLED")
assert(enemyText.shown and enemyText.text == "compact:9000", "Entering combat shows visible enemy health")
assert(not friendlyPlate.UnitFrame.HealthBarsContainer.healthBar.ErzbaroneUIHealthText,
    "Friendly nameplates stay hidden in combat")
attackable.nameplate3 = true
health.nameplate3 = 100
local newPlate = AddPlate("nameplate3")
eventFrame.scripts.OnEvent(eventFrame, "NAME_PLATE_UNIT_ADDED", "nameplate3")
local newText = newPlate.UnitFrame.HealthBarsContainer.healthBar.ErzbaroneUIHealthText
assert(newText and newText.shown, "New enemy nameplates show health during combat")
health.nameplate1 = secretHealth
eventFrame.scripts.OnEvent(eventFrame, "UNIT_HEALTH", "nameplate1")
assert(enemyText.text == "compact:secret", "Combat mode passes secret health to the formatter")
ErzbaroneUI.Nameplates:Initialize()
assert(enemyText.shown and enemyText.text == "compact:secret", "Initializing in combat shows health")
inCombat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(not enemyText.shown and enemyText.text == "", "Leaving combat hides visible enemy health")
assert(not newText.shown, "Leaving combat refreshes all visible enemy plates")
eventFrame.scripts.OnEvent(eventFrame, "UNIT_HEALTH", "nameplate1")
assert(not enemyText.shown, "Health updates cannot show combat-only labels outside combat")
inCombat = true
eventFrame.scripts.OnEvent(eventFrame, "UNIT_FLAGS", "player")
assert(enemyText.shown and newText.shown, "Player combat flag updates refresh visible plates")
ErzbaroneUISettings.nameplateHealth = "off"
ErzbaroneUI.Nameplates:Update()
assert(not enemyText.shown and not newText.shown, "Off mode hides health even in combat")
inCombat = false
ErzbaroneUISettings.nameplateHealth = "always"
ErzbaroneUI.Nameplates:Update()
assert(enemyText.shown, "Always mode shows health outside combat")

platesByUnit.nameplate1 = nil
eventFrame.scripts.OnEvent(eventFrame, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
assert(not enemyText.shown and enemyText.text == "", "Removed nameplates clear their labels")

print("nameplates_test.lua: all assertions passed")
