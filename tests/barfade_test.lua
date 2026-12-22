local root = (... or ".") .. "\\"

local function Equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function Bar()
    local bar = { shown = true, alpha = 1, textures = {}, actionButtons = {} }
    local function Artwork(shown)
        local art = { shown = shown }
        function art:IsShown() return self.shown end
        function art:SetShown(value) self.shown = value end
        function art:Show() self:SetShown(true) end
        function art:Hide() self:SetShown(false) end
        return art
    end
    for index = 1, 12 do
        local button = { SlotArt = Artwork(false), SlotBackground = Artwork(true) }
        function button:UpdateButtonArt()
            self.SlotArt:Hide()
            self.SlotBackground:Show()
        end
        bar.actionButtons[index] = button
    end
    function bar:IsShown() return self.shown end
    function bar:IsMouseOver() return self.hovered end
    function bar:SetAlpha(alpha) self.alpha = alpha end
    function bar:CreateTexture(name, layer, template, sublevel)
        local texture = { parent = self, layer = layer, sublevel = sublevel, points = {} }
        function texture:SetAtlas(atlas) self.atlas = atlas end
        function texture:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function texture:SetShown(shown) self.shown = shown end
        function texture:IsVisible() return self.shown and self.parent:IsShown() end
        function texture:GetEffectiveAlpha() return self.parent.alpha end
        self.textures[#self.textures + 1] = texture
        return texture
    end
    return bar
end

function hooksecurefunc(frame, method, callback)
    local original = frame[method]
    frame[method] = function(...)
        original(...)
        callback(...)
    end
end

local updater
function CreateFrame()
    updater = {}
    function updater:SetScript(script, callback) self[script] = callback end
    return updater
end

local cursor, editMode
local onTaxi = false
function UnitOnTaxi(unit)
    Equal(unit, "player", "Landing-button fading must check the player's flight state")
    return onTaxi
end
function GetCursorInfo() return cursor end
EditModeManagerFrame = { IsEditModeActive = function() return editMode end }
MultiBarRight, MultiBarLeft = Bar(), Bar()
ErzbaroneUISettings = { fadeRightBars = false }
ErzbaroneUI = {}
local trackerFadeStates = {}
ErzbaroneUI.Objectives = {
    UpdateFade = function()
        trackerFadeStates[#trackerFadeStates + 1] = ErzbaroneUISettings.zenMode == true
    end,
}
local menuModifier, menuRegistrations = nil, 0
Menu = {
    ModifyMenu = function(tag, callback)
        Equal(tag, "MENU_UNIT_SELF", "The shortcut must only extend the player's own menu")
        menuModifier = callback
        menuRegistrations = menuRegistrations + 1
    end,
}
dofile(root .. "modules\\barfade.lua")

ErzbaroneUI.BarFade:Initialize()
Equal(#MultiBarRight.textures, 0, "Disabled option must not create a backdrop")
Equal(#MultiBarLeft.textures, 0, "Disabled option must not create a second backdrop")

ErzbaroneUISettings.fadeRightBars = true
ErzbaroneUI.BarFade:Update()
for _, bar in ipairs({ MultiBarRight, MultiBarLeft }) do
    for _, button in ipairs(bar.actionButtons) do
        Equal(button.SlotArt:IsShown(), true, "All vertical buttons must use textured slot art")
        Equal(button.SlotBackground:IsShown(), false, "Native flat slot backgrounds must be hidden")
        button:UpdateButtonArt()
        Equal(button.SlotArt:IsShown(), true, "Native artwork updates must preserve textured slots")
        Equal(button.SlotBackground:IsShown(), false, "Native artwork updates must not restore flat backgrounds")
    end
    Equal(#bar.textures, 1, "Each vertical bar needs one backdrop")
    local texture = bar.textures[1]
    Equal(texture.atlas, "UI-HUD-ActionBar-Frame", "Backdrop must match the main bar")
    Equal(texture.layer, "BACKGROUND", "Backdrop must draw behind buttons")
    Equal(texture.sublevel, -3, "Backdrop must use the main bar's draw order")
    Equal(texture.points[1][2], bar, "Backdrop must follow the native bar")
    Equal(texture.points[1][1], "TOPLEFT", "Backdrop must cover the top edge")
    Equal(texture.points[1][4], -6, "Backdrop must include the left border")
    Equal(texture.points[1][5], 6, "Backdrop must include the top border")
    Equal(texture.points[2][1], "BOTTOMRIGHT", "Backdrop must cover the bottom edge")
    Equal(texture.points[2][4], 4, "Backdrop must include the right border")
    Equal(texture.points[2][5], -5, "Backdrop must include the bottom border")
end

updater:OnUpdate(0.125)
Equal(MultiBarRight.alpha, 0.25, "Buttons must fade out gradually")
Equal(MultiBarRight.textures[1]:GetEffectiveAlpha(), 0.25, "Backdrop must fade with buttons")
updater:OnUpdate(1)
Equal(MultiBarLeft.textures[1]:GetEffectiveAlpha(), 0, "Backdrop must disappear when idle")
local artworkScans = 0
local nativeIpairs = ipairs
ipairs = function(list)
    if list == MultiBarRight.actionButtons or list == MultiBarLeft.actionButtons then
        artworkScans = artworkScans + 1
    end
    return nativeIpairs(list)
end
for _ = 1, 600 do
    updater:OnUpdate(1 / 60)
end
ipairs = nativeIpairs
Equal(artworkScans, 0, "Ready bars must not rescan button artwork during idle fade updates")
MultiBarLeft.hovered = true
updater:OnUpdate(1)
Equal(MultiBarRight.textures[1]:GetEffectiveAlpha(), 1, "Hover must reveal both backdrops")
MultiBarLeft.hovered = false
editMode = true
updater:OnUpdate(1)
Equal(MultiBarLeft.alpha, 1, "Edit Mode must keep the decorated bars visible")
editMode = false
cursor = "spell"
updater:OnUpdate(1)
Equal(MultiBarRight.alpha, 1, "Placing actions must keep the decorated bars visible")
cursor = nil

MultiBarLeft.shown = false
Equal(MultiBarLeft.textures[1]:IsVisible(), false, "Backdrop must not reveal a disabled native bar")
updater:OnUpdate(1)
ErzbaroneUI.BarFade:Update()
Equal(MultiBarRight.alpha, 1, "Refreshing the enabled option must synchronize fade alpha")
Equal(#MultiBarRight.textures, 1, "Refreshing must reuse the existing backdrop")

ErzbaroneUISettings.fadeRightBars = false
ErzbaroneUI.BarFade:Update()
Equal(updater.OnUpdate, nil, "Disabling must stop fading")
for _, bar in ipairs({ MultiBarRight, MultiBarLeft }) do
    for _, button in ipairs(bar.actionButtons) do
        Equal(button.SlotArt:IsShown(), false, "Disabling must restore native slot artwork")
        Equal(button.SlotBackground:IsShown(), true, "Disabling must restore native slot backgrounds")
        button:UpdateButtonArt()
        Equal(button.SlotArt:IsShown(), false, "Disabled hooks must not reapply textured slots")
    end
    Equal(bar.textures[1].shown, false, "Disabling must hide custom art on all bars")
    Equal(bar.alpha, 1, "Disabling must restore button alpha")
end
Equal(MultiBarLeft.shown, false, "Disabling must preserve native visibility")

MultiBarLeft = nil
ErzbaroneUISettings.fadeRightBars = true
ErzbaroneUI.BarFade:Update()
updater:OnUpdate(1)
MultiBarLeft = Bar()
updater:OnUpdate(1)
Equal(#MultiBarLeft.textures, 1, "Bars loaded later must receive a backdrop")
Equal(MultiBarLeft.actionButtons[12].SlotArt:IsShown(), true, "Late bars must receive textured slots")
Equal(MultiBarLeft.textures[1]:GetEffectiveAlpha(), 0, "Late backdrops must join the fade")
updater:OnUpdate(1)
Equal(#MultiBarLeft.textures, 1, "Fade updates must not duplicate backdrops")

ErzbaroneUISettings.fadeRightBars = false
ErzbaroneUI.BarFade:Update()
MultiBarLeft = Bar()
local delayedButton = MultiBarLeft.actionButtons[12]
local delayedArt = delayedButton.SlotArt
delayedButton.SlotArt = nil
ErzbaroneUISettings.fadeRightBars = true
ErzbaroneUI.BarFade:Update()
updater:OnUpdate(1)
Equal(MultiBarLeft.actionButtons[1].SlotArt:IsShown(), true, "Ready artwork must apply before all slots load")
delayedButton.SlotArt = delayedArt
updater:OnUpdate(1)
Equal(delayedArt:IsShown(), true, "Missing slot artwork must be retried after it loads")
delayedButton:UpdateButtonArt()
Equal(delayedArt:IsShown(), true, "Late artwork must retain the native update hook")

local delayedButtons = MultiBarLeft.actionButtons
MultiBarLeft.actionButtons = {}
updater:OnUpdate(1)
MultiBarLeft.actionButtons = { Bar().actionButtons[1] }
updater:OnUpdate(1)
Equal(MultiBarLeft.actionButtons[1].SlotArt:IsShown(), true, "Replaced button lists must receive artwork")
MultiBarLeft.actionButtons[2] = Bar().actionButtons[1]
updater:OnUpdate(1)
Equal(MultiBarLeft.actionButtons[2].SlotArt:IsShown(), true, "New buttons must receive artwork when a list grows")
MultiBarLeft.actionButtons = delayedButtons
updater:OnUpdate(1)

local lateButton = MultiBarLeft.actionButtons[1]
ErzbaroneUISettings.fadeRightBars = false
ErzbaroneUI.BarFade:Update()
lateButton.SlotArt:Show()
lateButton.SlotBackground:Hide()
ErzbaroneUISettings.fadeRightBars = true
ErzbaroneUI.BarFade:Update()
ErzbaroneUISettings.fadeRightBars = false
ErzbaroneUI.BarFade:Update()
Equal(lateButton.SlotArt:IsShown(), true, "Re-enabling must capture the current native art state")
Equal(lateButton.SlotBackground:IsShown(), false, "Restoration must preserve pre-existing native art")

ErzbaroneUISettings.fadeRightBars = false
ErzbaroneUI.BarFade:Update()
local mouseX, mouseY = 1000, 1000
UIParent = { GetEffectiveScale = function() return 1 end }
function GetCursorPosition() return mouseX, mouseY end
local function Region(left, bottom, right, top, parent)
    local region = { alpha = 1, shown = true, scale = 1, parent = parent,
        left = left, bottom = bottom, right = right, top = top }
    function region:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function region:GetAlpha() return self.alpha end
    function region:SetAlpha(alpha) self.alpha = alpha end
    function region:GetEffectiveAlpha() return self.alpha * (self.parent and self.parent:GetEffectiveAlpha() or 1) end
    function region:GetEffectiveScale() return self.scale end
    function region:GetLeft() return self.left end
    function region:GetBottom() return self.bottom end
    function region:GetRight() return self.right end
    function region:GetTop() return self.top end
    return region
end
local nativeMain = Region(0, 0, 0, 0)
local main = Region(100, 10, 200, 30, nativeMain)
local upper = Region(100, 80, 200, 100)
local side = Region(220, 10, 300, 100)
local trackingManager = Region(0, 0, 500, 500)
local xp = Region(100, 40, 300, 45, trackingManager)
local rep = Region(100, 50, 300, 55, trackingManager)
local leftCap = Region(80, 0, 100, 60, nativeMain)
local rightCap = Region(300, 0, 320, 60, nativeMain)
local page = Region(75, 10, 95, 30, main)
local landing = Region(120, 125, 155, 155)
landing.alpha, landing.shown = 0.8, false
MainMenuBarVehicleLeaveButton = landing
local targets = { main, upper, side, trackingManager, leftCap, rightCap, landing }
local regions = { main, upper, side, xp, rep, leftCap, rightCap, page, landing }
local applied = false
ErzbaroneUI.ActionLayout = {
    GetFadeTargets = function()
        if applied then return targets, regions end
    end,
}
ErzbaroneUISettings.zenMode = true
ErzbaroneUI.BarFade:UpdateMainBars()
Equal(updater.OnUpdate, nil, "Bottom fade must require Improved Layout")
ErzbaroneUISettings.compactMainBar = true
ErzbaroneUI.BarFade:UpdateMainBars()
Equal(updater.OnUpdate, nil, "Bottom fade must wait for an applied layout")
applied = true
trackingManager.alpha = 0.6
ErzbaroneUI.BarFade:UpdateMainBars()
updater:OnUpdate(0.125)
Equal(main.alpha, 0.25, "Bottom group must fade gradually")
Equal(page:GetEffectiveAlpha(), 0.25, "Page number must inherit exactly one fade")
Equal(nativeMain.alpha, 1, "Native main bar must not fade unrelated children")
Equal(rep:GetEffectiveAlpha(), 0.15, "Fade must preserve each target's relative alpha")
ErzbaroneUI.BarFade:UpdateMainBars()
Equal(main.alpha, 0.25, "Ordinary relayout must not restart the fade")
updater:OnUpdate(1)
for _, frame in ipairs(targets) do
    if frame ~= landing then
        Equal(frame.alpha, 0, "Entire bottom group must disappear together")
    end
end
Equal(landing.alpha, 0.8, "Ordinary vehicle-exit controls must not fade")

onTaxi = true
updater:OnUpdate(0)
Equal(landing.alpha, 0, "A flight starting during a settled fade must hide the landing button immediately")
Equal(landing.shown, false, "Fading must not show a landing button that Blizzard has not enabled")
landing.shown = true
updater:OnUpdate(0)
Equal(landing.alpha, 0, "A late-shown landing button must inherit the already-hidden alpha")
mouseX, mouseY = 135, 140
updater:OnUpdate(0.125)
Equal(main.alpha, 0.75, "The landing button must extend the shared hover area during flight")
Equal(landing.alpha, 0.8 * 0.75, "The landing button must share the group's gradual fade")
updater:OnUpdate(1)
Equal(landing.alpha, 0.8, "Hover must preserve the landing button's original alpha")
mouseX, mouseY = 1000, 1000
updater:OnUpdate(1)
Equal(landing.alpha, 0, "Leaving the hover area must hide the landing button again")
onTaxi = false
updater:OnUpdate(0)
Equal(landing.alpha, 0.8, "Ending a flight must restore vehicle-exit alpha without restarting the group fade")
mouseX, mouseY = 135, 140
updater:OnUpdate(1)
Equal(main.alpha, 0, "Vehicle-exit controls must not enlarge the hover area outside flight")
landing.shown = false

mouseX, mouseY = 210, 70
updater:OnUpdate(0.125)
Equal(main.alpha, 0.75, "Hovering gaps must reveal the transparent bottom group gradually")
updater:OnUpdate(1)
Equal(rep:GetEffectiveAlpha(), 0.6, "Reveal must retain the original alpha")
mouseX, mouseY = 79, 50
updater:OnUpdate(1)
Equal(main.alpha, 1, "Gryphon area must reveal all bottom bars")
mouseX, mouseY = 67, 30
updater:OnUpdate(1)
Equal(main.alpha, 1, "Hover margin must include the page number's outer edge")
mouseX = 66.9
updater:OnUpdate(1)
Equal(main.alpha, 0, "Cursor outside the margin must not reveal bars")

-- Cursor positions are physical pixels; bounds include each region's own effective scale.
for _, region in ipairs(regions) do region.scale = 0.5 end
UIParent.GetEffectiveScale = function() return 0.8 end
mouseX, mouseY = 166.4, 25
updater:OnUpdate(1)
Equal(main.alpha, 1, "Scaled bounds must use the UI-scaled hover margin")
mouseX = 166.5
updater:OnUpdate(1)
Equal(main.alpha, 0, "Scaled hover must not extend past its margin")
for _, region in ipairs(regions) do region.scale = 1 end
UIParent.GetEffectiveScale = function() return 1 end

upper.shown, side.shown, xp.shown, rep.shown, leftCap.shown, rightCap.shown = false, false, false, false, false, false
mouseX, mouseY = 280, 70
updater:OnUpdate(1)
Equal(main.alpha, 0, "Hidden rows and artwork must not enlarge the hover rectangle")
Equal(side.shown, false, "Fading must never show a disabled row")
nativeMain.shown = false
mouseX, mouseY = 150, 20
updater:OnUpdate(1)
Equal(main.alpha, 0, "Hidden native ancestors must not create a hover area")
nativeMain.shown = true
for _, frame in ipairs(targets) do frame.shown = true end
xp.shown, rep.shown = true, true
mouseX, mouseY = 1000, 1000
editMode = true
updater:OnUpdate(1)
Equal(main.alpha, 1, "Edit Mode must reveal the bottom group")
editMode = false
updater:OnUpdate(1)
cursor = "spell"
updater:OnUpdate(1)
Equal(main.alpha, 1, "Dragging actions must reveal the bottom group")
cursor = nil
SpellFlyout = { IsShown = function() return true end, IsMouseOver = function() return true end }
updater:OnUpdate(1)
Equal(main.alpha, 1, "Hovered flyouts must keep the group visible")
SpellFlyout = nil

ErzbaroneUISettings.fadeRightBars = true
MultiBarLeft.hovered, MultiBarRight.hovered = false, false
ErzbaroneUI.BarFade:Update()
mouseX, mouseY = 210, 70
updater:OnUpdate(1)
Equal(main.alpha, 1, "Bottom hover must reveal the bottom group")
Equal(MultiBarRight.alpha, 0, "Bottom hover must not reveal the right bars")
mouseX, mouseY = 1000, 1000
MultiBarRight.hovered = true
updater:OnUpdate(1)
Equal(MultiBarRight.alpha, 1, "Right hover must reveal the right bars")
Equal(main.alpha, 0, "Right hover must not reveal the bottom group")
ErzbaroneUISettings.fadeRightBars = false
ErzbaroneUI.BarFade:Update()
assert(updater.OnUpdate, "Bottom fading must continue with right fading disabled")
onTaxi, landing.shown = true, true
updater:OnUpdate(1)
Equal(landing.alpha, 0, "An active flight must use the current hidden group alpha")
ErzbaroneUISettings.zenMode = false
ErzbaroneUI.BarFade:UpdateMainBars()
Equal(main.alpha, 1, "Disabling must restore original bottom alpha")
Equal(trackingManager.alpha, 0.6, "Disabling must restore non-default alpha")
Equal(landing.alpha, 0.8, "Disabling Zen Mode mid-flight must restore the landing button")
onTaxi, landing.shown = false, false
Equal(updater.OnUpdate, nil, "Both disabled fades must stop the updater")
ErzbaroneUISettings.zenMode = true
ErzbaroneUI.BarFade:UpdateMainBars()
updater:OnUpdate(1)
applied = false
ErzbaroneUI.BarFade:UpdateMainBars()
Equal(main.alpha, 1, "Restoring native layout must restore alpha")
Equal(trackingManager.alpha, 0.6, "Layout restoration must preserve pre-fade alpha")
Equal(updater.OnUpdate, nil, "Inactive layout must stop the bottom updater")

ErzbaroneUI.BarFade:Initialize()
Equal(menuRegistrations, 1, "Repeated initialization must not duplicate player-menu entries")
local function BuildPlayerMenu()
    local description = { entries = {}, dividers = 0 }
    function description:CreateDivider() self.dividers = self.dividers + 1 end
    function description:CreateCheckbox(label, isSelected, responder)
        self.entries[#self.entries + 1] = { label = label, isSelected = isSelected, responder = responder }
    end
    menuModifier(nil, description)
    return description
end
ErzbaroneUISettings.compactMainBar = false
local menu = BuildPlayerMenu()
Equal(#menu.entries, 0, "The shortcut must not clutter the menu when Improved Layout is disabled")
Equal(menu.dividers, 0, "An unavailable shortcut must not leave an empty divider")
ErzbaroneUISettings.minimalistObjectives = true
Equal(#BuildPlayerMenu().entries, 1, "The custom tracker alone must make Zen Mode available")
ErzbaroneUISettings.minimalistObjectives = false
ErzbaroneUISettings.compactMainBar = true
ErzbaroneUISettings.zenMode = false
applied = true
menu = BuildPlayerMenu()
Equal(#menu.entries, 1, "Improved Layout must add one autohide checkbox")
local shortcut = menu.entries[1]
Equal(shortcut.isSelected(), false, "The menu must reflect the saved autohide setting")
local trackerUpdates = #trackerFadeStates
shortcut.responder()
Equal(ErzbaroneUISettings.zenMode, true, "The shortcut must save the same preference as Settings")
Equal(#trackerFadeStates, trackerUpdates + 1, "The same switch must also update tracker fading")
Equal(trackerFadeStates[#trackerFadeStates], true, "Enabling Zen Mode must enable tracker fading")
Equal(ErzbaroneUISettings.minimalistObjectives, false, "Zen Mode must not enable the custom tracker itself")
Equal(shortcut.isSelected(), true, "The menu check state must follow changes immediately")
updater:OnUpdate(1)
Equal(main.alpha, 0, "Enabling through the player menu must start bottom-bar autohide")
Equal(MultiBarRight.alpha, 1, "The shortcut must not enable right-side fading")
Equal(ErzbaroneUISettings.fadeRightBars, false, "Right-side fade preference must stay independent")

local refreshes = 0
ErzbaroneUISetting_zenMode = {
    Refresh = function(self)
        self.checked = ErzbaroneUISettings.zenMode
        refreshes = refreshes + 1
    end,
}
local combat = true
function InCombatLockdown() return combat end
shortcut.responder()
Equal(ErzbaroneUISettings.zenMode, false, "The shortcut must disable autohide during combat")
Equal(trackerFadeStates[#trackerFadeStates], false, "Disabling Zen Mode must also disable tracker fading")
Equal(main.alpha, 1, "Disabling from the menu must restore bottom bars immediately")
Equal(trackingManager.alpha, 0.6, "The shortcut must preserve non-default original alpha")
Equal(ErzbaroneUISetting_zenMode.checked, false, "An existing Settings checkbox must stay synchronized")
Equal(refreshes, 1, "The shortcut must refresh the existing Settings control")
Equal(updater.OnUpdate, nil, "Disabling the only fade through the menu must stop its updater")
shortcut = BuildPlayerMenu().entries[1]
Equal(shortcut.isSelected(), false, "Reopening the menu must show the current preference")
shortcut.responder()
Equal(ErzbaroneUISetting_zenMode.checked, true, "Menu activation must also synchronize Settings")
updater:OnUpdate(1)
Equal(main.alpha, 0, "The shortcut must also enable autohide during combat")
shortcut.responder()
combat = false

ErzbaroneUISettings.compactMainBar = false
ErzbaroneUISettings.minimalistObjectives = true
shortcut = BuildPlayerMenu().entries[1]
shortcut.responder()
Equal(ErzbaroneUISettings.compactMainBar, false, "Tracker-only Zen Mode must not enable Improved Layout")
Equal(trackerFadeStates[#trackerFadeStates], true, "Tracker-only Zen Mode must still update tracker fading")
Equal(updater.OnUpdate, nil, "Tracker-only Zen Mode must not start action-bar fading")
shortcut.responder()

print("barfade tests passed")
