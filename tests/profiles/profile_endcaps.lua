local C = dofile("tests/client.lua")
local fixture = dofile("tests/fixtures/action_fixture.lua")(C)
local bar, caps = fixture.bar, fixture.bar.EndCaps
local left, right = caps.LeftEndCap, caps.RightEndCap
local A = {}
for _, module in ipairs({"Core/Math", "Core/Live", "Core/Model", "Engine/ProfileGeometry", "Engine/ProfileBindings", "Profiles/Blizzard/ProfileEndCaps"}) do
    assert(loadfile("Skycoat/"..module..".lua"))("Skycoat", A)
end
local signals = {actioncapleft=0, actioncapright=0}
function A.weatherProfileChanged(key) signals[key] = signals[key] + 1 end
function hooksecurefunc(obj, method, handler)
    local original = obj[method]
    obj[method] = function(...) original(...); handler(...) end
end
local function scripts(self)
    self.hooks = {}
    function self:HookScript(event, listener)
        assert(not self.hooks[event], "duplicate hook")
        self.hooks[event] = listener
    end
    function self:fire(event) self.hooks[event](self) end
    function self:SetAlpha(v) self.alpha = v end
    function self:SetParent(v) self.parent = v end
end
for _, obj in ipairs({bar, caps, left, right}) do scripts(obj) end
function bar:UpdateEndCaps() end
local redrawn = 0
local function forbiddenScan()
    redrawn = redrawn + 1
    error("a cap profile read unrelated controls")
end
bar.actionButtons = setmetatable({}, {__index=forbiddenScan})
bar.GetChildren, bar.GetRegions = forbiddenScan, forbiddenScan
for _, button in ipairs(fixture.buttons) do button.IsVisible, button.GetRect = forbiddenScan, forbiddenScan end

local function makeArt(cap)
    local art = cap.Texture
    scripts(art)
    art.GetEffectiveAlpha = false -- SimpleRegion has local GetAlpha on the client.
    art.sheet, art.uv = 7948328, {0,0,0,1,1,0,1,1}
    function art:GetTextureFileID() return self.sheet end
    function art:GetTexCoord() return unpack(self.uv) end
    function art:GetRotation() return self.angle or 0 end
    function art:GetNumMaskTextures() return self.masks or 0 end
    function art:GetVertexOffset(vertex) return self.distort == vertex and 2 or 0, 0 end
    function art:GetVertexColor() return 1,1,1,self.opacity or 1 end
    function art:GetNumPoints() return 2 end
    function art:GetPoint(i) return i == 1 and "TOPLEFT" or "BOTTOMRIGHT", self.relative or cap end
    function art:SetAtlas(value) self.atlas = value end
    function art:SetTexCoord(...) self.uv = {...} end
    function art:SetVertexColor(_,_,_,v) self.opacity = v end
    function art:SetRotation(angle) self.angle = angle end
    return art
end
local leftArt, rightArt = makeArt(left), makeArt(right)
left.Selection = C.native(left, "Frame", left.x, left.y, 0, 0)
scripts(left.Selection)
left.Selection.visible = false

local function atlas(figure, side) return "UI-HUD-ActionBar-"..figure.."-"..side end
local data = {}
for _, side in ipairs({"Left", "Right"}) do
    local key = "actioncap"..side:lower()
    assert(A.weatherTargets[key], "missing native end cap target "..key)
    for _, figure in ipairs({"Gryphon", "Wyvern"}) do
        local id = atlas(figure,side).."-C60"
        data[id] = {}
        A.registerWeatherProfile(key, id, data[id])
    end
end
local function stock(side, figure)
    local key, cap = "actioncap"..side:lower(), caps[side.."EndCap"]
    local parent, anchor, profile, w, h, id = A.resolveWeatherProfile(key)
    assert(parent == cap and anchor == cap.Texture and w == 154 and h == 95, "wrong end cap geometry for "..side)
    assert(id == atlas(figure or "Gryphon",side).."-C60" and profile == data[id], "wrong end cap profile")
