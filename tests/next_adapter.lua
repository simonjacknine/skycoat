local C = dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
dofile("tests/action_fixture.lua")(C)
SkycoatDB = {effectSetupComplete = true}
local A = C.load()
local R = A.runtime
local function refresh() C.layout("EDIT_MODE_LAYOUTS_UPDATED") end
local function current(key)
    local edge = R.edges[key]
    return edge.active and edge.geom or nil
end
local nativeKeys = {"minimap", "tracker", "player", "target", "actionbar"}
local function checkNative()
    for _, key in ipairs({"tracker", "target", "actionbar"}) do
        assert(current(key) and not current(key).provider, key)
    end
    for _, key in ipairs({"minimap", "player"}) do
        assert(A.weatherTargets[key] and not A.profileRenderer:isBound(key) and not current(key), key)
    end
end
assert(SkycoatDB.next and not current("next"))
checkNative()
local driver
for _, frame in ipairs(C.frames) do
    if frame.events.PLAYER_LOGIN then driver = frame end
end
for _, key in ipairs(nativeKeys) do C.command("modul "..key.." aus") end
C.command("module xp off")
assert(not driver.scripts.OnUpdate, "missing optional addon permits idle Skycoat to sleep")
C.event("ADDON_LOADED", "QuestTargets")
assert(driver.scripts.OnUpdate, "Next may create its window after ADDON_LOADED")

