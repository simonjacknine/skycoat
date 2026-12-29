local C = dofile("tests/client.lua")
local A = {}
for _, module in ipairs({"Core/Live", "Engine/ProfileGeometry", "Core/AddonModules", "Engine/ProfileBindings", "Engine/ProfileArtwork"}) do
    assert(loadfile("Skycoat/"..module..".lua"))("Skycoat", A)
end
assert(loadfile("Skycoat/Profiles/Blizzard/ProfileMinimap.lua"))("Skycoat", A)

local container = MinimapCluster.MinimapContainer
local map, host = Minimap, MinimapBackdrop
local compass, underlay = MinimapCompassTexture, MinimapCompassTextureUnderlay
local fixed, circle, pointer = "UI-HUD-Minimap-Frame", "UI-HUD-Minimap-Frame-Circle", "UI-HUD-Minimap-Frame-Pointer"
local profile = {}
local overlay = C.native(host, "Texture", 250, 250, 253, 253)
host.StaticOverlayTexture, overlay.visible = overlay, false
-- Camelot/Minimap.lua sizes the XML regions from the selected atlas at login.
-- UI texture file 8026705 contains the three 253-square tiles.
for _, region in ipairs({container, host, compass, underlay}) do region.w, region.h = 253, 253 end
C_Texture.GetAtlasInfo = function() return {width=253, height=253} end
local buttonReads = 0
local function noButtons()
    buttonReads = buttonReads + 1
    error("reading minimap buttons or enumerating regions")
end
for _, region in ipairs({MinimapCluster, container, map, host}) do
    region.GetChildren, region.GetRegions = noButtons, noButtons
end
local function forbidButtonKeys(owner, keys)
    local original = getmetatable(owner).__index
    for k in pairs(keys) do owner[k] = nil end
    setmetatable(owner, {__index=function(_, k)
        if keys[k] then noButtons() end
        return original[k]
    end})
end
forbidButtonKeys(map, {ZoomIn=true, ZoomOut=true, ZoomHitArea=true})
forbidButtonKeys(MinimapCluster, {Tracking=true, ZoneTextButton=true})
local docked = C.native(map, "Button", 340, 300, 30, 30)
docked.GetRect, docked.IsVisible = noButtons, noButtons
local changes = 0
A.weatherProfileChanged = function(key) assert(key == "minimap"); changes = changes + 1 end
function hooksecurefunc(region, method, callback)
    local original = region[method]
    region[method] = function(...)
        original(...)
        callback(...)
    end
end
local function setAtlas(self, atlas) self.atlas = atlas end
compass.SetAtlas, underlay.SetAtlas = setAtlas, setAtlas
compass.SetRotation = function(self, angle) self.angle = angle end
compass.GetRotation = function(self) return self.angle or 0 end
compass.SetAlpha = function(self, value) self.alpha = value end
-- Forever lists GetAlpha on SimpleRegion and GetEffectiveAlpha on SimpleFrame.
compass.GetEffectiveAlpha = false
MinimapCluster.SetAlpha = function(self, value) self.alpha = value end
host.SetScale = function(self, scale) self.scale = scale end
map.hooks = {}
map.HookScript = function(self, event, callback)
    assert(not self.hooks[event], "duplicate map hook")
    self.hooks[event] = callback
end
A.registerWeatherProfile("minimap", fixed, profile)

local function bound(expectedAnchor, expectedProfile)
    local parent, anchor, actual, w, h = A.resolveWeatherProfile("minimap")
    assert(parent == host and anchor == expectedAnchor and actual == expectedProfile and w == 253 and h == 253,
        "the stock minimap must bind to its named stationary ring in local atlas units")
end
bound(compass, profile)
docked.x, docked.y, docked.visible = 250, 345, false
UIParent.scale = .75
bound(compass, profile)
UIParent.scale = 1.25
bound(compass, profile)

local function unavailable(why)
    assert(not A.resolveWeatherProfile("minimap"), why)
end
local function rejects(obj, field, value)
    local old = obj[field]
    obj[field] = value
    unavailable("stock minimap accepted an altered "..field)
    obj[field] = old
    bound(compass, profile)
