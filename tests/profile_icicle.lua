-- A paired pendant and shard share a fixed authored origin. The test only
-- supplies WoW's native animation API; fracture, scheduling and pooling are real.
local C = dofile("tests/client.lua")
SkycoatDB = {effekt=3}
local base = "Interface\\AddOns\\Skycoat\\Media\\"
local fall = {x=2, y=-24, seconds=.8, fadeSeconds=.2, texture=base.."Shard.tga"}
local function pendant(x)
    return {class="icicle", phases={base.."Growing.tga",base.."Mature.tga"},
        point="TOP", relativePoint="BOTTOM", x=x, y=-2, width=5, height=9, fall=fall}
end
local profile = {width=100, height=20, layers={pendant(-20), pendant(20)}}
local groups = {}
local function animation()
    return {SetOrder=function(self, order) self.order=order end,
        SetDuration=function(self, v) self.duration=v end, SetStartDelay=function(self,v) self.delay=v end,
        SetOffset=function(self,x,y) self.x,self.y=x,y end,
        SetFromAlpha=function(self,v) self.start=v end, SetToAlpha=function(self,v) self.finish=v end,
        SetSmoothing=function(self,v) self.smoothing=v end}
end
local function newGroup(texture)
    local group = {texture=texture, plays=0, scripts={}}
    function group:CreateAnimation(kind) self[kind]=animation(); return self[kind] end
    function group:SetScript(k, f) self.scripts[k]=f end
    function group:SetAnimationSpeedMultiplier(v) self.rate=v end
    function group:Play() self.plays=self.plays+1; self.playing=true end
    function group:Stop() self.playing=false end
    function group:Pause() self.playing=false end
    groups[#groups+1]=group
    return group
end
local makeFrame = CreateFrame
function CreateFrame(...)
    local frame = makeFrame(...)
    local make = frame.CreateTexture
    function frame:CreateTexture(...)
        local texture = make(self,...)
        texture.CreateAnimationGroup = newGroup
        return texture
    end
    return frame
end

local A=C.load()
local driver=A.profileRenderer
local originalResolver=A.resolveWeatherProfile
local host = C.native(UIParent, "Frame", 400,200,100,20)
local scale=1
A.resolveWeatherProfile=function() return host,host,profile,100*scale,20*scale,"profile" end
assert(driver:bind("test",true))
assert(#groups==2,"each authored pendant needs its own reusable native fall")
local s={seed=123, episode=1, surfaceC=-8, cold=1, ice=.7, frost=.7, rain=.7, fall=.8}
local now=0
local function draw(rate)
    now=now+.2
    driver:update(s, now, now, true, rate==nil and 1 or rate)
end
local function growUntilFracture()
    local before=s.icicleBreaks or 0
    for _=1,2000 do
        A.advanceProfileEvents(s,.1)
        if (s.icicleBreaks or 0)>before then return end
        draw()
    end
    error("frozen moisture never fractured its hanging icicle")
end
-- Only a previously frozen pendant supplies liquid when warm. It should not
-- need current rain, attached old runoff routes or a visible falling sprite.
local thawState={seed=123,kind="clear",icicle=.5,surfaceC=10}
local water=A.advanceProfileEvents(thawState,1)
assert(type(water)=="number" and water>0 and thawState.icicle>0 and thawState.icicle<.5,
    "warming an isolated icicle must feed its lost mass into meltwater")
local function forbid() error("running animation inspected or moved its native anchor") end
host.GetRect,host.GetCenter=forbid,forbid
draw()
growUntilFracture()
local canvas=C.frames[#C.frames]
assert(not canvas.mouse and not canvas.wheel)
for _,group in ipairs(groups) do assert(group.plays==0 and not group.texture.shown) end
draw(2)
for _,group in ipairs(groups) do
    assert(group.plays==1 and group.playing and group.rate==2 and group.texture.shown)
    assert(group.Translation.x==2 and group.Translation.y==-24 and group.Translation.duration==.8)
    assert(group.Alpha.order==group.Translation.order and math.abs(group.Alpha.delay-.6)<1e-8
        and group.Alpha.duration==.2 and group.Alpha.start==1 and group.Alpha.finish==0)
    assert(group.texture.path=="Shard")
end
assert(driver.nextDue==math.huge,"native flights must not subscribe to Lua motion ticks")
draw(0)
assert(not groups[1].playing and groups[1].texture.shown,"speed zero pauses the native flight")
draw(.5)
assert(groups[1].playing and groups[1].rate==.5)
groups[1].scripts.OnFinished(groups[1])
assert(not groups[1].texture.shown and groups[2].texture.shown)
s.episode=2
draw()
assert(not groups[2].playing and not groups[2].texture.shown,"weather change must release the old flight")
growUntilFracture()
draw()
assert(groups[1].texture.shown)
A.setProfileClassEnabled("icicle",false)
for _,group in ipairs(groups) do assert(not group.playing and not group.texture.shown) end
assert(not A.advanceProfileEvents,"a disabled class consumed model work")
A.setProfileClassEnabled("icicle",true)
draw()
assert(not groups[1].texture.shown,"enabling a class replayed an old fracture")
-- At a slow material cadence a fracture can be sampled while paused before
-- another draw is due. Resuming must wait for the next new fracture.
A.setProfileCadenceHz("material",1)
local beforePause=groups[1].plays
s.icicleBreaks=s.icicleBreaks+1
draw(0)
for _=1,5 do draw(1) end
assert(groups[1].plays==beforePause,"resuming replayed a fracture from paused motion")
A.setProfileCadenceHz("material",10)
scale=.75
host.scale=.75
assert(driver:bind("test",true))
assert(#groups==2 and groups[1].Translation.y==-18,"resizing must reuse and scale the flight path")
draw()
growUntilFracture()
draw()
assert(groups[1].texture.shown)
canvas:Hide()
assert(not groups[1].playing and not groups[1].texture.shown,"hiding the host must retire native work")
driver:clear()
assert(not A.advanceProfileEvents)
-- A rejected hanging texture must not emit a visible disconnected shard.
host.scale=1
scale=1
local missing=pendant(0)
missing.phases={base.."Missing.tga"}
profile={width=100,height=20,layers={missing}}
local hanging=canvas.textures[1]
local loadTexture=hanging.SetTexture
hanging.SetTexture=function() return false end
s.icicle,s.icicleBreaks,s.episode=.8,10,3
assert(driver:bind("test",true))
canvas:Show()
canvas.scripts.OnShow(canvas)
draw()
assert(not hanging.shown)
s.icicle,s.icicleBreaks=.01,11
draw()
assert(not groups[1].texture.shown,"a refused pendant texture emitted a disconnected shard")
hanging.SetTexture=loadTexture
driver:unbind("test")
-- A left-hand XP layout must also protect the seam during the native fall.
local across=pendant(45)
across.fall={x=10,y=-5,seconds=.5,fadeSeconds=.2}
profile={width=100,height=20,layers={across}}
A.resolveWeatherProfile=function() return host,host,profile,100,20,"left","LEFT" end
assert(not driver:bind("test",true),"an authored flight crossed the reserved XP half")
-- Exercise the normal addon entry point and both clocks, starting without ice.
A.resolveWeatherProfile=originalResolver
local liveHost=C.native(UIParent,"Frame",300,300,100,20)
local api=SkycoatWeatherProfiles
api.RegisterTarget("nativeFall",function() return "one",liveHost,liveHost,100,20 end)
api.RegisterProfile("nativeFall","one",{width=100,height=20,layers={pendant(0)}})
C.command("test night snow heavy")
C.run(2,30)
local normal=groups[#groups]
assert(A.runtime.sim.icicle>0 and normal.plays==0,"a cold surface should hold a growing, stationary pendant")
for _=1,1000 do
    C.advance(1/30)
    if normal.playing then break end
end
assert(normal.playing and normal.plays==1,"the live addon driver never delivered the fracture")
C.command("speed 0")
assert(not normal.playing and normal.texture.shown)
C.command("speed 200")
assert(normal.playing and normal.rate==2)
C.command("motion reduced")
assert(not normal.playing and not normal.texture.shown,"reduced motion should retire an in-flight shard")
C.command("motion normal")
assert(not normal.playing and not normal.texture.shown,"normal motion must wait for the next fracture")
C.command("off")
assert(not normal.playing and not normal.texture.shown and not A.advanceProfileEvents)
print("Prepared icicles grow, fracture and fade using pooled native animations at both scales.")
