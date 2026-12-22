ErzbaroneUI = ErzbaroneUI or {}
ErzbaroneUI.Objectives = {}

local TITLE_COLOR = { 197 / 255, 192 / 255, 184 / 255 }
local OBJECTIVE_COLOR = { 169 / 255, 166 / 255, 159 / 255 }
local HOVER_TITLE_COLOR = { 229 / 255, 224 / 255, 216 / 255 }
local HOVER_OBJECTIVE_COLOR = { 205 / 255, 201 / 255, 192 / 255 }
local FADE_SPEED = 6
local entries = {}
local suppressed = {}
local visibilityControls = {}
local active = false
local eventFrame, tracker, contents
local hookedManager

local function PlainText(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", ""))
end

local function Highlight(entry, hovered)
    entry.title:SetTextColor(unpack(hovered and HOVER_TITLE_COLOR or TITLE_COLOR))
    for _, line in ipairs(entry.lines) do
        line:SetTextColor(unpack(hovered and HOVER_OBJECTIVE_COLOR or OBJECTIVE_COLOR))
    end
end

local function HandleQuestClick(entry, mouseButton)
    if mouseButton ~= "LeftButton" or not entry.questID then
        return
    end
    if IsShiftKeyDown() then
        if not QuestUtil.CanRemoveQuestWatch() then
            print("ErzbaroneUI: Quest tracking cannot be changed right now.")
        elseif not C_QuestLog.RemoveQuestWatch(entry.questID) then
            print("ErzbaroneUI: The quest could not be untracked.")
        end
    else
        if not QuestMapFrame_OpenToQuestDetails or not WorldMapFrame or not WorldMapFrame.QuestLog
            or C_GameRules.IsGameRuleActive(Enum.GameRule.WorldMapDisabled) then
            print("ErzbaroneUI: The world map quest log is unavailable.")
            return
        end
        QuestMapFrame_OpenToQuestDetails(entry.questID)
        if not WorldMapFrame:IsShown() or not WorldMapFrame.QuestLog:IsShown() then
            print("ErzbaroneUI: The world map quest log could not be opened.")
        end
    end
end

local function Scroll(_, delta)
    local maximum = math.max(0, contents:GetHeight() - tracker:GetHeight())
    tracker:SetVerticalScroll(math.max(0, math.min(maximum, tracker:GetVerticalScroll() - delta * 40)))
end

local function OnFadeUpdate(self, elapsed)
    local target = (self:IsMouseOver() or EditModeManagerFrame:IsEditModeActive()) and 1 or 0
    local alpha = self:GetAlpha()
    if alpha == target then return end
    if alpha < target then
        self:SetAlpha(math.min(target, alpha + FADE_SPEED * elapsed))
    else
        self:SetAlpha(math.max(target, alpha - FADE_SPEED * elapsed))
    end
end

function ErzbaroneUI.Objectives:UpdateFade()
    if not tracker then return end
    if active and ErzbaroneUISettings.zenMode then
        tracker:SetScript("OnUpdate", OnFadeUpdate)
    else
        tracker:SetScript("OnUpdate", nil)
        tracker:SetAlpha(1)
    end
end

local function CreateText(parent)
    local text = parent:CreateFontString(nil, "OVERLAY", "ObjectiveTrackerLineFont")
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)
    text:SetNonSpaceWrap(true)
    return text
end

local function GetEntry(index)
    if not entries[index] then
        local entry = CreateFrame("Button", nil, contents)
        entry.lines = {}
        entry.title = CreateText(entry)
        entry:RegisterForClicks("LeftButtonUp")
        entry:SetScript("OnClick", HandleQuestClick)
        entry:SetScript("OnEnter", function(self) Highlight(self, true) end)
        entry:SetScript("OnLeave", function(self) Highlight(self, false) end)
        entry:EnableMouseWheel(true)
        entry:SetScript("OnMouseWheel", Scroll)
        entries[index] = entry
    end
    return entries[index]
end

local function LayoutEntry(entry, questID, info, width, offset)
    entry.questID = questID
    entry:ClearAllPoints()
    entry:SetPoint("TOPLEFT", contents, "TOPLEFT", 0, -offset)
    entry:SetWidth(width)
    local font, size = ObjectiveTrackerLineFont:GetFont()
    entry.title:SetFont(font, size + 2, "OUTLINE")
    entry.title:SetWidth(width)
    entry.title:SetPoint("TOPLEFT", entry, "TOPLEFT")
    entry.title:SetText(PlainText(C_QuestLog.GetTitleForQuestID(questID) or info.title))
    local height = entry.title:GetStringHeight()
    local count = 0
    local function AddLine(text)
        if not text or text == "" then return end
        count = count + 1
        local line = entry.lines[count]
        if not line then
            line = CreateText(entry)
            entry.lines[count] = line
        end
        line:SetFontObject(ObjectiveTrackerLineFont)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", entry, "TOPLEFT", 0, -height - 2)
        line:SetWidth(width)
        line:SetText(PlainText(text))
        line:Show()
        height = height + 2 + line:GetStringHeight()
    end
    if C_QuestLog.IsFailed(questID) then
        AddLine(FAILED)
    elseif C_QuestLog.IsComplete(questID) then
        AddLine(info.isAutoComplete and QUEST_WATCH_QUEST_COMPLETE or QUEST_WATCH_QUEST_READY)
    else
        for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
            AddLine(objective.text)
        end
    end
    for index = count + 1, #entry.lines do
        entry.lines[index]:Hide()
    end
    entry:SetHeight(height)
    entry:Show()
    Highlight(entry, entry:IsMouseOver())
    return height
