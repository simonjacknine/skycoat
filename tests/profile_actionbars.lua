local C = dofile("tests/client.lua")
local A = {}
for _, module in ipairs({"Live", "Model", "ProfileGeometry", "AddonModules", "ProfileBindings", "ProfileActionBars",
    "ProfileSkins", "ProfileSkinSurfaces", "ProfileTextures", "ProfileMotion", "ProfilePlayback"}) do
    assert(loadfile("Skycoat/"..module..".lua"))("Skycoat", A)
end
local horizontal, vertical = "Blizzard-ActionBar-Horizontal", "Blizzard-ActionBar-Vertical"
local framed = "UI-HUD-ActionBar-Frame-Horizontal"
local framedVertical = "UI-HUD-ActionBar-Frame-Vertical"
local stock, upright, mainArt, uprightArt = {}, {}, {}, {}
local names = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7"}
local bar, changes = {}, {}
local function key(i) return i == 1 and "actionbar" or "actionbar"..i end
local function signal(k) changes[k] = (changes[k] or 0) + 1 end
A.weatherProfileChanged = signal
function hooksecurefunc(object, method, callback)
    local original = object[method]
    object[method] = function(...) original(...); callback(...) end
end
local function setAlpha(self, a) self.alpha = a end
local blockedReads = 0
local function forbiddenRead()
    blockedReads = blockedReads + 1
    error("prepared action bar attempted a slot or contour scan")
end
local function position(b, h, factor, width, height)
    b.isHorizontal = h
    b.w, b.h = (width or (h and 562 or 45))*factor, (height or (h and 45 or 562))*factor
    if b.BorderArt then
        local art = b.BorderArt
        art.scale = b:GetEffectiveScale()*factor
        art.x, art.y = b.x/factor-1, b.y/factor+.5
        art.w, art.h = b.w/factor+10, b.h/factor+11
    end
end
for i, name in ipairs(names) do
    local b = C.native(UIParent, "Frame", i*72, i*41, 1, 1)
    bar[i], _G[name] = b, b
    b.numRows, b.numButtons, b.numButtonsShowable = 1, 12, 12
    b.minButtonPadding, b.buttonPadding, b.isNormalBar = 2, 2, true
    b.buttonTemplate = i == 1 and "MainBarActionBarButtonTemplate" or "MultiBar"..(i-1).."ButtonTemplate"
    b.Selection = C.native(b, "Frame", b.x, b.y, 1, 1)
    b.Selection.visible = false
    if i == 1 then
        b.BorderArt = C.native(b, "Texture", b.x, b.y, 1, 1, "UI-HUD-ActionBar-Frame")
        b.BorderArt.GetTexCoord = function() return 0,0,0,1,1,0,1,1 end
        b.BorderArt.GetVertexOffset = function() return 0, 0 end
        b.BorderArt.GetNumPoints = function() return 2 end
        b.BorderArt.GetPoint = function(_, i)
            if i == 1 then return "TOPLEFT", b, "TOPLEFT", -6, 6 end
            return "BOTTOMRIGHT", b, "BOTTOMRIGHT", 4, -5
        end
        b.BorderArt.GetVertexColor = function(self) return 1,1,1,self.vertexAlpha or 1 end
        b.BorderArt.SetVertexColor = function(self, r, g, blue, a) self.vertexAlpha = a end
        b.BorderArt.SetAtlas = function(self, atlas) self.atlas = atlas end
    end
    position(b, i ~= 4 and i ~= 5, 1)
    b.SetAlpha, b.GetChildren, b.GetRegions = setAlpha, forbiddenRead, forbiddenRead
    b.UpdateSystemSettingOrientation = function() end
    local original = getmetatable(b).__index
    setmetatable(b, {__index=function(self, field)
        if field == "actionButtons" or field == "shownButtonContainers" then forbiddenRead() end
        return original[field]
    end})
    b.HookScript = function(self, event, callback)
        self.hooks = self.hooks or {}
        assert(not self.hooks[event], "duplicate action bar hook")
        self.hooks[event] = callback
    end
    A.registerWeatherProfile(key(i), horizontal, stock)
    A.registerWeatherProfile(key(i), vertical, upright)
end
A.registerWeatherProfile(key(1), framed, mainArt)
A.registerWeatherProfile(key(1), framedVertical, uprightArt)
local function binds(i, layout, profile, anchor, w, h)
    local owner, actual, p, width, height, id = A.resolveWeatherProfile(key(i))
    assert(owner == bar[i] and actual == anchor and p == profile and id == layout,
        key(i).." should select the entire "..layout.." canvas")
    assert(math.abs(width-w)<.01 and math.abs(height-h)<.01, "dimensions must be expressed in the parent's units")
