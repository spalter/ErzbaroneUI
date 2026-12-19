local root = (... or ".") .. "\\"
local value, callback, writes = "1", nil, 0
local failWrites, ignoreWrites = false, false
local messages = {}
ErzbaroneUISettings = { preventAutoSpellPlacement = true }
EventUtil = {
    ContinueOnVariablesLoaded = function(fn) callback = fn end,
}
C_CVar = {
    GetCVar = function(name)
        assert(name == "AutoPushSpellToActionBar")
        return value
    end,
    SetCVar = function(name, target)
        assert(name == "AutoPushSpellToActionBar")
        writes = writes + 1
        if failWrites then return false end
        if not ignoreWrites then value = target end
        return true
    end,
}
local nativePrint = print
print = function(message) messages[#messages + 1] = message end
dofile(root .. "modules\\autospells.lua")
local module = ErzbaroneUI.AutoSpells
module:Initialize()
assert(writes == 0, "Initialization must wait for saved CVars")
callback()
assert(value == "0" and writes == 1, "Enabled prevention must disable automatic placement")
assert(module:Update() and writes == 1, "An unchanged setting must not be written again")

ErzbaroneUISettings.preventAutoSpellPlacement = false
assert(module:Update() and value == "1", "Disabling must allow automatic placement again")
ErzbaroneUISettings.preventAutoSpellPlacement = true
assert(module:Update() and value == "0", "Re-enabling must disable automatic placement")

value = nil
local previousWrites = writes
assert(not module:Update() and writes == previousWrites and #messages == 1,
    "Unavailable CVars must be reported without writing")
value, failWrites = "1", true
assert(not module:Update() and value == "1" and #messages == 2,
    "Rejected writes must be reported")
failWrites, ignoreWrites = false, true
assert(not module:Update() and value == "1" and #messages == 3,
    "A successful API return must have matching readback")
ignoreWrites = false
assert(module:Update() and value == "0", "A later successful update must still work")

print = nativePrint
print("autospells_test.lua: all assertions passed")
