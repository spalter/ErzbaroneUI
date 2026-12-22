if not ErzbaroneUI then
    ErzbaroneUI = {}
end

ErzbaroneUI.BarFade = {}

-- The vertical bars on the right side of the screen ("Action Bar 4" and "Action Bar 5").
local BAR_NAMES = { "MultiBarRight", "MultiBarLeft" }

local FADE_SPEED = 6 -- alpha per second
local HIDDEN_ALPHA = 0
local MAIN_HOVER_MARGIN = 8

local updater = CreateFrame("Frame")
local currentAlpha = 1
local backgrounds = {}
local originalSlotArt = {}
local hookedButtons = {}
local warnedSlotArt = {}
local readySlotArt = {}
local mainTargets
local mainRegions
local mainOriginalAlpha = {}
local currentMainAlpha = 1
local wasOnTaxi

--- Keeps textured slots visible after native artwork updates while mouseover fading is enabled.
local function ApplySlotArt(button)
    if ErzbaroneUISettings.fadeRightBars and originalSlotArt[button] then
        button.SlotArt:Show()
        button.SlotBackground:Hide()
    end
end

--- Saves native slot visibility and hooks ready buttons, retrying artwork that loads later.
local function UpdateSlotArt(bar)
    local ready = bar.actionButtons and #bar.actionButtons > 0
    for _, button in ipairs(bar.actionButtons or {}) do
        if not button.SlotArt or not button.SlotBackground then
            ready = false
        elseif not originalSlotArt[button] then
            originalSlotArt[button] = {
                artShown = button.SlotArt:IsShown(),
                backgroundShown = button.SlotBackground:IsShown(),
            }
            if not hookedButtons[button] then
                hookedButtons[button] = true
                hooksecurefunc(button, "UpdateButtonArt", ApplySlotArt)
            end
            ApplySlotArt(button)
        end
    end
    if not ready and not warnedSlotArt[bar] then
        warnedSlotArt[bar] = true
        print("ErzbaroneUI: Vertical action-button slot artwork is not ready. It will be retried on the next fade update.")
    end
    readySlotArt[bar] = ready and { buttons = bar.actionButtons, count = #bar.actionButtons } or nil
end

--- Reuses the main-bar backdrop as a child texture so it inherits the vertical bar's fade.
local function UpdateBackground(bar, enabled)
    local background = backgrounds[bar]
    if enabled and not background then
        background = bar:CreateTexture(nil, "BACKGROUND", nil, -3)
        background.ignoreInLayout = true
        background:SetAtlas("UI-HUD-ActionBar-Frame")
        background:SetPoint("TOPLEFT", bar, "TOPLEFT", -6, 6)
        background:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 4, -5)
        backgrounds[bar] = background
        bar:SetAlpha(currentAlpha)
    end
    if background then
        background:SetShown(enabled)
    end
end

--- Prepares late-loaded bars and checks visible bars without building a temporary list.
local function UpdateBars()
    local shown, hovered = false, false
    for _, name in ipairs(BAR_NAMES) do
        local bar = _G[name]
        if bar then
            local ready = readySlotArt[bar]
            if not ready or ready.buttons ~= bar.actionButtons or ready.count ~= #bar.actionButtons then
                UpdateSlotArt(bar)
            end
            if not backgrounds[bar] then
                UpdateBackground(bar, true)
            end
            if bar:IsShown() then
                shown = true
                hovered = hovered or bar:IsMouseOver()
            end
        end
    end
    return shown, hovered
end

--- Sets the alpha of both right-side action bars.
local function SetBarsAlpha(alpha)
    for _, name in ipairs(BAR_NAMES) do
        local bar = _G[name]
        if bar then
            bar:SetAlpha(alpha)
        end
    end
end

--- The bars stay visible while hovered, while placing an action on them or while Edit Mode is open.
local function ShouldShow(hovered)
    if EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive() then
        return true
    end
    if GetCursorInfo() then
        return true
    end
    if SpellFlyout and SpellFlyout:IsShown() and SpellFlyout:IsMouseOver() then
        return true
    end
    return hovered
end

--- Fades the right-side bars toward their hover-dependent target alpha.
local function UpdateRightBars(elapsed)
    local shown, hovered = UpdateBars()
    if not shown then
        return
    end

    local target = ShouldShow(hovered) and 1 or HIDDEN_ALPHA
    if currentAlpha == target then
        return
    end

    if currentAlpha < target then
        currentAlpha = math.min(target, currentAlpha + FADE_SPEED * elapsed)
    else
        currentAlpha = math.max(target, currentAlpha - FADE_SPEED * elapsed)
    end
    SetBarsAlpha(currentAlpha)
end