-- QuestTargets 1.9.1 UI.Create builds DefaultPanelFlatTemplate and applies
-- ButtonFrameTemplateNoPortrait to its NineSlice. Read-only regions here
-- report the 95-unit metal strips and Camelot corner offsets.
local objects = {}
local mutations = 0
local function component(parent, kind, x, y, w, h, atlas)
    local obj = C.native(parent, kind, x, y, w, h, atlas)
    objects[#objects + 1] = obj
    for _, name in ipairs({"SetParent", "SetPoint", "SetSize", "SetScale", "SetAlpha",
        "SetScript", "HookScript", "SetAttribute", "EnableMouse", "EnableMouseWheel",
        "RegisterForClicks", "RegisterForDrag", "Show", "Hide"}) do
        obj[name] = function() mutations = mutations + 1; error("modified a Next frame") end
    end
    return obj
end
local window = component(UIParent, "Frame", 850, 700, 282, 354)
QuestTargetsFrame = window
function QuestTargets_ToggleTargetTracker() error("Skycoat should observe the window") end
local slice = component(window, "Frame", 850, 700, 282, 354)
window.NineSlice = slice
local topAtlas = "_UI-Frame-Metal-EdgeTop"
slice.TopEdge = component(slice, "Texture", 847, 845.5, 102, 95, topAtlas)
slice.BottomEdge = component(slice, "Texture", 847, 565, 102, 100, "_UI-Frame-Metal-EdgeBottom")
slice.LeftEdge = component(slice, "Texture", 748.5, 706.5, 95, 183, "!UI-Frame-Metal-EdgeLeft")
slice.RightEdge = component(slice, "Texture", 945.5, 706.5, 95, 183, "!UI-Frame-Metal-EdgeRight")
window.Bg = component(window, "Frame", 852, 691, 274, 332)
window.TitleContainer = component(window, "Frame", 853, 866, 228, 20)
local close = component(window, "Button", 975, 866, 20, 20)
local row = component(window, "Button", 838, 799, 238, 20)
QuestTargetsTarget1 = row
row.IsProtected = function() return true end
local click = function() return "original secure action" end
row.GetScript = function(_, event) if event == "PreClick" then return click end end
row.GetAttribute = function(_, key) if key == "type1" then return "macro" end end

C.run(1)
local g = assert(current("next"), "detect a window created after Skycoat")
assert(g.provider == "Next!" and g.owner == window and g.anchor == slice)
assert(g.uiShape == "segments")
local upper = false
for _, segment in ipairs(g.segments) do
    if segment.face == "top" then
        local box = assert(A.edgeBox(slice.TopEdge, slice))
        assert(segment.x1 >= box.left and segment.x2 <= box.right, "end at the measured corners")
        assert(segment.y1 < box.top - 2, "the transparent top margin cannot hold snow")
        upper = true
    end
end
assert(upper, "exposed upper window trim")
for _, key in ipairs(nativeKeys) do C.command("modul "..key.." an") end
checkNative()
C.command("test nacht schnee stark")
C.run(3)
local edge = R.edges.next
local count = 0
for _, family in pairs(edge.pool) do
    for _, piece in pairs(family) do
        if piece.shown then
            assert(A.edgeClear(edge.geom, piece.x, piece.y, piece.nx, piece.ny, piece.w/2, piece.h/2))
            count = count + 1
        end
    end
end
assert(count > 0 and edge.frame:GetParent() == UIParent)
assert(edge.frame.mouse == false and edge.frame.wheel == false)
assert(not A.edgeClear(g, 0, 0, 0, 1, 1, 1), "reserve the quest list interior")

-- Move and rescale every measured region just as the client would after a
-- resize or drag. The overlay binds to the same NineSlice at its new scale.
for _, obj in ipairs(objects) do obj.x, obj.y = obj.x - 65, obj.y + 21 end
window.scale = .85
refresh()
assert(current("next").anchor == slice and edge.frame:GetEffectiveScale() == slice:GetEffectiveScale())
window.scale = 1
for _, obj in ipairs(objects) do obj.x, obj.y = obj.x + 65, obj.y - 21 end

window.visible = false
C.run(1)
assert(not current("next") and current("tracker"), "closing Next leaves the native tracker active")
window.visible = true
-- UI.UpdateTransparency zeroes all the window chrome while secure rows remain visible.
slice.alpha, window.Bg.alpha, window.TitleContainer.alpha, close.alpha = 0, 0, 0, 0
refresh()
assert(not current("next") and row:IsVisible(), "transparent Next keeps its secure rows")
local occupied = {}
for _, obj in ipairs(A.inspectUI().next.obstacles) do occupied[obj] = true end
assert(occupied[row] and not occupied[window], "transparent blank space remains clear")
slice.alpha, window.Bg.alpha, window.TitleContainer.alpha, close.alpha = 1, 1, 1, 1
slice.TopEdge.atlas = "CustomEdge"
refresh()
assert(not current("next"), "unknown replacement artwork has no known painted edge")
slice.TopEdge.atlas = topAtlas
refresh()
assert(current("next"))

-- Next's FlareUI and DaylightUI tracker buttons are independent children of
-- UIParent. Their clicks survive when the quest window closes or is disabled.
FlareUI = {ObjectiveTracker = {initialized = true}}
local tracker = C.native(UIParent, "Frame", 650, 400, 180, 90)
tracker.GetBackdrop = function() return {edgeFile = "FlareBorder"} end
FlareUI_ObjectiveTracker = tracker
local function checkCompass(name)
    local button = component(UIParent, "Button", 650, 450, 18, 18)
    _G[name] = button
    refresh()
    local t = assert(current("tracker"))
    assert(t.provider == "FlareUI" and t.anchor == tracker)
    assert(not A.edgeClear(t, 0, 50, 0, 1, 1, 1), name.." overlaps FlareUI's upper rim")
    button.visible = false
    refresh()
    assert(A.edgeClear(current("tracker"), 0, 50, 0, 1, 1, 1), "release hidden "..name)
end
window.visible = false
checkCompass("QuestTargetsFlareUITarget1")
window.visible = true
C.command("modul next aus")
assert(not SkycoatDB.next and not current("next") and current("tracker"))
checkCompass("QuestTargetsDaylightUITarget1")
C.command("modul next an")
assert(SkycoatDB.next and current("next") and current("tracker").provider == "FlareUI")

C.combat = true; C.event("PLAYER_REGEN_DISABLED")
assert(current("next"))
C.combat = false; C.event("PLAYER_REGEN_ENABLED")
assert(current("next") and close:IsVisible())
assert(row:GetAttribute("type1") == "macro" and row:GetScript("PreClick") == click)
assert(mutations == 0, "Skycoat called a Next mutation API")
-- Keep old minimap strokes and strokes on each new edge independent across saves.
local state = A.newState(517)
A.advance(state, 780, "clear", nil, 1, 0, true)
state.sites.wet[1].mass = 1
A.displace(state, "minimap", "inner", "wet", 1, .25)
A.displace(state, "next", "outer", "wet", 1, .5)
A.displace(state, "nextbar", "outer", "wet", 1, .75)
local saved = A.saveState(state)
assert(saved.brush.phases[1][6].wet == .75, "legacy minimap inner brush ID")
local restored = A.restoreState(saved, 99)
assert(A.brushedSite(restored, "minimap", "inner", "wet", 1) == .75)
assert(A.brushedSite(restored, "next", "outer", "wet", 1) == .5)
assert(A.brushedSite(restored, "nextbar", "outer", "wet", 1) == .25)
C.command("modul next aus")
-- A fresh ADDON_LOADED cycle reuses the saved account option after a reload.
local reloaded = dofile("tests/client.lua")
QuestTargetsFrame, QuestTargets_ToggleTargetTracker, FlareUI = nil, nil, nil
local afterReload = reloaded.load()
assert(SkycoatDB.next == false and not afterReload.runtime.edges.next.active)
print("Next! quest window, mixed trackers, transparency, movement, saved option and secure input checked")
