local C = dofile("tests/client.lua")
local units = dofile("tests/unit_fixture.lua")(C)
local bars = dofile("tests/action_fixture.lua")(C)
local A = C.load()
local function frame(parent, kind, x, y, w, h)
    return C.native(parent, kind, x, y, w, h)
end
local function backdrop(f)
    f.backdrop = {edgeFile="Interface\\AddOns\\FlareUI\\Media\\Border"}
    function f:GetBackdrop() return self.backdrop end
    return f
end
local function binding(key)
    local g = assert(A.resolveEdges(key), key)
    assert(g.provider == "FlareUI", key)
    return g
end
local function claimedOnly(key)
    local entry = assert(A.inspectUI()[key], key)
    assert(entry.provider == "FlareUI" and not A.resolveEdges(key), key)
end
local function covers(g, obj)
    local r = assert(A.edgeBox(obj, g.anchor))
    for _, b in ipairs(g.blocks) do
        if b.left <= r.left and b.right >= r.right and b.top >= r.top and b.bottom <= r.bottom then return true end
    end
end

-- Modules exist in the public namespace even when they have never initialized.
FlareUI = {Minimap={}, ObjectiveTracker={}, UnitFrames={}, ActionBars={}}
FlareUI_UnitFramesAPI = {GetFrame=function(_, key)
    return _G[key == "player" and "FlareUI_UF_Player" or "FlareUI_UF_Target"]
end}
assert(not next(A.inspectUI()))
assert(A.resolveEdges("player").owner == units.player)

local mm = FlareUI.Minimap
mm.initialized = true
mm.IsSquare = function() return true end
mm.Frame = frame(MinimapCluster, "Frame", 250, 250, 244, 244)
mm.Border = frame(mm.Frame, "Frame", 250, 250, 244, 244)
mm.BorderAbove = frame(mm.Frame, "Frame", 250, 250, 244, 244)
mm.BorderAbove.Bronze = frame(mm.BorderAbove, "Texture", 250, 250, 260, 260)
mm.ButtonHolder = frame(mm.Frame, "Frame", 250, 250, 244, 244)
local button = frame(mm.ButtonHolder, "Button", 249, 373, 24, 24)
function mm.ButtonHolder:GetChildren() error("weather scanned the button holder") end
local panel = frame(mm.Frame, "Frame", 250, 111, 190, 18)
panel.Plates = {}
local click = frame(Minimap, "Frame", 250, 250, 198, 198)
local mouse = frame(Minimap, "Frame", 128, 249, 28, 22)
click.IsMouseEnabled = function() return true end
mouse.IsMouseEnabled = click.IsMouseEnabled
local g = binding("minimap")
assert(g.anchor == mm.Frame and g.uiShape == "rect" and not covers(g, button) and covers(g, panel) and not covers(g, mouse))
mm.mapFaded = true
claimedOnly("minimap")
mm.mapFaded = false
mm.BorderAbove.Bronze.visible = false
claimedOnly("minimap") -- border None
mm.BorderAbove.Flare = backdrop(frame(mm.BorderAbove, "Frame", 250, 250, 244, 244))
assert(binding("minimap").anchor == mm.Frame)

-- The Round option retains Forever's terrain, compass and calendar. FlareUI
-- also installs a large click plane, and can leave an info bar under the map.
mm.Frame = nil
mm.IsSquare = function() return false end
mouse.x = 150
panel = frame(MinimapCluster, "Frame", 250, 137, 180, 18)
panel.Plates = {}
g = binding("minimap")
assert(g.uiShape == "round" and g.anchor == Minimap and g.innerRadius)
assert(covers(g, panel) and not covers(g, mouse) and not covers(g, click))
for _,art in ipairs({MinimapCompassTexture,MinimapCompassTextureUnderlay}) do art.w,art.h=253,253 end
g=binding("minimap")
assert(g.segments[1].r==102 and g.innerRadius==101)
MinimapCompassTexture.scale=.8
MinimapCompassTexture.x,MinimapCompassTexture.y=250/.8,250/.8
assert(math.abs(binding("minimap").segments[1].r-81.6)<.01)
MinimapCompassTexture.scale=nil
MinimapCompassTexture.x,MinimapCompassTexture.y=250,250
MinimapCompassTexture.atlas = "ui-hud-minimap-frame-pointer"
MinimapCompassTextureUnderlay.visible = true
g=binding("minimap")
assert(g.rotating and g.segments[1].r==102)
for _, facing in ipairs({0/0, 1.5}) do
    C.facing = facing
    C.layout("EDIT_MODE_LAYOUTS_UPDATED")
    assert(not A.runtime.edges.minimap.active and not A.runtime.surfaces.minimap.active)
    assert(not A.profileRenderer:isBound("minimap"))
end
MinimapCompassTextureUnderlay.visible = false
claimedOnly("minimap")
MinimapCompassTexture.atlas = "other"
claimedOnly("minimap")
MinimapCompassTexture.atlas = "UI-HUD-Minimap-Frame"