--- Tests one padded rectangle around the visible compact block, even at zero alpha.
local function IsMainGroupHovered(onTaxi)
    local left, bottom, right, top
    for _, region in ipairs(mainRegions) do
        if region:IsVisible() and (region ~= MainMenuBarVehicleLeaveButton or onTaxi) then
            local x1, y1, x2, y2 = region:GetLeft(), region:GetBottom(), region:GetRight(), region:GetTop()
            if x1 and y1 and x2 and y2 then
                local scale = region:GetEffectiveScale()
                left = math.min(left or x1 * scale, x1 * scale)
                bottom = math.min(bottom or y1 * scale, y1 * scale)
                right = math.max(right or x2 * scale, x2 * scale)
                top = math.max(top or y2 * scale, y2 * scale)
            end
        end
    end
    if not left then
        return false, false
    end
    local x, y = GetCursorPosition()
    local margin = MAIN_HOVER_MARGIN * UIParent:GetEffectiveScale()
    return true, x >= left - margin and x <= right + margin
        and y >= bottom - margin and y <= top + margin
end

local function SetMainBarsAlpha(onTaxi)
    for _, frame in ipairs(mainTargets) do
        local alpha = mainOriginalAlpha[frame]
        -- The same button exits vehicles; only its taxi landing function joins the fade.
        if frame ~= MainMenuBarVehicleLeaveButton or onTaxi then
            alpha = alpha * currentMainAlpha
        end
        frame:SetAlpha(alpha)
    end
end

--- Updates independently hovered groups without changing protected layout or visibility.
local function OnUpdate(_, elapsed)
    if ErzbaroneUISettings.fadeRightBars then
        UpdateRightBars(elapsed)
    end
    if mainTargets then
        local onTaxi = UnitOnTaxi("player")
        local shown, hovered = IsMainGroupHovered(onTaxi)
        if not shown then
            return
        end
        local target = ShouldShow(hovered) and 1 or HIDDEN_ALPHA
        local changed = currentMainAlpha ~= target
        if changed then
            if currentMainAlpha < target then
                currentMainAlpha = math.min(target, currentMainAlpha + FADE_SPEED * elapsed)
            else
                currentMainAlpha = math.max(target, currentMainAlpha - FADE_SPEED * elapsed)
            end
        end
        if changed or onTaxi ~= wasOnTaxi then SetMainBarsAlpha(onTaxi) end
        wasOnTaxi = onTaxi
    end
end

local function UpdateUpdater()
    updater:SetScript("OnUpdate", (ErzbaroneUISettings.fadeRightBars or mainTargets) and OnUpdate or nil)
end

--- Synchronizes compact-layout targets without restarting an existing fade on relayout.
function ErzbaroneUI.BarFade:UpdateMainBars()
    local targets, regions
    if ErzbaroneUISettings.zenMode and ErzbaroneUISettings.compactMainBar then
        targets, regions = ErzbaroneUI.ActionLayout:GetFadeTargets()
    end
    if targets ~= mainTargets then
        for frame, alpha in pairs(mainOriginalAlpha) do
            frame:SetAlpha(alpha)
        end
        mainOriginalAlpha = {}
        mainTargets, mainRegions = targets, regions
        currentMainAlpha = 1
        wasOnTaxi = nil
        for _, frame in ipairs(mainTargets or {}) do
            mainOriginalAlpha[frame] = frame:GetAlpha()
        end
    end
    UpdateUpdater()
end

function ErzbaroneUI.BarFade:UpdateZenMode()
    self:UpdateMainBars()
    ErzbaroneUI.Objectives:UpdateFade()
    local checkbox = _G.ErzbaroneUISetting_zenMode
    if checkbox then checkbox:Refresh() end
end

--- Enables or disables the mouseover fade based on the current setting.
function ErzbaroneUI.BarFade:Update()
    currentAlpha = 1
    if not ErzbaroneUISettings.fadeRightBars then
        for button, state in pairs(originalSlotArt) do
            button.SlotArt:SetShown(state.artShown)
            button.SlotBackground:SetShown(state.backgroundShown)
        end
        originalSlotArt = {}
        readySlotArt = {}
    end
    for _, name in ipairs(BAR_NAMES) do
        local bar = _G[name]
        if bar then
            UpdateBackground(bar, ErzbaroneUISettings.fadeRightBars)
            if ErzbaroneUISettings.fadeRightBars then
                UpdateSlotArt(bar)
            end
        end
    end
    SetBarsAlpha(1)
    self:UpdateZenMode()
end

--- Adds the player-menu shortcut once and applies the current action-bar fade settings.
function ErzbaroneUI.BarFade:Initialize()
    if not self.Initialized then
        self.Initialized = true
        Menu.ModifyMenu("MENU_UNIT_SELF", function(_, rootDescription)
            if not ErzbaroneUISettings.compactMainBar and not ErzbaroneUISettings.minimalistObjectives then return end
            rootDescription:CreateDivider()
            rootDescription:CreateCheckbox("ErzbaroneUI: Zen Mode", function()
                return ErzbaroneUISettings.zenMode == true
            end, function()
                ErzbaroneUISettings.zenMode = not ErzbaroneUISettings.zenMode
                self:UpdateZenMode()
            end)
        end)
    end
    self:Update()
end
