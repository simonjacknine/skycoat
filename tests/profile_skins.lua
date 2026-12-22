local C = dofile("tests/client.lua")
local A = {}
for _, name in ipairs({"Live", "Model", "ProfileGeometry", "AddonModules", "ProfileBindings", "ProfileSkins"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat", A)
end
local keys = {"player", "minimap"}
local native = {player=C.native(UIParent,"Frame",100,500,40,40), minimap=Minimap}
PlayerFrame = native.player
local changes, stockReads = {}, {}
A.weatherProfileChanged = function(key) changes[key] = (changes[key] or 0) + 1 end
A.hasUnmappedWeatherAdapter = function(_, mapped) assert(mapped == A.profileSkinAdapters); return false end
A.inspectUI = function() error("a profile resolver invoked the contour inspector") end
for _, key in ipairs(keys) do
    A.registerBuiltinWeatherTarget(key, function(k)
        stockReads[k] = (stockReads[k] or 0) + 1
        return "stock", native[k], native[k], 40, 40
    end)
    A.registerWeatherProfile(key, "stock", {})
    assert(A.resolveWeatherProfile(key) == native[key])
end
local function claimOnly(key)
    local count = stockReads[key]
    assert(A.resolveSkinWeatherTarget(key) == true)
    assert(not A.resolveWeatherProfile(key) and count == stockReads[key], "claimed "..key.." used stock")
end
local function expect(key, host, anchor, profile, width, height)
    local h,a,p,w,t = A.resolveWeatherProfile(key)
    assert(h == host and a == anchor and p == profile and math.abs(w-width) < .001 and math.abs(t-height) < .001, key)
end

-- Fixtures expose the methods of the named widgets only; children and button
-- discovery are deliberately unavailable.
local function setHookScript(f)
    f.hooks = {}
    f.GetNumPoints = function() return 1 end
    f.GetPoint = function(self) return "CENTER", self.relative or self.parent end
    function f:HookScript(event, callback)
        assert(not self.hooks[event], "duplicated "..event)
        self.hooks[event] = callback
    end
    return f
end
local function frame(host, x, y, w, h)
    local f = C.native(host,"Frame",x,y,w,h)
    f.GetChildren = function() error("skin profile inspected children") end
    f.GetRegions = function() error("skin profile enumerated art") end
    return setHookScript(f)
end
local function texture(host, x, y, w, h, path, uv)
    local t = setHookScript(C.native(host,"Texture",x,y,w,h))
    t.path, t.uv = path, uv or {0,0,0,1,1,0,1,1}
    t.GetNumMaskTextures = function(self) return self.masks or 0 end
    t.GetTextureFilePath = function(self) return self.path end
    t.GetRotation = function(self) return self.rotation or 0 end
    t.GetVertexColor = function(self) return 1,1,1,self.paint or 1 end
    t.SetVertexColor = function(self, r,g,b, a) self.paint = a end
    t.GetTexCoord = function(self) return unpack(self.uv) end
    t.SetTexture = function(self, file) self.path = file end
    t.GetEffectiveAlpha = false -- Forever exposes this method on frames only.
    return t
end
function hooksecurefunc(object, method, callback)
    local original = object[method]
    object[method] = function(...)
        local result = original(...)
        callback(...)
        return result
    end
end
local versions = {FlareUI="7.2.7", DaylightUI="2.6.3"}
C_AddOns = {GetAddOnMetadata=function(name, key) assert(key == "Version"); return versions[name] end}
local noop = function() end
local hooks, modules, shells = {}, {}, {}
FlareUI = {Minimap={Init=noop}, UnitFrames={Init=noop, Refresh=noop, Redraw=noop}}
FlareUI_UnitFramesAPI = {
    RegisterCallback=function(_, owner, callback)
        assert(not hooks[owner]); hooks[owner] = callback
    end,
    GetFrame=function() return FlareUI_UF_Player end,
}
local probes, events = {}, {}
DaylightUI = {GetModule=function(_, k) probes[k] = true; return modules[k] end,
    Style={GetShell=function(f) return shells[f] end}}
A.onUIAdapterChanged = function(affected) events[#events+1] = affected end
local function loaded(name)
    local n = #events
    A.addonModuleLoaded(name)
    A.addonModuleLoaded(name)
    assert(#events == n+1, name.." must invalidate its surfaces exactly once")
    return events[#events]
end

-- Globals alone cannot activate an absent addon or any DaylightUI submodule.
for _,key in ipairs(keys) do assert(A.resolveWeatherProfile(key) == native[key]) end
assert(not next(hooks) and not next(probes) and not next(A.profileSkinAdapters))
local all = loaded("DaylightUI")
assert(all.player and all.target and all.minimap and all.tracker and all.xp and all.actionbar8 and not all.chat)
for _,key in ipairs(keys) do assert(A.resolveWeatherProfile(key) == native[key]) end
assert(not next(probes) and not next(hooks))
local units = loaded("DaylightUI_UnitFrames")
assert(units.player and units.target and not units.minimap and not units.xp)
for _,key in ipairs(keys) do assert(A.resolveWeatherProfile(key) == native[key]) end
assert(probes.UnitFrames and not probes.InfoPanel and not next(hooks))
local info = loaded("DaylightUI_InfoPanel")
assert(info.minimap and not info.player and not info.tracker)
local quests = loaded("DaylightUI_Quests")
assert(quests.tracker and not quests.minimap and not quests.xp)
local bars = loaded("DaylightUI_ActionBars")
assert(bars.actionbar and bars.actionbar8 and bars.actioncapleft and bars.actioncapright
    and bars.actionmenu and bars.actionbags and bars.xp and not bars.minimap and not bars.player)
local flare = loaded("FlareUI")
assert(flare.player and flare.target and flare.minimap and flare.tracker and flare.xp and not flare.next)
for _,key in ipairs(keys) do assert(A.resolveWeatherProfile(key) == native[key]) end
assert(probes.InfoPanel and hooks[A] and A.profileSkinAdapters.DaylightUI and A.profileSkinAdapters.FlareUI)

local mm = FlareUI.Minimap
mm.initialized, mm.IsSquare = true, function() return true end
mm.Frame = frame(MinimapCluster,250,250,244,244)
mm.Border = frame(mm.Frame,250,250,244,244)
mm.BorderAbove = frame(mm.Frame,250,250,244,244)
local bronze = texture(mm.BorderAbove,249,251.5,260,263,nil,{.25,.25,.25,.75,.75,.25,.75,.75})
bronze.relative = mm.Border
mm.BorderAbove.Bronze, bronze.atlas = bronze,"heavybronze-frame-basic"
mm.SetMapFaded = function(self, value) self.mapFaded = value end
Minimap.w,Minimap.h = 236,236
C_Texture.GetAtlasInfo = function(name)
    if name == bronze.atlas then return {leftTexCoord=.25, rightTexCoord=.75, topTexCoord=.25, bottomTexCoord=.75} end
end
local flareMapID, flarePlayerID = "FlareUI-7.2.7-Minimap-Bronze-244", "FlareUI-7.2.7-Player-Ring-Left"
local dayMapID, dayPlayerID = "DaylightUI-2.6.3-Minimap-Bare-Ring", "DaylightUI-2.6.3-Player-Portrait-Band"
local flareMap, flarePlayer, dayMap, dayPlayer = {}, {}, {}, {}
local reads = 0
local rect = bronze.GetRect
bronze.GetRect = function(self) reads=reads+1; return rect(self) end
claimOnly("minimap")
assert(reads == 0, "missing FlareUI art must skip measurement")
A.registerWeatherProfile("minimap", flareMapID, flareMap)
expect("minimap",mm.BorderAbove,bronze,flareMap,260,263)
versions.FlareUI = "7.2.8"
claimOnly("minimap")
versions.FlareUI = "7.2.7"
bronze.x = 250
claimOnly("minimap")
bronze.x = 249
local n = changes.minimap
mm:SetMapFaded(true)
assert(changes.minimap == n+1)
mm:SetMapFaded(true)
assert(changes.minimap == n+1, "repeated opacity calls woke the profile")
claimOnly("minimap")
mm:SetMapFaded(false)
expect("minimap",mm.BorderAbove,bronze,flareMap,260,263)
mm.IsSquare = function() return false end
claimOnly("minimap")
mm.IsSquare = function() return true end

local f = frame(UIParent,225,600,200,44)
FlareUI_UF_Player, f.fuiUnit = f, "player"
local ring = frame(f,140,600,61.8,61.8)
f.RingFrame = ring
ring.Centre = frame(ring,139.13,598.24,61.8,61.8)
ring.Art = texture(ring,139.13,598.24,128,128,"Interface\\AddOns\\FlareUI\\Media\\Frames\\Ring",{1,0,1,1,0,0,0,1})
ring.Art.relative = ring.Centre
local p = changes.player
hooks[A]("target")
assert(changes.player == p)
hooks[A]("player")
assert(changes.player == p+1, "Flare portrait becoming available must signal")
claimOnly("player")
A.registerWeatherProfile("player", flarePlayerID, flarePlayer)
expect("player",ring,ring.Art,flarePlayer,128,128)
ring.Art.masks = 1
claimOnly("player")
ring.Art.masks = 0
f.visible = false
p = changes.player
f.hooks.OnHide(f)
assert(changes.player == p+1)
claimOnly("player")
f.visible = true
f.hooks.OnShow(f)
expect("player",ring,ring.Art,flarePlayer,128,128)

local daylight = "Interface\\AddOns\\DaylightUI\\Media\\"
local panel = {bare=true, mapArea=frame(UIParent,250,250,226,226), panel=frame(UIParent,250,250,226,226)}
local map = {cfg={enabled=true}, maskSet=daylight.."mask-map-round.png", PutMask=noop}
modules.InfoPanel = {enabled=true, ns={Minimap=map, Panel=panel, Refresh=noop}}
map.ring = frame(Minimap,250,250,226,226)
map.ring.tex = texture(map.ring,250,250,226,226,daylight.."map-ring.png")
Minimap.parent,Minimap.w,Minimap.h = panel.mapArea,226,226
A.registerWeatherProfile("minimap",dayMapID,dayMap)
reads = 0
claimOnly("minimap")
assert(reads == 0, "ambiguous owners must stop before reading artwork")
mm.initialized, mm.Frame = false, nil
expect("minimap",map.ring,map.ring.tex,dayMap,226,226)
shells[panel.panel] = frame(panel.panel,250,250,226,226)
claimOnly("minimap")
shells[panel.panel].visible = false
expect("minimap",map.ring,map.ring.tex,dayMap,226,226)
n = changes.minimap
map.ring.tex:SetVertexColor(1,1,1,.75)
map.ring.tex:SetVertexColor(1,1,1,.5)
assert(changes.minimap == n, "a visible color fade woke the profile on every step")
map.ring.tex:SetVertexColor(1,1,1,0)
assert(changes.minimap == n+1)
claimOnly("minimap")
map.ring.tex:SetVertexColor(1,1,1,1)
assert(changes.minimap == n+2)
map.maskSet = "square"
n = changes.minimap
map.PutMask(Minimap)
assert(changes.minimap == n+1)
map.PutMask(Minimap)
assert(changes.minimap == n+1)
claimOnly("minimap")
map.maskSet = daylight.."mask-map-round.png"
map.PutMask(Minimap)
expect("minimap",map.ring,map.ring.tex,dayMap,226,226)
panel.bare = false
claimOnly("minimap")
panel.bare = true

local holder = frame(UIParent,0,0,1,1)
local unit = frame(UIParent,225,600,187,43)
local ns = {frames={player=unit}, Blizzard={hiddenParent=holder}, Refresh=noop}
modules.UnitFrames = {enabled=true, db={player={enabled=true}}, ns=ns}
DaylightUIFrame_player, unit.unitToken, unit.portraitEdge = unit, "player", "LEFT"
unit.portrait = frame(unit,140,600,60,60)
local portrait = unit.portrait
portrait.top = frame(portrait,140,600,60,60)
portrait.ringArt = texture(portrait.top,140,600,100,100,daylight.."portrait-band.png")
portrait.ringArt.relative = portrait
portrait.ring = portrait.ringArt
A.registerWeatherProfile("player",dayPlayerID,dayPlayer)
claimOnly("player")
FlareUI_UF_Player = nil
PlayerFrame.parent = holder
expect("player",portrait.top,portrait.ring,dayPlayer,100,100)
p = changes.player
ring.Art:SetTexture("retired FlareUI frame")
assert(changes.player == p, "a retired source texture woke the current skin")
portrait.ring.relative = UIParent
claimOnly("player")
portrait.ring.relative = portrait
portrait.ring:SetTexture(daylight.."portrait-band-smooth.png")
assert(changes.player == p+1, "an independently reskinned texture must invalidate the binding")
claimOnly("player")
p = changes.player
ns.Refresh(modules.UnitFrames)
assert(changes.player == p+1, "DaylightUI setting change must invalidate the applied layout")
claimOnly("player")
portrait.ring.path = daylight.."portrait-band.png"
modules.UnitFrames.db.player.enabled = false
claimOnly("player") -- the native frame remains parked
PlayerFrame.parent = UIParent
assert(A.resolveWeatherProfile("player") == native.player)
modules.UnitFrames.db.player.enabled = true

local secret, unreadable = {}, {}
issecretvalue = function(value) return rawequal(value, secret) end
canaccesstable = function(value) return not rawequal(value, unreadable) end
unreadable = setmetatable(unreadable, {__index=function() error("read inaccessible skin table") end})
modules.UnitFrames.ns = unreadable
claimOnly("player")
modules.UnitFrames.ns = ns
unit.unitToken = secret
claimOnly("player")
unit.unitToken = "player"
map.ring.tex.forbidden = true
claimOnly("minimap")
map.ring.tex.forbidden = false
shells[panel.panel].IsVisible = function() return secret end
claimOnly("minimap")
shells[panel.panel].IsVisible = nil
modules.InfoPanel.enabled = false
claimOnly("minimap") -- still docked
Minimap.parent = MinimapCluster.MinimapContainer
assert(A.resolveWeatherProfile("minimap") == native.minimap)
A.registerWeatherTarget("player", function() return "stock", native.player, native.player, 40,40 end)
assert(A.resolveWeatherProfile("player") == native.player)
p = changes.player
hooks[A]("player")
ns.Refresh(modules.UnitFrames)
assert(changes.player == p, "inactive built-in listeners must sleep")
A.registerWeatherTarget("player", nil)
expect("player",portrait.top,portrait.ring,dayPlayer,100,100)
assert(A.resolveSkinWeatherTarget("target") == false)
print("Pinned FlareUI and DaylightUI artwork, ownership conflicts, restrictions and live signals checked.")