end
stock("Left"); stock("Right")
local initial = signals.actioncapleft
for i = 1, 10 do stock("Left") end
leftArt:SetAtlas(atlas("Wyvern", "Left"))
assert(signals.actioncapleft == initial+1, "the faction update must invalidate only the painted side once")
stock("Left", "Wyvern")
local before = signals.actioncapright
rightArt:SetAtlas(atlas("Wyvern", "Right"))
assert(signals.actioncapright == before+1)
rightArt.sheet = 7948326 -- 2x tile on the high-resolution C60 sheet
stock("Right", "Wyvern")
local atlasInfo = C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo = function(name)
    if name == atlas("Wyvern","Right") then
        return {file=7948326, leftTexCoord=483/1024, rightTexCoord=963/1024,
            topTexCoord=283/1024, bottomTexCoord=563/1024}
    end
    return atlasInfo(name)
end
rightArt:SetTexCoord(483/1024,283/1024,483/1024,563/1024,963/1024,283/1024,963/1024,563/1024)
rightArt.sheet = 0 -- the atlas metadata still identifies both sheet and crop
stock("Right", "Wyvern")
rightArt.sheet = 7948326
rightArt:SetTexCoord(0,0,0,1,1,0,1,1)
C_Texture.GetAtlasInfo = atlasInfo
leftArt:SetAtlas(atlas("Gryphon", "Left"))
rightArt:SetAtlas(atlas("Gryphon", "Right"))
stock("Left"); stock("Right")
initial, before = signals.actioncapleft, signals.actioncapright
bar:UpdateEndCaps()
assert(signals.actioncapleft == initial and signals.actioncapright == before,"do not hook the Edit Mode bar art setter")
fixture.layout({scale=.75, iconScale=.8, bagsRight=940})
stock("Left"); stock("Right") -- different anchors and inherited sizes in edit mode

local secret = {}
issecretvalue = function(value) return rawequal(value,secret) end
local function rejects(obj, field, replacement)
    local old = obj[field]
    obj[field] = replacement
    assert(not A.resolveWeatherProfile("actioncapleft"), "unknown or unreadable end cap "..field)
    obj[field] = old
    stock("Left")
end
rejects(leftArt,"atlas","Custom-Gryphon")
rejects(leftArt,"atlas",atlas("Gryphon","Right"))
rejects(leftArt,"sheet",4613342) -- same atlas name, different painted outline
rejects(leftArt,"sheet",secret)
rejects(leftArt,"GetAtlas",function() return secret end)
rejects(leftArt,"forbidden",true)
rejects(leftArt,"parent",caps)
rejects(leftArt,"relative",UIParent)
rejects(leftArt,"x",leftArt.x+2)
rejects(leftArt,"w",142)
rejects(leftArt,"scale",.71)
rejects(leftArt,"opacity",0)
rejects(leftArt,"uv",{1,0,1,1,0,0,0,1})
rejects(leftArt,"angle",.25)
rejects(leftArt,"masks",1)
rejects(leftArt,"distort",3)
rejects(caps,"parent",UIParent)
rejects(bar,"visible",false)
rejects(left.Selection,"visible",true)
rejects(left,"Texture",nil)

initial = signals.actioncapleft
for n=9,1,-1 do leftArt:SetAlpha(n/10) end
assert(signals.actioncapleft == initial)
leftArt:SetVertexColor(1,1,1,0)
assert(signals.actioncapleft == initial+1 and not A.resolveWeatherProfile("actioncapleft"))
leftArt:SetVertexColor(1,1,1,1)
stock("Left")
local originalPoints = leftArt.GetNumPoints
leftArt.GetNumPoints = function() return 0 end
stock("Left")
leftArt.GetNumPoints = originalPoints
initial, before = signals.actioncapleft, signals.actioncapright
left.visible = false
left:fire("OnHide")
assert(signals.actioncapleft == initial+1 and signals.actioncapright == before)
assert(not A.resolveWeatherProfile("actioncapleft")); stock("Right")
left.visible = true
left:fire("OnShow")
stock("Left")

left.Texture = C.native(left,"Texture",left.x,left.y,154,95,atlas("Gryphon","Left"))
makeArt(left)
bar:UpdateEndCaps()
stock("Left")
initial = signals.actioncapleft
leftArt:SetAtlas("old region")
assert(signals.actioncapleft == initial, "retired art signalled the resolver")
A.registerWeatherTarget("actioncapleft",function() end)
initial = signals.actioncapleft
left.Texture:SetAtlas("reskinned")
assert(signals.actioncapleft == initial, "an explicit provider must silence the native cap")
assert(redrawn == 0, "end caps must be independent of per-button probes")
print("Prepared end caps follow the named Forever gryphon and wyvern textures independently.")