end
local function absent(i, why) assert(not A.resolveWeatherProfile(key(i)), why) end
for i=2,8 do
    local b = bar[i]
    if i == 4 or i == 5 then binds(i, vertical, upright, b, 45, 562)
    else binds(i, horizontal, stock, b, 562, 45) end
end
local b, art = bar[1], bar[1].BorderArt
binds(1, framed, mainArt, art, 572, 56)
UIParent.scale = .8
position(b, false, 1.2)
binds(1, framedVertical, uprightArt, art, 55*1.2, 573*1.2)
position(b, true, 1)
local before = changes.actionbar
art:SetAtlas("MySkinBar")
assert(changes.actionbar == before+1)
absent(1, "a replacement atlas needs its own profile")
art:SetAtlas("UI-HUD-ActionBar-Frame")
art.x = art.x + 3
absent(1, "art detached from the grid")
position(b, true, 1)
local oldAnchor = art.GetPoint
art.GetPoint = function() return "CENTER", UIParent, "CENTER", 0, 0 end
absent(1, "a border anchored to another frame must release even before that frame moves")
art.GetPoint = oldAnchor
local offsets = art.GetVertexOffset
art.GetVertexOffset = function(_, i) return i==2 and 4 or 0, 0 end
absent(1, "a warped texture no longer follows the rectangular rail")
art.GetVertexOffset = offsets
before = changes.actionbar
art:SetVertexColor(.8,.8,.8,.6)
art:SetVertexColor(1,1,1,0)
assert(changes.actionbar == before+1)
absent(1, "zero vertex alpha hides the native bar art")
art:SetVertexColor(1,1,1,1)
b.hideBarArt = true
absent(1, "art must be hidden before accepting the bare main bar")
art.visible = false
binds(1, horizontal, stock, b, 562, 45)
b.BorderArt = nil
absent(1, "a replacement main bar without the native texture must not inherit the bare profile")
b.BorderArt = art

-- ExtraBar1 is horizontal in the preset; its actual Edit Mode orientation selects its layout.
local sixth = bar[6]
position(sixth, false, .6)
binds(6, vertical, upright, sixth, 45*.6, 562*.6)
-- An art pack registers its prepared textures once for every matching bar.
-- Capture the Texture API calls so this checks placement in the real playback path.
local phases = {"Interface\\AddOns\\Skycoat\\Media\\SnowLip1.tga"}
local thaw = {"Interface\\AddOns\\Skycoat\\Media\\SnowLip2.tga"}
local top = {depth=2,phases=phases,thaw=thaw,frameSeconds=.5}
local row = {class="snow",top=top}
local column = {class="snow",top=top,left={depth=3,phases=thaw},right={depth=4,phases=phases}}
local function strip(dx,dy)
    return {depth=2,phases=phases,fracture={intact=phases[1],rest=thaw[1],texture=phases[1],
        after=thaw,x=dx,y=dy,seconds=1,fadeSeconds=.2}}
end
local unsafe={class="snowlip",top=strip(0,-2),left=strip(-2,-2),right=strip(-2,0)}
assert(A.registerActionBarPalette(vertical,{unsafe}))
local edgeProfile=select(3,A.resolveWeatherProfile(key(6)))
assert(not edgeProfile.layers[1].fracture and edgeProfile.layers[2].fracture==unsafe.left.fracture
    and not edgeProfile.layers[3].fracture,"flights must stay off the button canvas")
