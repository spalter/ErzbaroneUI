local root = (... or ".") .. "\\"

local function Equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local frames = {}
local function Widget()
    local widget = { alpha = 1, alphaWrites = 0, shown = true }
    function widget:Hide() self.shown = false end
    function widget:IsShown() return self.shown end
    function widget:IsMouseOver() return self.hovered end
    function widget:IsMenuOpen() return self.menuOpen end
    function widget:GetAlpha() return self.alpha end
    function widget:SetAlpha(alpha)
        self.alpha = alpha
        self.alphaWrites = self.alphaWrites + 1
    end
    function widget:SetScript(script, callback) self[script] = callback end
    return widget
end
function CreateFrame()
    local frame = Widget()
    frames[#frames + 1] = frame
    return frame
end

MinimapCluster = { Tracking = Widget(), MinimapContainer = Widget() }
MinimapCluster.Tracking.Button = Widget()
MinimapCluster.MinimapContainer.PlayerCoords = Widget()
TimeManagerClockButton = Widget()
GameTimeFrame, AddonCompartmentFrame = Widget(), Widget()
GameTimeCalendarInvitesTexture = Widget()
GameTimeCalendarInvitesTexture.shown = false
local editMode = false
EditModeManagerFrame = { IsEditModeActive = function() return editMode end }
ErzbaroneUISettings = { compactMinimap = false, fadeMinimapButtons = true }
dofile(root .. "modules\\minimap.lua")
ErzbaroneUI.Minimap:Update()
local fader = frames[2]
local function Tick(elapsed) fader:OnUpdate(elapsed or 1) end
local function Writes()
    return MinimapCluster.Tracking.alphaWrites + GameTimeFrame.alphaWrites + AddonCompartmentFrame.alphaWrites
        + TimeManagerClockButton.alphaWrites + MinimapCluster.MinimapContainer.PlayerCoords.alphaWrites
end
local function EqualTextAlpha(expected, message)
    Equal(TimeManagerClockButton.alpha, expected, message .. " (clock)")
    Equal(MinimapCluster.MinimapContainer.PlayerCoords.alpha, expected, message .. " (coordinates)")
end

Tick(0.125)
Equal(GameTimeFrame.alpha, 0.25, "Buttons must retain their fade speed")
EqualTextAlpha(0.25, "Clock and coordinates must share the button fade speed")
Tick()
Equal(MinimapCluster.Tracking.alpha, 0, "Idle tracking must disappear")
Equal(GameTimeFrame.alpha, 0, "Idle calendar must disappear")
Equal(AddonCompartmentFrame.alpha, 0, "Idle addon menu must disappear")
EqualTextAlpha(0, "Idle clock and coordinates must disappear")
local writes = Writes()
for _ = 1, 600 do Tick(1 / 60) end
Equal(Writes(), writes, "Settled fades must not write unchanged alpha")

GameTimeCalendarInvitesTexture.shown = true
Tick()
Equal(GameTimeFrame.alpha, 1, "New calendar invites must reveal the calendar while idle")
Equal(MinimapCluster.Tracking.alpha, 0, "Invites must not reveal other buttons")
EqualTextAlpha(0, "Calendar invites must not reveal clock or coordinates")
writes = Writes()
Tick()
Equal(Writes(), writes, "Pending invites must not cause repeated alpha writes")
MinimapCluster.MinimapContainer.hovered = true
Tick(0.125)
Equal(MinimapCluster.Tracking.alpha, 0.75, "Hover must fade buttons in immediately")
EqualTextAlpha(0.75, "Hover must fade clock and coordinates in with the buttons")
Equal(GameTimeFrame.alpha, 1, "Invites must remain visible during a fade")
GameTimeCalendarInvitesTexture.shown = false
Tick(0)
Equal(GameTimeFrame.alpha, 0.75, "Cleared invites must rejoin the current fade")
Tick()
Equal(AddonCompartmentFrame.alpha, 1, "Hover must fully reveal buttons")
EqualTextAlpha(1, "Hover must fully reveal clock and coordinates")
MinimapCluster.MinimapContainer.hovered = false
Tick()

for _, owner in ipairs({ MinimapCluster.Tracking.Button, AddonCompartmentFrame }) do
    owner.menuOpen = true
    Tick()
    Equal(GameTimeFrame.alpha, 1, "Open dropdowns must reveal buttons")
    owner.menuOpen = false
    Tick()
end
for _, button in ipairs({
    MinimapCluster.Tracking, GameTimeFrame, AddonCompartmentFrame,
    TimeManagerClockButton, MinimapCluster.MinimapContainer.PlayerCoords,
}) do
    button.hovered = true
    Tick()
    Equal(GameTimeFrame.alpha, 1, "Each button must retain hover detection")
    button.hovered = false
    Tick()
end
editMode = true
Tick()
Equal(GameTimeFrame.alpha, 1, "Edit Mode must reveal buttons")
EqualTextAlpha(1, "Edit Mode must reveal clock and coordinates")
editMode = false
Tick()

TimeManagerClockButton.shown = false
MinimapCluster.MinimapContainer.PlayerCoords.shown = false
MinimapCluster.MinimapContainer.hovered = true
Tick()
assert(not TimeManagerClockButton:IsShown() and not MinimapCluster.MinimapContainer.PlayerCoords:IsShown(),
    "Hover fading must not enable a clock or coordinates disabled by native settings")
MinimapCluster.MinimapContainer.hovered = false
Tick()
TimeManagerClockButton.shown = true
MinimapCluster.MinimapContainer.PlayerCoords.shown = true
Tick(0)
EqualTextAlpha(0, "Natively re-enabled text must remain faded while idle")

TimeManagerClockButton = nil
MinimapCluster.MinimapContainer.PlayerCoords = nil
Tick()
TimeManagerClockButton = Widget()
MinimapCluster.MinimapContainer.PlayerCoords = Widget()
Tick(0)
EqualTextAlpha(0, "Late-loaded clock and coordinates must join a settled fade")

AddonCompartmentFrame = nil
Tick()
AddonCompartmentFrame = Widget()
Tick()
Equal(AddonCompartmentFrame.alpha, 0, "Late-loaded buttons must join a settled fade")
AddonCompartmentFrame:SetAlpha(1)
Tick()
Equal(AddonCompartmentFrame.alpha, 0, "Native alpha changes must be corrected")

ErzbaroneUISettings.fadeMinimapButtons = false
ErzbaroneUI.Minimap:Update()
Equal(fader.OnUpdate, nil, "Disabling must stop fade updates")
Equal(GameTimeFrame.alpha, 1, "Disabling must restore calendar visibility")
Equal(AddonCompartmentFrame.alpha, 1, "Disabling must restore addon-menu visibility")
EqualTextAlpha(1, "Disabling mouseover fading must restore clock and coordinate alpha")
ErzbaroneUISettings.fadeMinimapButtons = true
ErzbaroneUI.Minimap:Update()
Tick()
Equal(GameTimeFrame.alpha, 0, "Re-enabling must restart fading")
EqualTextAlpha(0, "Re-enabling must restart clock and coordinate fading")

print("minimap_test.lua: all assertions passed")