local ot = FlareUI.ObjectiveTracker
ot.initialized = true
FlareUI_ObjectiveTracker = backdrop(frame(UIParent, "Frame", 800, 570, 250, 200))
local tr = FlareUI_ObjectiveTracker
local head = frame(tr, "Frame", 800, 655, 234, 27)
head.ftStrip = {R=frame(head, "Texture", 918, 657, 42, 30)}
FlareUI_TrackerItem1 = frame(UIParent, "Button", 938, 592, 22, 22)
g = binding("tracker")
assert(g.anchor == tr and covers(g, head.ftStrip.R) and covers(g, FlareUI_TrackerItem1))
tr.backdrop.edgeFile = nil
claimedOnly("tracker") -- custom None or Blizzard strip-only style
assert(A.inspectUI().tracker.obstacles[1] == tr)
tr.backdrop.edgeFile = "border"
tr.visible = false
FlareUI_ObjectiveTrackerButton = frame(UIParent, "Button", 800, 655, 18, 18)
claimedOnly("tracker") -- minimized to its lone plus
assert(A.inspectUI().tracker.obstacles[1] == FlareUI_ObjectiveTrackerButton)
ot.WantedInMode = function() return false end
assert(not A.inspectUI().tracker) -- Blizzard's tracker in gamepad mode
ot.WantedInMode = nil
tr.visible = true
FlareUI_ObjectiveTrackerButton.visible = false

local function unit(key, x)
    local holder = frame(UIParent, "Frame", 500, 500, 1000, 1000)
    local f = frame(holder, "Button", x, 820, 220, 44)
    _G["FlareUI_UF_"..(key == "player" and "Player" or "Target")] = f
    f.fuiUnit = key
    f.Border = backdrop(frame(f, "Frame", x, 820, 218, 42))
    return f
end
local player = unit("player", 225)
player.NameAboveText = frame(player, "FontString", 225, 848, 104, 13)
player.Cast = frame(player, "Frame", 225, 783, 214, 18)
player.Auras = {TOPLEFT={container=frame(player, "Frame", 149, 857, 43, 21)}}
g = binding("player")
assert(g.anchor == player.Border and covers(g, player.NameAboveText) and covers(g, player.Cast)
    and covers(g, player.Auras.TOPLEFT.container))
assert(not A.inspectUI().target and A.resolveEdges("target").owner == units.target)
player.Border.backdrop = nil
claimedOnly("player")
backdrop(player.Border)

local target = unit("target", 645)
local ring = frame(target, "Frame", 760, 824, 64, 64)
target.RingFrame = ring
ring.Art = frame(ring, "Texture", 761, 823, 72, 72)
ring.Centre = frame(ring, "Frame", 761, 823, 64, 64)
ring.Disc = frame(ring, "Frame", 784, 798, 20, 20)
g = binding("target")
assert(g.anchor == ring.Centre and g.uiShape == "round" and covers(g, ring.Disc) and covers(g, target))
target.visible = false
claimedOnly("target")
target.visible = true

-- FlareUI scales the Blizzard buttons and attaches its backdrop to each
-- button's icon. Keep the native outer artwork and reserve actual button boxes.
for _, b in ipairs(bars.buttons) do
    b.FlareUI_ButtonHooked = true
    b.FlareUI_Bordered = true
    -- WoW reports each rect in the frame's own logical units.
    local scale = 1.11
    b.x, b.y, b.scale = b.x/scale, b.y/scale, scale
    b.icon.x, b.icon.y, b.icon.scale = b.x, b.y, scale
    b.FlareUI_Border = backdrop(frame(b, "Frame", b.x, b.y, b.w, b.h))
    b.NormalTexture.alpha = 0
end
g = binding("actionbar")
assert(g.owner == bars.bar and g.anchor == bars.bar.BorderArt and covers(g, bars.buttons[1]))
local last = bars.buttons[12]
last.FlareUI_Border.parent = UIParent
claimedOnly("actionbar")
last.FlareUI_Border.parent = last
bars.bar.hideBarArt = true
claimedOnly("actionbar")
bars.bar.hideBarArt = false

local xp=frame(UIParent,"Frame",480,30,450,14)
FlareUI_XPBar=xp
xp.Border=backdrop(frame(xp,"Frame",480,30,450,14))
xp.Left=frame(xp,"Frame",480,30,442,10)
xp.Left.info={kind="xp"}
xp.Left.Text=frame(xp.Left,"FontString",480,37,58,11)
g=binding("xp")
assert(g.anchor==xp.Border and covers(g,xp.Left.Text))
xp.Border.backdrop=nil
assert(binding("xp").anchor==xp.Left)
xp.Left.info.kind="rep"
claimedOnly("xp")
xp.visible=false

C.command("test nacht schnee stark")
C.run(3)
for _, key in ipairs({"minimap","player"}) do
    assert(A.weatherTargets[key] and not A.runtime.edges[key].active and not A.profileRenderer:isBound(key),key)
end
for _, key in ipairs({"tracker","target","actionbar"}) do
    local edge = A.runtime.edges[key]
    local drawn = 0
    for _, family in pairs(edge.pool) do
        for _, piece in pairs(family) do if piece.shown then drawn = drawn + 1 end end
    end
    assert(drawn > 0, key)
    assert(edge.active and edge.geom.provider == "FlareUI", key)
    assert(edge.frame:GetParent() == UIParent and edge.frame.mouse == false and edge.frame.wheel == false, key)
end
C.combat = true; C.event("PLAYER_REGEN_DISABLED")
assert(A.runtime.edges.target.active and A.runtime.edges.target.frame:IsVisible())
C.combat = false; C.event("PLAYER_REGEN_ENABLED")
assert(A.runtime.edges.target.active)
print("FlareUI 7.2.7 – five bindings, live styles, control clearance and combat suspension checked.")
