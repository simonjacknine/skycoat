local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true)
local driver=A.profileRenderer
local key="minimapHeader"
local bar=MinimapCluster.ZoneTextButton
local art=bar.StateTexture
local parent,anchor,profile,w,h=A.resolveWeatherProfile(key)
assert(parent==bar and anchor==art and w==152 and h==23,"missing independently anchored zone bar")
local function reject(obj,k,v)
    local old=obj[k]
    obj[k]=v
    assert(not A.resolveWeatherProfile(key),"misplaced snow on changed header "..k)
    assert(A.resolveWeatherProfile("minimap")==MinimapBackdrop,"header rejected a valid ring")
    obj[k]=old
end
reject(bar,"point","BOTTOM")
reject(bar,"w",170)
reject(art,"atlas","other")
reject(art,"visible",false)
reject(art,"forbidden",true)
reject(art,"x",253)
reject(MinimapZoneText,"h",18)
for _,scale in ipairs({.75,1}) do
    UIParent.scale=scale
    assert(A.resolveWeatherProfile(key)==bar)
end
assert(driver:isBound(key) or driver:bind(key,true))
assert(driver:isBound("minimap") or driver:bind("minimap",true))
local panel
for _,g in ipairs(groups) do if g.texture.owner.parent==bar then panel=g.texture.owner end end
assert(panel and not panel.mouse and not panel.wheel,"header must not intercept clicks")
local function visible(id)
    for _,t in ipairs(panel.textures) do
        if t.shown and t.path:find("/Header"..id,1,true) then return t end
    end
end
local s=A.newWeatherState(6257)
local now=GetTime()+10
local function step()
    now=now+.25
    driver:update(s,now,now,true,1)
    assert(driver.nextDue==math.huge)
end
s.kind,s.surfaceC,s.frost="clear",-12,1
step()
assert(visible("I01Full") and visible("I03Full") and not visible("S02"))
s.kind,s.fall,s.snow="snow",1,.32
step()
assert(visible("S02Grow3") and visible("I03Full"),"fresh snow reset the existing dry fringe")
s.frost=.32
step()
assert(visible("S02Grow3") and visible("I03Grow"))
s.snow,s.frost=1,1
step()
assert(visible("S02Full") and visible("I03Full"))
s.kind,s.fall="clear",0
step()
assert(visible("S02Full") and not visible("R04"))
s.kind,s.surfaceC,s.melt,s.snow,s.frost,s.thawFilm="indoors",12,.7,.5,.5,.4
step()
assert(visible("R05Thaw5") and visible("I03Thaw") and visible("R04") and visible("R03"))
s.snow,s.melt,s.frost,s.thawFilm=0,0,0,0
step()
assert(driver:visibleRegionCount(key)==0)
-- Exercise real weather inputs, including a cold pause and a change to rain.
s=A.newWeatherState(6257)
local function weather(kind,temp,seconds)
    for _=1,seconds*4 do
        A.advanceWeather(s,0,kind,3,1,.25,false,temp)
        step()
    end
end
weather("snow",-12,110)
local cover=s.coverSeed
assert(visible("S02Full") and visible("I03Full"))
weather("clear",-12,60)
assert(s.coverSeed==cover and visible("S02Full") and not visible("R04"))
weather("rain",18,16)
assert(visible("R05Thaw") and visible("R03") and visible("R04"))
weather("clear",18,260)
assert(driver:visibleRegionCount(key)==0)
C.command("module minimap off")
C.run(.25)
assert(not driver:isBound(key) and not driver:isBound("minimap"))
C.command("module minimap on")
C.run(.25)
assert(driver:isBound(key) and driver:isBound("minimap"))
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
C.event("CVAR_UPDATE","rotateMinimap")
C.run(.25)
assert(not driver:isBound(key) and not driver:isBound("minimap"),"header survived a rotating layout")
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame"
C.event("CVAR_UPDATE","rotateMinimap")
C.run(.25)
assert(driver:isBound(key) and driver:isBound("minimap"))

-- Camelot reapplies the same atlas on every hover and press. In combat
-- an unnecessary layout invalidation would remove the entire snow layer.
function hooksecurefunc(region,method,listener)
    local original=region[method]
    region[method]=function(...)
        original(...)
        listener(...)
    end
end
function art:SetAtlas(value) self.atlas=value end
assert(A.resolveWeatherProfile(key)==bar)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
art:SetAtlas("ui-hud-minimap-header-button")
assert(driver:isBound(key),"hover removed the winter header in combat")
art:SetAtlas("unrecognized-artwork")
assert(not driver:isBound(key) and driver:isBound("minimap"))
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.25)
assert(not driver:isBound(key))
art:SetAtlas("ui-hud-minimap-header-button")
C.run(.25)
assert(driver:isBound(key))
print("Minimap header follows the fixed ring, tolerates hover in combat and drains independently.")
