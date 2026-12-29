local C = dofile("tests/client.lua")
local A = {}
assert(loadfile("Skycoat/Core/Live.lua"))("Skycoat", A)
assert(loadfile("Skycoat/Engine/ProfileGeometry.lua"))("Skycoat", A)
assert(loadfile("Skycoat/Engine/ProfileBindings.lua"))("Skycoat", A)
assert(loadfile("Skycoat/Engine/ProfileTextures.lua"))("Skycoat", A)
assert(loadfile("Skycoat/Core/Math.lua"))("Skycoat", A)
assert(loadfile("Skycoat/Core/Model.lua"))("Skycoat", A)
assert(loadfile("Skycoat/Engine/ProfileMotion.lua"))("Skycoat", A)
assert(loadfile("Skycoat/Engine/ProfilePlayback.lua"))("Skycoat", A)

local base = "Interface\\AddOns\\Skycoat\\Media\\Profile\\"
local function layer(class, phases)
    local paths = {}
    for i, phase in ipairs(phases) do paths[i] = base .. phase .. ".tga" end
    return {class=class, point="TOPLEFT", relativePoint="TOPLEFT", x=5, y=-2,
        width=25, height=8, phases=paths}
end
local snow = layer("snow", {"Trace", "Light", "Full"})
snow.thaw = layer("snow", {"Remnant", "Thaw"}).phases
local rain = layer("rain", {"Drop1", "Drop2", "Drop3"})
rain.frameSeconds = .25
local profile = {width=100, height=50, layers={snow, rain}}
local host = C.native(UIParent, "Frame", 100, 100, 200, 150)
local anchor = C.native(host, "Texture", 100, 100, 200, 150)
host.scale = .8
local player = A.newProfilePlayback()
assert(player:bind(host, anchor, profile, 200, 150))
local frame = C.frames[#C.frames]
assert(frame.parent == host and frame.anchor == anchor and frame:GetEffectiveScale() == .8)
assert(not frame.mouse and not frame.wheel)
local deposit, drops = unpack(frame.textures)
assert(deposit and drops and not deposit.shown and not drops.shown)
assert(deposit.x == 10 and deposit.y == -6 and deposit.w == 50 and deposit.h == 24)

player:setClass("snow", .01, 0)
assert(deposit.shown and deposit.path == "Profile/Trace" and not drops.shown)
player:setClass("snow", .51, 9)
assert(deposit.path == "Profile/Light")
player:setClass("snow", 2, 0)
assert(deposit.path == "Profile/Full")
player:setClass("snow", .51, 0, true)
assert(deposit.path == "Profile/Thaw")
player:setClass("snow", .01, 0, true)
assert(deposit.path == "Profile/Remnant" and deposit.alpha>0 and deposit.alpha<.2)
local faint=deposit.alpha
local _,lo,hi=player:setClass("snow", .041, 0, true)
assert(deposit.path == "Profile/Remnant" and deposit.alpha>faint and deposit.alpha<1)
assert(lo>.01 and lo<.04 and hi>=.041)
player:setClass("rain", .01, 1.25)
assert(drops.shown and drops.path == "Profile/Drop3")
player:setClass("rain", 1, 1.5)
assert(drops.path == "Profile/Drop1" and deposit.shown)

-- A second layout notification and updates within the same phase and
-- opacity band cost no UI calls, even without native animation support.
local function guard(objects, methods)
    local saved = {}
    for _, object in ipairs(objects) do
        saved[object] = {}
        for _, name in ipairs(methods) do
            saved[object][name] = object[name]
            object[name] = function() error("unexpected playback call to " .. name) end
        end
    end
    return function()
        for object, values in pairs(saved) do
            for _, name in ipairs(methods) do object[name] = values[name] end
        end
    end
end
local restore = guard({host, anchor, frame, deposit, drops}, {
    "GetEffectiveScale", "GetSize", "GetFrameLevel", "IsShown", "GetParent", "SetParent",
    "ClearAllPoints", "SetAllPoints", "SetPoint", "SetSize", "SetTexture", "Show", "Hide", "SetAlpha"})
assert(player:bind(host, anchor, profile, 200, 150))
player:setClass("snow", .04, 1000, true)
player:setClass("rain", .5, 1.6)
player:setClass("sand", 1, 2)
restore()

player:clearClass("rain")
assert(not drops.shown and deposit.shown)
player:setClass("snow", -1, 0)
assert(not deposit.shown)
player:setClass("snow", 1, 0)
player:hide()
assert(not deposit.shown and not drops.shown)

-- Replacement profiles reuse the high-water pool without retaining old class assignments.
player:setClass("snow", 1, 0)
local replacement = {width=100, height=50, layers={layer("frost", {"Frozen"})}}
local other = C.native(UIParent, "Frame", 70, 80, 100, 50)
assert(player:bind(other, other, replacement, 100, 50))
assert(frame.parent == other and not deposit.shown and not drops.shown)
assert(#frame.textures == 2 and C.frames[#C.frames] == frame)
assert(deposit.x == 5 and deposit.y == -2 and deposit.w == 25 and deposit.h == 8)
player:setClass("snow", 1, 0)
assert(not deposit.shown)
player:setClass("frost", 1, 0)
assert(deposit.shown and deposit.path == "Profile/Frozen")

C.combat = true
restore = guard({frame, deposit, drops}, {"CreateTexture", "SetParent", "ClearAllPoints", "SetAllPoints", "SetPoint", "SetSize"})
assert(player:bind(other, other, replacement, 100, 50))
assert(not player:bind(host, anchor, profile, 200, 150))
player:setClass("frost", 1, 0)
assert(not deposit.shown and not drops.shown)
restore()
C.combat = false
for _, missing in ipairs({1, 2, 3}) do
    assert(player:bind(host, anchor, profile, 200, 150))
    player:setClass("rain", 1, 0)
    local args = {host, anchor, profile, 200, 150}
    args[missing] = nil
    assert(not player:bind(unpack(args, 1, 5)))
    player:setClass("rain", 1, 0)
    assert(not drops.shown)
end

local broken = layer("snow", {"Trace", "", "Full"})
broken.phases[2] = nil
local badAnchor = layer("snow", {"Trace"})
badAnchor.point = "TOPLFFT"
local invalid = {width=100, height=50, layers={broken, badAnchor, layer("rain", {})}}
assert(not player:bind(host, anchor, invalid, 200, 150))
invalid.layers[4] = layer("sand", {"Drift"})
assert(player:bind(host, anchor, invalid, 200, 150))
player:setClass("snow", 1, 0)
assert(not deposit.shown and not drops.shown)
player:setClass("sand", 1, 0)
assert(deposit.shown and deposit.path == "Profile/Drift")

-- The scheduler only needs deadlines for visible animations with more than one frame.
local single = layer("rain", {"Still"})
single.frameSeconds = .25
local damaged = layer("ice", {"Trace", "Full"})
damaged.thaw = {}
local mixed = {width=100, height=50, layers={single, rain, damaged}}
assert(player:bind(host, anchor, mixed, 200, 150))
assert(player:setClass("rain", .5, 0), "active multiframe layer needs another clock tick")
assert(deposit.shown and deposit.path == "Profile/Still" and drops.shown and drops.path == "Profile/Drop1")
assert(player:setClass("rain", .5, .1), "same animation frame still needs its next tick")
assert(not player:setClass("rain", 0, 0))
assert(not player:setClass("unknown", 1, 0))
assert(not player:setClass("ice", 1, 0))
local ice = frame.textures[3]
assert(ice.shown and ice.path == "Profile/Full")
assert(not player:setClass("ice", 1, 0, true))
assert(not ice.shown, "an invalid thaw strip must clear the old growth frame")
assert(player:bind(host, anchor, {width=100, height=50, layers={single}}, 200, 150))
assert(not player:setClass("rain", 1, 10) and deposit.shown and deposit.path == "Profile/Still")

-- A client-rejected texture may leave previous pixels on a region. Hide them,
-- and avoid repeating the same failed request at every sample of that phase.
local readTexture, refused = deposit.SetTexture, 0
function deposit:SetTexture(path)
    if path == base .. "Full.tga" then refused = refused + 1; return false end
    return readTexture(self, path)
end
assert(player:bind(host, anchor, profile, 200, 150))
player:setClass("snow", .01, 0)
assert(deposit.shown and deposit.path == "Profile/Trace")
player:setClass("snow", 1, 0)
player:setClass("snow", .95, 10)
assert(not deposit.shown and refused == 1, "failed texture retained stale pixels or retried on every tick")
player:setClass("snow", .5, 0)
assert(deposit.shown and deposit.path == "Profile/Light")

local rejectedLoop = layer("rain", {"Drop1", "Full", "Drop3"})
rejectedLoop.frameSeconds = .25
local loopProfile = {width=100, height=50, layers={rejectedLoop}}
assert(player:bind(host, anchor, loopProfile, 200, 150))
assert(player:setClass("rain", 1, 0) and deposit.path == "Profile/Drop1")
assert(not player:setClass("rain", 1, .25) and not deposit.shown,
    "an unavailable animation frame must retire this strip's deadline")
assert(not player:setClass("rain", 1, .5) and not deposit.shown)
assert(refused == 2)
for _, duration in ipairs({0, -1, "0.25", 0/0, math.huge}) do
    local badLoop = layer("rain", {"Trace", "Light"})
    badLoop.frameSeconds = duration
    assert(not player:bind(host, anchor, {width=100, height=50, layers={badLoop}}, 200, 150),
        "malformed timing must retire the layer")
end
-- Without a separately painted thaw strip, the same variant recedes along its growth phases.
assert(player:bind(host, anchor, {width=100, height=50, layers={layer("frost", {"Trace", "Light"})}}, 200, 150))
player:setClass("frost", .01, 0, true)
assert(deposit.shown and deposit.path == "Profile/Trace")
local lockedLayer = layer("snow", {"Trace", "Full"})
local lockedProfile = {width=100, height=50, layers={lockedLayer}}
issecrettable = function(t) return rawequal(t,lockedLayer.phases) end
assert(not player:bind(host,anchor,lockedProfile,200,150),"a restricted phase table must stay unread")
issecrettable = nil
-- Both halves can reuse one painted strip. The overlay moves within the
-- full native artwork; the button, status track and art remain untouched.
local split=A.newProfilePlayback()
local half={width=100,height=150,layers={layer("snow",{"Trace"})}}
assert(split:bind(host,anchor,half,100,150,"LEFT"))
local canvas=split.frame
assert(canvas.w==100 and canvas.h==150, "a half strip must occupy exactly half of the 200-unit native art")
assert(canvas.anchor==anchor and canvas.point=="LEFT" and canvas.relativePoint=="LEFT" and canvas.ignoreInLayout)
assert(split:bind(host,anchor,half,100,150,"RIGHT"))
assert(canvas.point=="RIGHT" and canvas.relativePoint=="RIGHT","switching sides must reuse and realign the same canvas")
assert(split:bind(host,anchor,half,95,140,"RIGHT"))
assert(canvas.w==95 and canvas.h==140,"resizing must also update a same-side canvas")
assert(split:bind(host,anchor,half,200,150))
assert(canvas.point==nil and canvas.anchor==anchor and canvas.w==200,"restoring full weather must stretch to both ends again")
local crossing=layer("snow",{"Trace"})
local halfProfile={width=100,height=150,layers={crossing}}
crossing.point,crossing.relativePoint,crossing.x="CENTER","RIGHT",0
assert(not split:bind(host,anchor,halfProfile,100,150,"LEFT"),"no left-half layer may cover the adjacent action bar")
assert(split:bind(host,anchor,halfProfile,100,150,"RIGHT"),"the free outer edge can still overhang")
crossing.point,crossing.relativePoint="CENTER","LEFT"
local mirrored={width=100,height=150,layers={crossing}}
assert(not split:bind(host,anchor,mirrored,100,150,"RIGHT"),"the right-half profile must respect the same inner seam")

-- A rebind may reuse both the native texture and the same authored paths.
-- Previous loop position and opacity must belong only to the old binding.
local old = layer("rain", {"A", "B"})
old.frameSeconds = .25
local oldProfile = {width=100, height=50, layers={old}}
assert(player:bind(host, anchor, oldProfile, 200, 150))
player:setClass("rain", .25, 0, false, false, true, .5)
player:setClass("rain", .25, .5, false, false, true, .5)
assert(deposit.path == "Profile/B" and deposit.alpha == .25)
local joined=A.newProfilePlayback()
assert(joined:bind(other, other, oldProfile, 100, 50))
joined:setClass("rain", 1, .5, false, false, false, .5)
joined:setClass("rain", 1, 1, false, false, false, .5)
player:setClass("rain", .25, 1, false, false, true, .5)
assert(deposit.path == joined.pool[1].texture.path, "late subscribers must share the next coarse frame")
player:setClass("rain", .25, 1.5, false, false, true, .5)
assert(deposit.path == "Profile/B")
assert(player:bind(other, other, oldProfile, 100, 50))
player:setClass("rain", 1, .5, false, false, false, 0)
assert(player.pool[1].texture == deposit and deposit.path == "Profile/A" and deposit.alpha == 1,
    "the pooled texture retained its old loop position or faded opacity")
player:setClass("rain", 1, 50.5, false, false, false, .5)
assert(deposit.path == "Profile/A", "a long seek must select the current authored frame")
print("Prepared layers fit their anchors, select authored phases, reuse textures and release stale bindings.")