end

function ErzbaroneUI.Objectives:Refresh()
    if not active then return end
    local width = ObjectiveTrackerFrame:GetWidth()
    contents:SetWidth(width)
    tracker:SetWidth(width)
    local count, height = 0, 0
    for index = 1, C_QuestLog.GetNumQuestWatches() do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(index)
        local logIndex = id and C_QuestLog.GetLogIndexForQuestID(id)
        local info = logIndex and C_QuestLog.GetInfo(logIndex)
        if info and not info.isHeader and not info.isHidden and not info.isTask and not info.isBounty
            and not C_QuestLog.IsWorldQuest(id) then
            count = count + 1
            if count > 1 then height = height + 8 end
            height = height + LayoutEntry(GetEntry(count), id, info, width, height)
        end
    end
    for index = count + 1, #entries do
        entries[index].questID = nil
        entries[index]:Hide()
    end
    contents:SetHeight(math.max(1, height))
    tracker:SetHeight(math.max(1, math.min(height, ObjectiveTrackerFrame:GetHeight())))
    Scroll(nil, 0)
    tracker:SetShown(count > 0
        and not C_GameRules.IsGameRuleActive(Enum.GameRule.ObjectiveTrackerDisabled))
end

local function CreateTracker()
    tracker = CreateFrame("ScrollFrame", "ErzbaroneUIQuestTracker", UIParent)
    tracker:Hide()
    tracker:SetPoint("TOPLEFT", ObjectiveTrackerFrame, "TOPLEFT")
    tracker:EnableMouseWheel(true)
    tracker:SetScript("OnMouseWheel", Scroll)
    contents = CreateFrame("Frame", nil, tracker)
    contents:SetSize(ObjectiveTrackerFrame:GetWidth(), 1)
    tracker:SetScrollChild(contents)
    ObjectiveTrackerFrame:HookScript("OnSizeChanged", function()
        ErzbaroneUI.Objectives:Refresh()
    end)
end

local function Suppress(container)
    if suppressed[container] then return end
    suppressed[container] = {
        statehidden = container:GetAttribute("statehidden"),
    }
    local control = visibilityControls[container]
    if not control then
        control = CreateFrame("Frame", nil, container, "SecureHandlerShowHideTemplate")
        control:Hide()
        visibilityControls[container] = control
        -- Native containers are not explicitly protected, so their scripts cannot be securely wrapped.
        control:SetAttribute("_onshow", [[
            if self:GetAttribute("enabled") then
                self:GetParent():Hide()
            end
        ]])
    end
    control:SetParent(container)
    control:SetAttribute("enabled", true)
    -- Let the secure manager hide the whole tree, including protected child buttons.
    RegisterStateDriver(container, "visibility", "hide")
    control:Show()
end

local function HasNativeContents(container)
    if EditModeManagerFrame:IsEditModeActive() then return true end
    for _, module in ipairs(container.modules) do
        if module:GetContentsHeight() > 0 then return true end
    end
    return false
end

function ErzbaroneUI.Objectives:Update()
    if not self.Initialized then
        self:Initialize()
        return
    end
    if InCombatLockdown() then
        self.PendingUpdate = true
        return
    end
    self.PendingUpdate = false
    if not ErzbaroneUISettings.minimalistObjectives then
        active = false
        if tracker then tracker:Hide() end
        self:UpdateFade()
        for container, saved in pairs(suppressed) do
            local control = visibilityControls[container]
            control:SetAttribute("enabled", false)
            control:Hide()
            control:SetParent(UIParent)
            -- Restore visibility through the secure manager as well, not native layout callbacks.
            RegisterStateDriver(container, "visibility", HasNativeContents(container) and "show" or "hide")
            UnregisterStateDriver(container, "visibility")
            container:SetAttribute("statehidden", saved.statehidden)
        end
        suppressed = {}
        return
    end
    if not ObjectiveTrackerFrame or not ObjectiveTrackerManager or not ObjectiveTrackerLineFont then
        return
    end
    if not tracker then CreateTracker() end
    active = true
    if hookedManager ~= ObjectiveTrackerManager then
        hookedManager = ObjectiveTrackerManager
        hooksecurefunc(hookedManager, "AddContainer", function(_, container)
            if active then
                if InCombatLockdown() then
                    self.PendingUpdate = true
                else
                    Suppress(container)
                end
            end
        end)
        hooksecurefunc(hookedManager, "SetTextSize", function() self:Refresh() end)
    end
    Suppress(ObjectiveTrackerFrame)
    for container in pairs(ObjectiveTrackerManager.containers) do Suppress(container) end
    self:Refresh()
    self:UpdateFade()
end

function ErzbaroneUI.Objectives:Initialize()
    if not self.Initialized then
        self.Initialized = true
        eventFrame = CreateFrame("Frame")
        for _, event in ipairs({
            "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
            "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_AUTOCOMPLETE",
            "QUEST_TURNED_IN", "ZONE_CHANGED_NEW_AREA", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED",
        }) do
            eventFrame:RegisterEvent(event)
        end
        eventFrame:SetScript("OnEvent", function(_, event, name)
            if event == "ADDON_LOADED" then
                if name == "Blizzard_ObjectiveTracker" then self:Update() end
            elseif event == "PLAYER_ENTERING_WORLD"
                or event == "PLAYER_REGEN_ENABLED" and self.PendingUpdate then
                self:Update()
            else
                self:Refresh()
            end
        end)
    end
    self:Update()
end
