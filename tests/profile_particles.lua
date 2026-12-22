local C,A,groups=dofile("tests/player_winter_fixture.lua")(6257)
local api=SkycoatWeatherProfiles
assert(type(api.RegisterParticleClass)=="function","missing weather particle contract")

-- One registered emitter can use any measured signal, including custom ones.
local channels={rain="rain",storm="charge",snow="fall",wind="wind",sand="blow",
    fog="mist",frost="frost",dew="wet",clear="drain",indoors="drain",pollen="grains"}
api.RegisterParticleClass({id="spray",label="Spray",signals=channels})
local classes={}
for _,def in ipairs(A.profileClasses) do classes[def.id]=def end
local spray=classes.spray
for kind,signal in pairs(channels) do
    assert(spray.sample({kind=kind,[signal]=.625})==.625)
    assert(spray.sample({kind=kind})==0)
end
assert(spray.sample({kind="unknown",rain=1})==0)
assert(not pcall(api.RegisterParticleClass,{id="bad",label="Bad",material="absent",signals=channels}))

local driver=A.profileRenderer
assert(driver:isBound("player") or driver:bind("player",true))
local panel=groups[1].texture.owner
local function active(id,owner)
    for _,g in ipairs(groups) do
        local t=g.texture
        if t.owner==(owner or panel) and t.shown and t.path and t.path:match("/"..id.."$") then return g end
    end
end
local s=A.newWeatherState(6257)
local now=GetTime()+10
local function draw(rate,sample)
    now=now+.25
    driver:update(s,now,now,sample~=false,rate or 1)
    assert(driver.nextDue==math.huge,"native particles woke the Lua motion driver")
end
local function idle()
    assert(not active("S04Arc") and not active("S04Rail") and not active("I04Chips"))
end
s.kind,s.surfaceC,s.snow,s.frost="clear",-12,1,1
draw()
idle()
s.kind,s.snow,s.fall="snow",.08,1
draw()
assert(active("I04Chips") and not active("S04Arc") and not active("S04Rail"),
    "new flakes should only dislodge chips from the mature fringe")
s.frost=.08
draw()
idle()
s.snow,s.frost=1,1
draw()
local arc,rail,ice=assert(active("S04Arc")),assert(active("S04Rail")),assert(active("I04Chips"))
assert(arc.playing and rail.playing and ice.playing and arc.FlipBook.duration~=rail.FlipBook.duration)
assert(arc.texture.x<0 and rail.texture.x>150 and ice.texture.y< -50)
local total=#groups
local mass,seed=s.snow,s.coverSeed
local plays=arc.plays+rail.plays+ice.plays
for _,g in ipairs({arc,rail,ice}) do
    assert(g.scripts.OnLoop and not g.scripts.OnUpdate)
    local rate=g.rate
    g.scripts.OnLoop(g)
    assert(g.rate>0 and g.rate~=rate)
end
local arcRate,railRate,iceRate=arc.rate,rail.rate,ice.rate
for _=1,100 do draw() end
assert(#groups==total and arc.plays+rail.plays+ice.plays==plays)
assert(arc.rate==arcRate and rail.rate==railRate and ice.rate==iceRate)
assert(s.snow==mass and s.coverSeed==seed)
draw(0)
assert(not arc.playing and not rail.playing and not ice.playing)
draw(2)
assert(arc.playing and rail.playing and ice.playing)
assert(arc.rate==2*arcRate and rail.rate==2*railRate and ice.rate==2*iceRate)
SkycoatDB.fractures=false
-- Even before the next category tick, a switch must immediately hide the chips.
driver:update(s,now,now,false,2)
assert(not active("I04Chips") and active("S04Arc"))
SkycoatDB.fractures=true
driver:update(s,now,now,false,2)
assert(active("I04Chips"))
A.setProfileClassEnabled("snow",false)
assert(not active("S04Arc") and not active("S04Rail"))
A.setProfileClassEnabled("snow",true)
draw()
assert(active("S04Arc"))
A.setProfileClassEnabled("icefringe",false)
assert(not active("I04Chips"))
A.setProfileClassEnabled("icefringe",true)
draw()
assert(active("I04Chips"))
A.setProfileClassEnabled("snowslide",false)
assert(not active("S04Arc") and active("I04Chips"))
A.setProfileClassEnabled("snowslide",true)
s.kind,s.fall="clear",.7
draw()
idle()
s.kind,s.wind="wind",.9
draw()
assert(active("S04Rail") and active("I04Chips"))
s.kind,s.melt,s.surfaceC="indoors",.75,10
draw()
assert(active("S04Arc") and active("I04Chips"))
s.snow,s.frost=0,0
draw()
idle()
s.kind,s.surfaceC,s.fall,s.snow,s.frost="snow",-12,1,1,1
draw()
panel:Hide()
assert(not arc.playing and not rail.playing and not ice.playing)
panel:Show()
panel.scripts.OnShow()
assert(arc.playing and rail.playing and ice.playing)
driver:clear()
idle()

-- Second native profile. The fixed ring may not claim the rotating layout.
local host,compass=MinimapBackdrop,MinimapCompassTexture
for _,r in ipairs({MinimapCluster.MinimapContainer,host,compass,MinimapCompassTextureUnderlay}) do
    r.w,r.h=253,253
end
C_Texture.GetAtlasInfo=function() return {width=253,height=253} end
assert(driver:bind("minimap",true))
draw()
local ring=groups[#groups].texture.owner
assert(ring~=panel and not ring.mouse and not ring.wheel)
assert(active("RingLeft",ring) and active("RingRight",ring))
A.setProfileClassEnabled("snow",false)
assert(not active("RingLeft",ring) and not active("RingRight",ring))
-- The new precipitation and ice layers have their own controls.
assert(active("S01",ring) and driver:hasSubscribers())
A.setProfileClassEnabled("snow",true)
draw()
assert(active("RingLeft",ring))
s.kind="clear"
draw()
assert(not active("RingLeft",ring))
compass.atlas="UI-HUD-Minimap-Frame-Pointer"
driver:bind("minimap",true)
assert(not driver:isBound("minimap") and not driver:hasSubscribers())

-- One class sample drives two simultaneous native layouts and four loops.
compass.atlas="UI-HUD-Minimap-Frame"
C,A,groups=dofile("tests/player_winter_fixture.lua")(6257,true)
driver=A.profileRenderer
assert(driver:isBound("player") or driver:bind("player",true))
assert(driver:isBound("minimap") or driver:bind("minimap",true))
s.kind="snow"
draw()
local samples,writes,restarts=0,0,0
for _,def in ipairs(A.profileClasses) do
    if def.id=="snowslide" then
        local sample=def.sample
        def.sample=function(state) samples=samples+1; return sample(state) end
    end
end
A.countBenchmark=function(name,n)
    if name=="Profile texture assignments" or name=="Profile playback updates" then writes=writes+n end
end
for _,g in ipairs(groups) do restarts=restarts-g.plays end
for _=1,1200 do draw() end
for _,g in ipairs(groups) do restarts=restarts+g.plays end
assert(samples==1200 and writes==0 and restarts==0)
print("Particles: 2 layouts, 1200 stable samples, one snow-slide sample per step, zero playback updates or restarts.")