end
rejects(map, "w", 170)
rejects(map, "forbidden", true)
rejects(map, "parent", UIParent)
rejects(host, "parent", UIParent)
rejects(compass, "parent", map)
-- A region at the right coordinates today can still be detached from a
-- moving minimap tomorrow. Equivalent anchors within the ring are allowed.
compass.GetNumPoints = function() return 1 end
compass.GetPoint = function() return "CENTER", host, "CENTER", 0, 0 end
bound(compass, profile)
rejects(compass, "GetPoint", function() return "CENTER", UIParent, "CENTER", 0, 0 end)
rejects(compass, "objectType", "Frame")
rejects(compass, "x", compass.x+4)
rejects(compass, "w", 245)
rejects(compass, "visible", false)
rejects(compass, "GetRotation", function() return 1 end)
rejects(compass, "GetTexCoord", function() return 0,0,0,1,.5,0,.5,1 end)
rejects(C_Texture, "GetAtlasInfo", function() return {width=215,height=226} end)
rejects(compass, "GetAtlas", function() error("restricted artwork") end)
rejects(overlay, "visible", true)
rejects(underlay, "visible", true)
rejects(_G, "GetMinimapShape", function() return "SQUARE" end)
rejects(_G, "MinimapCompassTexture", nil)
local secret = {}
issecretvalue = function(value) return rawequal(value, secret) end
rejects(compass, "atlas", secret)
rejects(_G, "MinimapCompassTexture", secret)
rejects(host, "StaticOverlayTexture", secret)

local before = changes
map.hooks.OnHide(map)
assert(changes == before+1, "map visibility should invalidate the prepared target once")
before = changes
host:SetScale(.8)
assert(changes == before+1, "changing a local scale must validate the ring again")
unavailable("independent backdrop scaling changes its placement relative to the map")
host:SetScale(nil)
bound(compass, profile)
before = changes
compass:SetAtlas("MySkin-Minimap")
assert(changes == before+1, "restyling the named art must invalidate its binding once")
unavailable("an unknown skin must release its overlay")
compass:SetAtlas(fixed)
bound(compass, profile)
before = changes
compass:SetRotation(.4)
assert(changes == before+1, "a transformed fixed ring must release its binding")
unavailable("a transformed fixed ring must not retain its palette")
compass:SetRotation(0)
bound(compass, profile)
before = changes
for i = 9, 0, -1 do compass:SetAlpha(i/10) end
assert(changes == before+1, "only crossing the visibility threshold should wake a fading ring")
unavailable("an invisible compass must release its palette")
compass:SetAlpha(1)
assert(changes == before+2, "visible ring art must restore its binding")
bound(compass, profile)
compass.forbidden = true
compass.GetEffectiveAlpha = function() error("forbidden texture") end
compass:SetAlpha(.8)
unavailable("a forbidden ring must retire even when a fade callback fires")
compass.forbidden, compass.GetEffectiveAlpha = false, false
compass:SetAlpha(1)
bound(compass, profile)
before = changes
MinimapCluster:SetAlpha(0)
assert(changes == before+1, "hiding the whole cluster through alpha should release its weather")
unavailable("an invisible cluster must release the minimap")
MinimapCluster:SetAlpha(1)
assert(changes == before+2, "appearing cluster should restore the minimap")
bound(compass, profile)

-- A rotating minimap uses a stationary circle and a separately rotating pointer.
-- A fixed-ring palette cannot authorize the distinct swept area of that pointer.
compass:SetAtlas(pointer)
compass:SetRotation(1.7)
underlay.visible = true
unavailable("rotating mode needs its own circle profile")
local rotatingProfile = {}
A.registerWeatherProfile("minimap", circle, rotatingProfile)
bound(underlay, rotatingProfile)
before = changes
for i = 0, 60 do compass:SetRotation(i/10) end
assert(changes == before, "the moving pointer must not invalidate its stationary ring")
underlay.visible = false
unavailable("rotating mode requires a visible underlay")
underlay.visible = true
underlay.atlas = "OtherCircle"
unavailable("rotating mode requires the matching stationary circle")
underlay.atlas = circle
local replacement = C.native(host, "Texture", 250, 250, 253, 253, circle)
MinimapCompassTextureUnderlay = replacement
bound(replacement, rotatingProfile)
before = changes
underlay:SetAtlas("RetiredRegion")
assert(changes == before, "a retired artwork region must not wake the real minimap")

compass:SetAtlas(pointer.."-C60")
unavailable("different atlas variants must never be mixed")
replacement.atlas = circle.."-C60"
unavailable("an explicit C60 atlas needs its own palette")
local suffixed = {}
A.registerWeatherProfile("minimap", circle.."-C60", suffixed)
bound(replacement, suffixed)

compass:SetRotation(0)
replacement.visible = false
compass:SetAtlas(fixed)
bound(compass, profile)
before = changes
A.registerWeatherTarget("minimap", function() return "MySkin" end)
compass:SetAtlas("AnotherSkin")
assert(changes == before+1, "an adapter override must silence stock artwork hooks")
assert(buttonReads == 0, "button presence and movement must require zero reads")
print("Prepared minimap selects visible Forever ring art and ignores buttons across mode and scale changes.")