assert(A.registerActionBarPalette(horizontal, {row}))
assert(A.registerActionBarPalette(vertical, {column}))
assert(not A.registerActionBarPalette(vertical, {row}), "a missing side must preserve the previous three-strip profile")
assert(not A.registerActionBarPalette(vertical, {{class="snow",top=top,left=top,right={depth=2,phases={}}}}))
assert(not A.registerActionBarPalette("Unknown", {column}))
stock = select(3, A.resolveWeatherProfile(key(2)))
upright = select(3, A.resolveWeatherProfile(key(6)))
assert(stock and upright and #stock.layers == 1 and #upright.layers == 3)
assert(upright == select(3, A.resolveWeatherProfile(key(5))), "bars five and six should reuse one vertical profile")
assert(upright.layers[1].phases == phases and upright.layers[1].thaw == thaw and upright.layers[1].frameSeconds == .5)
assert(not top.width and not column.layers and not column.left.point, "registration must leave the author's data untouched")
local create = CreateFrame
function CreateFrame(...)
    local frame = create(...)
    local createTexture = frame.CreateTexture
    function frame:CreateTexture(...)
        local texture = createTexture(self, ...)
        local place = texture.SetPoint
        function texture:SetPoint(point, anchor, relative, x, y)
            self.point, self.relative, self.host = point, relative, anchor
            place(self, point, anchor, relative, x, y)
        end
        return texture
    end
    return frame
end
local player = A.newProfilePlayback()
local function play(i, count)
    local host, anchor, profile, width, height = A.resolveWeatherProfile(key(i))
    assert(player:bind(host,anchor,profile,width,height))
    player:setClass("snow", 1, 0, false)
    assert(player.used == count)
    for n, texture in ipairs(player.frame.textures) do assert(texture.shown == (n <= count)) end
    assert(player.frame:GetParent() == UIParent and player.frame.anchor == anchor)
    assert(player.frame.mouse == false and player.frame.wheel == false)
    return player.frame.textures
end
local function placed(tex, point, relative, x, y, w, h, path)
    assert(tex.shown and tex.path == path and tex.point == point and tex.relative == relative and tex.host == player.frame)
    assert(math.abs(tex.x-x)<.01 and math.abs(tex.y-y)<.01 and math.abs(tex.w-w)<.01 and math.abs(tex.h-h)<.01)
end
local pieces = play(2, 1)
placed(pieces[1], "BOTTOMLEFT", "TOPLEFT", 0, 0, 562, 2, "SnowLip1")
pieces = play(6, 3)
placed(pieces[1], "BOTTOMLEFT", "TOPLEFT", -3*.6, 0, 52*.6, 2*.6, "SnowLip1")
placed(pieces[2], "TOPRIGHT", "TOPLEFT", 0, 0, 3*.6, 562*.6, "SnowLip2")
placed(pieces[3], "TOPLEFT", "TOPRIGHT", 0, 0, 4*.6, 562*.6, "SnowLip1")
-- Short rows and complete grids require their own layout ID. Even a matching
-- outer rectangle cannot select an unrelated palette (e.g. a partial last row).
local function grid(b, isRow, count, lines, padding, w, h, scale)
    b.numButtonsShowable, b.numRows, b.buttonPadding = count, lines, padding
    position(b,isRow,scale,w,h)
end
local short = horizontal.."-6x1-P2"
grid(bar[3], true, 6, 1, 2, 280, 45, 1.2)
absent(3, "six icons may not stretch the default twelve-icon artwork")
assert(A.registerActionBarPalette(short, {row}))
placed(play(3,1)[1], "BOTTOMLEFT", "TOPLEFT", 0, 0, 280*1.2, 2*1.2, "SnowLip1")
assert(select(6,A.resolveWeatherProfile(key(3))) == short)
assert(A.registerActionBarPalette(short,nil))
absent(3, "removing the six-icon artwork releases only its own layout")
local packed = vertical.."-2x3-P4"
grid(bar[5], false, 6, 2, 4, 94, 143, .7)
absent(5, "a two-column bar needs matching art")
assert(A.registerActionBarPalette(packed, {column}))
local rails = play(5,3)
placed(rails[1], "BOTTOMLEFT", "TOPLEFT", -3*.7, 0, 101*.7, 2*.7, "SnowLip1")
placed(rails[2], "TOPRIGHT", "TOPLEFT", 0, 0, 3*.7, 143*.7, "SnowLip2")
placed(rails[3], "TOPLEFT", "TOPRIGHT", 0, 0, 4*.7, 143*.7, "SnowLip1")
grid(bar[5], false, 6, 2, 2, 92, 139, .7)
absent(5, "a different icon padding needs its own profile")
local twoRows = framed.."-6x2-P4"
b.hideBarArt, art.visible = false, true
grid(b, true, 12, 2, 4, 290, 94, .8)
assert(A.registerActionBarPalette(twoRows, {row}))
placed(play(1,1)[1], "BOTTOMLEFT", "TOPLEFT", 0, 0, 300*.8, 2*.8, "SnowLip1")
assert(select(6,A.resolveWeatherProfile(key(1))) == twoRows)
b.numButtonsShowable = 11
absent(1, "an eleven-button partial row has the same bounds as two rows of six")
for _, invalid in ipairs({"-3x1-P2", "-12x2-P2", "-1x6-P2", "-06x1-P2", "-6x1-P0", "-6x1-P11", "-12x1-P2"}) do
    assert(not A.registerActionBarPalette(horizontal..invalid, {row}), invalid)
end
-- All metadata and the measured bounds of a square stay equal when the user
-- switches from horizontal to vertical, except for the actual orientation.
local square = horizontal.."-3x3-P2"
local squareProfile = {width=139,height=139,layers=stock.layers}
A.registerWeatherProfile(key(7),square,squareProfile)
grid(bar[7], true, 9, 3, 2, 139, 139, 1)
binds(7,square,squareProfile,bar[7],139,139)
bar[7].isHorizontal = false
before = changes.actionbar7
bar[7]:UpdateSystemSettingOrientation()
assert(changes.actionbar7 == before, "leave Edit Mode setters alone, use the layout event")
absent(7, "the horizontal square's artwork must release on a vertical square")
CreateFrame = create
assert(A.registerActionBarPalette(framed, {row}) and not A.hasWeatherProfile("actionbar2",framed))
assert(A.registerActionBarPalette(framed, nil) and not A.hasWeatherProfile("actionbar",framed))
local function reject(field, value)
    local old = sixth[field]
    sixth[field] = value
    absent(6, field)
    sixth[field] = old
    binds(6, vertical, upright, sixth, 45*.6, 562*.6)
end
local secret = {}
issecretvalue = function(value) return rawequal(value, secret) end
local previousAPI = C_ActionBar
C_ActionBar = {HasOverrideActionBar=function() return secret end}
assert(rawequal(A.specialActionMode(),true),"a restricted action mode must suspend ordinary bar art with a public result")
C_ActionBar = previousAPI
reject("isHorizontal", secret)
reject("numRows", 2)
reject("buttonTemplate", "OtherSkin")
reject("numButtonsShowable", 8)
reject("buttonPadding", 6)
reject("parent", bar[2])
reject("visible", false)
reject("forbidden", true)
reject("h", sixth.h+4)
sixth.Selection.visible = true
absent(6, "Edit Mode selection covers the bar")
sixth.Selection.visible = false
InputUtil = {IsGamepadUIEnabled=function() return true end}
absent(6, "gamepad uses a separate action bar")
InputUtil = nil
before = changes.actionbar6
for i=9,0,-1 do sixth:SetAlpha(i/10) end
assert(changes.actionbar6 == before+1, "only the visibility threshold invalidates a fading bar")
absent(6, "invisible bars sleep")
sixth:SetAlpha(1)
assert(changes.actionbar6 == before+2)

FlareUI = {ActionBars={Init=function() end}, db={profile={actionbars={enabled=true}}}}
binds(6, vertical, upright, sixth, 45*.6, 562*.6)
A.addonModuleLoaded("FlareUI")
FlareUI.db.profile.actionbars.enabled = false
binds(6, vertical, upright, sixth, 45*.6, 562*.6)
FlareUI.db.profile.actionbars.enabled = true
before = changes.actionbar6
FlareUI.ActionBars:Init()
assert(changes.actionbar6 == before+1, "late FlareUI initialization must retire the native profile")
absent(6, "FlareUI owns these Blizzard buttons")
FlareUI.db.profile.actionbars.enabled = false
FlareUI.ActionBars.CooldownHooked = true
MultiBar5Button1 = setmetatable({}, {__index=forbiddenRead})
absent(6, "FlareUI's permanent skin hooks can outlast the saved preference")
MultiBar5Button1, FlareUI = nil, nil
local day = {ns={Bars={Build=function(self) self.built = true end}}}
DaylightUI = {GetModule=function(_, name) assert(name == "ActionBars"); return day end}
A.addonModuleLoaded("DaylightUI_ActionBars")
day.ns.Bars.built = true
binds(6, vertical, upright, sixth, 45*.6, 562*.6)
A.addonModuleLoaded("DaylightUI")
absent(6, "a DaylightUI module can load before its core")
day.ns.Bars.built = false
binds(6, vertical, upright, sixth, 45*.6, 562*.6)
before = changes.actionbar6
day.ns.Bars:Build()
assert(changes.actionbar6 == before+1)
absent(6, "DaylightUI parks native action bars when its bars are built")
DaylightUI = nil
A.registerWeatherTarget(key(6), function() end)
before = changes.actionbar6
sixth.hooks.OnHide(sixth)
assert(changes.actionbar6 == before, "explicit providers silence native bar hooks")
assert(A.registerActionBarPalette(vertical, nil))
for i=1,8 do assert(not A.hasWeatherProfile(key(i),vertical) and A.hasWeatherProfile(key(i),horizontal)) end
assert(blockedReads == 0)
print("Prepared horizontal and vertical action bars resolve one complete canvas without slot geometry.")
