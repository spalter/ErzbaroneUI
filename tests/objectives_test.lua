local root = (... or ".") .. "\\"
unpack = unpack or table.unpack
local combat, shift, mapBlocked, trackerBlocked, secure = false, false, false, false, false
local frames, drivers, messages = {}, {}, {}
local function Widget(kind, parent)
    local frame = {
        kind = kind, parent = parent, shown = true, width = 260, height = 400,
        scripts = {}, children = {}, regions = {}, attributes = {}, scroll = 0, alpha = 1,
    }
    if parent then
        local list = kind == "FontString" and parent.regions or parent.children
        list[#list + 1] = frame
    end
    function frame:SetScript(name, callback) self.scripts[name] = callback end
    function frame:HookScript(name, callback)
        local original = self.scripts[name]
        self.scripts[name] = function(...)
            if original then original(...) end
            callback(...)
        end
    end
    function frame:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
    function frame:GetParent() return self.parent end
    function frame:SetParent(value)
        assert(not combat, "Secure control reparenting must wait for combat to end")
        if self.parent then
            for index, child in ipairs(self.parent.children) do
                if child == self then table.remove(self.parent.children, index); break end
            end
        end
        self.parent = value
        if value then value.children[#value.children + 1] = self end
    end
    function frame:SetPoint(...) self.point = { ... } end
    function frame:ClearAllPoints() self.point = nil end
    function frame:SetWidth(value) self.width = value end
    function frame:SetHeight(value) self.height = value end
    function frame:SetSize(width, height) self.width, self.height = width, height end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:SetFont(...) self.font = { ... } end
    function frame:GetFont()
        if self.font then return unpack(self.font) end
        if self.fontObject then return self.fontObject:GetFont() end
        return "Fonts\\FRIZQT__.TTF", 12, ""
    end
    function frame:SetFontObject(value) self.fontObject = value; self.font = nil end
    function frame:SetText(value) self.text = value end
    function frame:SetTextColor(...) self.color = { ... } end
    function frame:GetStringHeight()
        local _, size = self:GetFont()
        return math.max(1, math.ceil(#self.text * size * 0.5 / self.width)) * size
    end
    function frame:SetJustifyH() end
    function frame:SetWordWrap() end
    function frame:SetNonSpaceWrap() end
    function frame:RegisterForClicks() end
    function frame:EnableMouseWheel() end
    function frame:IsMouseOver() return self.hovered == true end
    function frame:GetAlpha() return self.alpha end
    function frame:SetAlpha(value) self.alpha = value end
    function frame:Show() self:SetShown(true) end
    function frame:Hide() self:SetShown(false) end
    function frame:IsVisible()
        return self.shown and (not self.parent or self.parent:IsVisible())
    end
    function frame:IsProtected()
        if self.explicitProtected then return true, true end
        for _, child in ipairs(self.children) do
            if child:IsProtected() then return true, false end
        end
        return false, false
    end
    function frame:SetShown(value)
        if self.shown == value then return end
        local visibility = {}
        local function SaveVisibility(widget)
            visibility[#visibility + 1] = { frame = widget, visible = widget:IsVisible() }
            for _, child in ipairs(widget.children) do SaveVisibility(child) end
        end
        SaveVisibility(self)
        self.shown = value
        for _, before in ipairs(visibility) do
            local widget = before.frame
            if not before.visible and widget:IsVisible() then
                local previous = secure
                secure = true
                local allow
                -- SecureHandler_Other_Execute cannot obtain an implicitly protected self handle.
                if widget.wrapper and widget.explicitProtected then
                    allow = widget.wrapper.callback(widget, widget.wrapper.control)
                end
                if allow ~= false and widget.scripts.OnShow then
                    widget.scripts.OnShow(widget)
                end
                secure = previous
            end
        end
    end
    function frame:IsShown() return self.shown end
    function frame:SetScrollChild(value) self.child = value end
    function frame:SetVerticalScroll(value) self.scroll = value end
    function frame:GetVerticalScroll() return self.scroll end
    function frame:GetAttribute(name) return self.attributes[name] end
    function frame:SetAttribute(name, value) self.attributes[name] = value end
    function frame:CreateFontString()
        local text = Widget("FontString", self)
        text:SetFontObject(ObjectiveTrackerLineFont)
        return text
    end
    return frame
end
function CreateFrame(kind, name, parent, template)
    local frame = Widget(kind, parent)
    frame.template = template
    frame.explicitProtected = template == "SecureHandlerBaseTemplate"
        or template == "SecureHandlerShowHideTemplate"
    if template == "SecureHandlerShowHideTemplate" then
        frame:SetScript("OnShow", function(self)
            local snippet = self:GetAttribute("_onshow")
            if snippet then
                assert(self.explicitProtected, "Secure snippets require an explicitly protected owner")
                assert(load("return function(self) " .. snippet .. " end"))()(self)
            end
        end)
    end
    frames[#frames + 1] = frame
    if name then _G[name] = frame end
    return frame
end
function SecureHandlerWrapScript(frame, script, control, snippet)
    assert(not combat and script == "OnShow" and control.template == "SecureHandlerBaseTemplate")
    frame.wrapper = {
        control = control,
        callback = assert(load("return function(self, control) " .. snippet .. " end"))(),
    }
end
function hooksecurefunc(frame, method, callback)
    local original = assert(frame[method])
    frame[method] = function(...)
        original(...)
        callback(...)
    end
end
local function ResolveDriver(frame, value)
    assert(value == "show" or value == "hide")
    secure = true
    frame:SetShown(value == "show")
    frame:SetAttribute("statehidden", value == "hide" or nil)
    secure = false
end
function RegisterStateDriver(frame, state, value)
    assert(not combat, "Driver registration must wait for combat to end")
    assert(state == "visibility")
    drivers[frame] = value
    ResolveDriver(frame, value)
end
function UnregisterStateDriver(frame, state)
    assert(not combat and state == "visibility")
    drivers[frame] = nil
end
function InCombatLockdown() return combat end
function IsShiftKeyDown() return shift end
local originalPrint = print
function print(message) messages[#messages + 1] = message end
UIParent = Widget("Frame")
ObjectiveTrackerLineFont = Widget("FontString")
local editMode = false
EditModeManagerFrame = { IsEditModeActive = function() return editMode end }
QUEST_WATCH_QUEST_READY, QUEST_WATCH_QUEST_COMPLETE, FAILED = "Ready for turn-in", "Quest complete", "Failed"
Enum = { GameRule = { WorldMapDisabled = 1, ObjectiveTrackerDisabled = 2 } }
C_GameRules = { IsGameRuleActive = function(rule)
    return rule == 1 and mapBlocked or rule == 2 and trackerBlocked
end }
WorldMapFrame = Widget("Frame")
WorldMapFrame.QuestLog = Widget("Frame")
local opened, canUntrack, removeSucceeds = nil, true, true
function QuestMapFrame_OpenToQuestDetails(id) opened = id end
QuestUtil = { CanRemoveQuestWatch = function() return canUntrack end }
local watched = { 101, 102 }
local quests = {
    [101] = { title = "|cffffffffA normal quest|r", objectives = {
        { text = "Collect 1/5 things" }, { text = "Talk to someone" },
    } },
    [102] = { title = "Campaign quest", campaignID = 5, objectives = { { text = "Save the world" } } },
}
C_QuestLog = {
    GetNumQuestWatches = function() return #watched end,
    GetQuestIDForQuestWatchIndex = function(index) return watched[index] end,
    GetLogIndexForQuestID = function(id) return quests[id] and id end,
    GetInfo = function(index) return quests[index] end,
    GetTitleForQuestID = function(id) return quests[id].title end,
    GetQuestObjectives = function(id) return quests[id].objectives end,
    IsComplete = function(id) return quests[id].complete end,
    IsFailed = function(id) return quests[id].failed end,
    IsWorldQuest = function(id) return quests[id].worldQuest end,
    RemoveQuestWatch = function(id)
        if not removeSucceeds then return false end
        for index, value in ipairs(watched) do
            if value == id then table.remove(watched, index); return true end
        end
        return false
    end,
}
local nativeExecution = false
local function NativeTracker()
    local frame = Widget("Frame")
    frame:SetScript("OnShow", function(self)
        assert(secure, "Blizzard's original show handler must remain secure")
        self.showCalls = (self.showCalls or 0) + 1
    end)
    frame.hasContents = true
    frame.modules = { { GetContentsHeight = function()
        local shown = frame.nextShown
        if shown == nil then shown = frame.hasContents end
        return shown and 100 or 0
    end } }
    local setShown = frame.SetShown
    function frame:SetShown(value)
        assert(secure, "Native visibility callbacks must execute through Blizzard's secure manager")
        setShown(self, value)
    end
    function frame:SetPoint() error("Addon must not change native anchors") end
    function frame:SetParent() error("Addon must not reparent the native tracker") end
    function frame:Update()
        assert(nativeExecution, "Addon must not invoke native layout")
        local previous = secure
        secure = true
        self:SetShown(self.nextShown)
        secure = previous
    end
    function frame:MarkDirty() error("Addon must not schedule native layout") end
    function frame:SetAlpha() error("Zen Mode must not fade Blizzard's tracker") end
    local guarded = {
        topModulePadding = true, headerHeight = true, fromHeaderOffsetY = true,
        blockOffsetX = true, height = true, isCollapsed = true,
    }
    local height = frame.height
    frame.height = nil
    setmetatable(frame, {
        __index = function(_, key) if key == "height" then return height end end,
        __newindex = function(self, key, value)
            assert(not guarded[key], "Addon changed native layout bookkeeping: " .. key)
            rawset(self, key, value)
        end,
    })
    return frame
end

ErzbaroneUISettings = { minimalistObjectives = false }
dofile(root .. "modules\\objectives.lua")
local module = ErzbaroneUI.Objectives
module:Initialize()
local events = frames[1]
local function Fire(event, ...)
    assert(events.events[event], "Missing event registration: " .. event)
    events.scripts.OnEvent(events, event, ...)
end
ObjectiveTrackerFrame = NativeTracker()
local native = ObjectiveTrackerFrame
ObjectiveTrackerManager = {
    containers = { [native] = true },
    AddContainer = function(self, frame) self.containers[frame] = true end,
    SetTextSize = function() end,
}
module:Update()
assert(not ErzbaroneUIQuestTracker and native:IsShown() and not drivers[native],
    "Disabled setting must leave Blizzard untouched")
ErzbaroneUISettings.minimalistObjectives = true
combat = true
module:Update()
assert(module.PendingUpdate and native:IsShown() and not ErzbaroneUIQuestTracker)
combat = false
Fire("PLAYER_REGEN_ENABLED")
local tracker = assert(ErzbaroneUIQuestTracker)
local content = tracker.child
local first, second = content.children[1], content.children[2]
assert(tracker:IsShown() and not native:IsShown() and drivers[native] == "hide")
assert(tracker.parent == UIParent and tracker.point[2] == native,
    "Custom tracker must follow the native position without inheriting its hidden parent")
assert(first.questID == 101 and second.questID == 102, "Normal and campaign watches share one list")
assert(first.title.text == "A normal quest" and first.lines[1].text == "Collect 1/5 things")
assert(#first.regions == 3 and first.point[5] == 0,
    "The first entry starts at the top without category headers")
assert(first.height == first.title:GetStringHeight() + first.lines[1]:GetStringHeight()
    + first.lines[2]:GetStringHeight() + 4)
assert(second.point[5] == -first.height - 8 and content.height == first.height + second.height + 8)
first.scripts.OnEnter(first)
assert(first.title.color[1] == 229 / 255 and first.lines[1].color[1] == 205 / 255)
first.scripts.OnLeave(first)
assert(first.title.color[1] == 197 / 255 and first.lines[1].color[1] == 169 / 255)

assert(not tracker.scripts.OnUpdate and tracker:GetAlpha() == 1,
    "The custom tracker must remain visible when Zen Mode is off")
ErzbaroneUISettings.zenMode = true
combat = true
module:UpdateFade()
local function TickFade(elapsed)
    tracker.scripts.OnUpdate(tracker, elapsed or 1)
end
TickFade(0.125)
assert(tracker:GetAlpha() == 0.25, "Zen Mode must fade the custom tracker at the action bars' speed")
module:Refresh()
assert(tracker:GetAlpha() == 0.25, "Quest refreshes must not restart a tracker fade")
TickFade()
assert(tracker:GetAlpha() == 0 and tracker:IsShown(),
    "A fully faded tracker must retain its hover area in combat")
tracker.hovered = true
TickFade(0.125)
assert(tracker:GetAlpha() == 0.75, "Hovering a transparent tracker must fade it back in")
TickFade()
assert(tracker:GetAlpha() == 1)
tracker.hovered = false
TickFade()
editMode = true
TickFade()
assert(tracker:GetAlpha() == 1, "Edit Mode must reveal the tracker without hovering")
editMode = false
TickFade()
assert(tracker:GetAlpha() == 0, "The tracker must hide again after Edit Mode")
ErzbaroneUISettings.zenMode = false
module:UpdateFade()
assert(tracker:GetAlpha() == 1 and not tracker.scripts.OnUpdate and not module.PendingUpdate,
    "Disabling Zen Mode must restore tracker alpha immediately, even in combat")
assert(not native:IsShown(), "Zen Mode must not restore the suppressed native tracker")
ErzbaroneUISettings.zenMode = true
module:UpdateFade()
TickFade()
combat = false

quests[101].title = string.rep("Wrapped quest title ", 8)
quests[101].objectives = { { text = string.rep("Wrapped objective ", 12) } }
combat = true
Fire("QUEST_LOG_UPDATE")
assert(first.title:GetStringHeight() > 14 and first.lines[1]:GetStringHeight() > 12)
assert(not first.lines[2]:IsShown() and first.height > 100, "Measure wrapped text and hide stale lines")
secure = true
native:Show()
secure = false
assert(not native:IsShown(), "A native Show must be suppressed immediately, without a polling flash")
assert(native.showCalls == 1, "The native show handler must still run before the child hides the tracker")
combat = false

quests[101].complete = true
Fire("QUEST_AUTOCOMPLETE", 101)
assert(first.lines[1].text == QUEST_WATCH_QUEST_READY and not first.lines[2]:IsShown())
quests[101].isAutoComplete = true
Fire("QUEST_LOG_UPDATE")
assert(first.lines[1].text == QUEST_WATCH_QUEST_COMPLETE,
    "Auto-completing quests must not incorrectly claim to be ready for turn-in")
quests[101].failed = true
Fire("QUEST_LOG_UPDATE")
assert(first.lines[1].text == FAILED)
quests[101].complete, quests[101].failed = false, false
quests[101].objectives = nil
Fire("QUEST_LOG_UPDATE")
assert(not first.lines[1]:IsShown() and first.height == first.title:GetStringHeight(),
    "Missing objectives must not invent progress or reserve empty lines")
quests[101].objectives = { { text = "Updated progress 4/5" } }
quests[103] = { title = "World quest", worldQuest = true }
quests[104] = { title = "Bonus objective", isTask = true }
quests[105] = { title = "Hidden quest", isHidden = true }
watched = { 103, 101, 104, 999, 102, 105 }
Fire("QUEST_WATCH_LIST_CHANGED")
assert(first.questID == 101 and second.questID == 102 and #content.children == 2,
    "Skip unsupported and unloaded watches without breaking subsequent entries")
assert(first.lines[1].text == "Updated progress 4/5")
assert(tracker:GetAlpha() == 0, "Watch-list changes must not flash a Zen-hidden tracker")

first.scripts.OnClick(first, "RightButton")
assert(opened == nil)
first.scripts.OnClick(first, "LeftButton")
assert(opened == 101, "The whole entry, not only its title, opens quest details")
local count = #messages
mapBlocked = true
first.scripts.OnClick(first, "LeftButton")
assert(#messages == count + 1 and messages[#messages]:find("unavailable"))
mapBlocked = false
WorldMapFrame.QuestLog:Hide()
first.scripts.OnClick(first, "LeftButton")
assert(messages[#messages]:find("could not be opened"))
WorldMapFrame.QuestLog:Show()
shift, canUntrack = true, false
first.scripts.OnClick(first, "LeftButton")
assert(messages[#messages]:find("cannot be changed"))
canUntrack, removeSucceeds = true, false
first.scripts.OnClick(first, "LeftButton")
assert(messages[#messages]:find("could not be untracked"))
removeSucceeds = true
first.scripts.OnClick(first, "LeftButton")
Fire("QUEST_WATCH_LIST_CHANGED")
assert(first.questID == 102 and not second:IsShown() and second.questID == nil,
    "Removed quests must release their entries and stale click targets")
shift = false
first.scripts.OnClick(first, "LeftButton")
assert(opened == 102, "Reused entry must use its current quest ID")

watched = { 101, 102 }
quests[101].objectives = { { text = string.rep("Long objective ", 150) } }
Fire("QUEST_LOG_UPDATE")
assert(content.height > tracker.height and tracker.height == native:GetHeight())
first.scripts.OnMouseWheel(first, -100)
assert(tracker.scroll == content.height - tracker.height, "Overflow must remain reachable by scrolling")
watched = { 102 }
Fire("QUEST_WATCH_LIST_CHANGED")
assert(tracker.scroll == 0, "Shrinking content must clamp the scroll offset")
trackerBlocked = true
Fire("ZONE_CHANGED_NEW_AREA")
assert(not tracker:IsShown())
trackerBlocked = false
Fire("ZONE_CHANGED_NEW_AREA")
assert(tracker:IsShown())

for _, locked in ipairs({ false, true }) do
    combat = locked
    for _, list in ipairs({ { 102, 101 }, { 102 } }) do
        watched = list
        Fire("QUEST_WATCH_LIST_CHANGED")
        native.nextShown = true
        nativeExecution = true
        native:Update()
        nativeExecution = false
        assert(not native:IsShown() and tracker:IsShown(),
            "Tracking and untracking must not reveal Blizzard's tracker, even between driver polls")
    end
end
combat = false

local extra = NativeTracker()
extra.shown = false
ObjectiveTrackerManager:AddContainer(extra)
assert(drivers[extra] == "hide", "Late native containers must also be suppressed")
local late = NativeTracker()
combat = true
ObjectiveTrackerManager:AddContainer(late)
assert(module.PendingUpdate and not drivers[late])
combat = false
Fire("PLAYER_REGEN_ENABLED")
assert(drivers[late] == "hide")
native.nextShown, extra.nextShown = false, true
nativeExecution = true
native:Update()
extra:Update()
nativeExecution = false
ResolveDriver(extra, drivers[extra])
combat = true
ErzbaroneUISettings.minimalistObjectives = false
module:Update()
assert(module.PendingUpdate and tracker:IsShown() and not native:IsShown())
combat = false
Fire("PLAYER_REGEN_ENABLED")
assert(not tracker:IsShown() and not native:IsShown() and extra:IsShown() and late:IsShown(),
    "Disabling must restore the latest native visibility decisions, not only startup snapshots")
assert(not next(drivers) and native:GetAttribute("statehidden") == nil)
assert(tracker:GetAlpha() == 1 and not tracker.scripts.OnUpdate,
    "Disabling the custom tracker must stop its fade and restore its alpha")
module:UpdateFade()
assert(not tracker:IsShown() and extra:IsShown(),
    "Zen Mode must leave Blizzard's tracker alone when the custom tracker is disabled")
for _, child in ipairs(UIParent.children) do
    if child.template == "SecureHandlerShowHideTemplate" then
        assert(not child:IsShown() and not child:GetAttribute("enabled"),
            "Disabling must hide and detach each secure visibility guard")
    end
end
quests[102].title = "Do not touch disabled tracker"
local previousTitle = first.title.text
Fire("QUEST_LOG_UPDATE")
assert(first.title.text == previousTitle and not tracker:IsShown())
ErzbaroneUISettings.minimalistObjectives = true
module:Update()
watched = {}
Fire("QUEST_TURNED_IN", 102)
assert(not tracker:IsShown() and not first:IsShown())
ErzbaroneUISettings.minimalistObjectives = false
module:Update()

-- A fresh load must wait for Blizzard's load-on-demand tracker before enabling.
ObjectiveTrackerFrame, ObjectiveTrackerManager, ObjectiveTrackerLineFont = nil, nil, nil
ErzbaroneUISettings.minimalistObjectives = true
dofile(root .. "modules\\objectives.lua")
local start = #frames
module = ErzbaroneUI.Objectives
module:Initialize()
events = frames[start + 1]
assert(not module.PendingUpdate)
ObjectiveTrackerFrame = NativeTracker()
ObjectiveTrackerLineFont = Widget("FontString")
ObjectiveTrackerManager = {
    containers = { [ObjectiveTrackerFrame] = true },
    AddContainer = function() end, SetTextSize = function() end,
}
Fire("ADDON_LOADED", "Blizzard_ObjectiveTracker")
assert(drivers[ObjectiveTrackerFrame] == "hide")
local lateTracker = ErzbaroneUIQuestTracker
assert(lateTracker.scripts.OnUpdate, "A late-loaded custom tracker must honor saved Zen Mode")
originalPrint("objectives_test.lua: OK")
