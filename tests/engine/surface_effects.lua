-- Local preferences change the exposed bank without changing shared weather.
local C,A,groups=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
C.verticalBars(true)
C.command("test day sandstorm heavy")
C.run(.5,60)
local driver,panels=A.profileRenderer,C.actionPanels()
local s=A.newWeatherState(6257)
s.kind,s.blow,s.dust,s.snow,s.wind,s.surfaceC="wind",.6,.4,1,1,-10
local now=GetTime()+10
local function draw(sample)
    now=now+.25
    driver:update(s,now,now,sample==true,1)
end
local function lanes(key,sand,snow)
    local grains,slides,air=0,0,0
    for _,g in ipairs(groups) do
        local t=g.texture
        if t.owner==panels[key] and g.playing then
            if t.path:find("FlankD01",1,true) then grains=grains+1
            elseif t.path:find("Sand/",1,true) then air=air+1
            elseif t.path:find("Slide",1,true) then slides=slides+1 end
        end
    end
    assert(air==1 and grains==sand and slides==snow,key.." air "..air.." grains "..grains.." slides "..slides)
end
draw(true)
lanes("actionbar2",0,2)
A.setSurfaceEffectEnabled("actionbar2","snow",false)
draw()
lanes("actionbar2",2,0)
lanes("actionbar3",0,2)
assert(not A.surfaceEffectEnabled("actionbar2","snowslide"))
s.sandOnTop=true
draw(true)
A.setSurfaceEffectEnabled("actionbar3","sand",false)
draw()
lanes("actionbar3",0,2)
lanes("actionbar2",2,0)
local observed=C.observeProfiles(A)
for _=1,120 do draw(true) end
observed.stop()
assert(observed.updates==0 and observed.assignments==0 and driver.nextDue==math.huge)
A.setProfileClassEnabled("snow",false)
draw()
lanes("actionbar3",0,0)
A.setProfileClassEnabled("snow",true)
draw()
lanes("actionbar3",0,2)
A.resetSurfaceEffects()
draw()
lanes("actionbar3",2,0)
assert(not SkycoatDB.surfaceEffects)
print("Local material choices preserve airborne gusts, exposed banks and steady deadlines.")

-- A palette can bind before its shared particle pack registers. Recompute
-- both parent visibility and the exposed-material mix at registration.
local api=SkycoatWeatherProfiles
local function row(id)
    return {class=id,point="TOP",relativePoint="TOP",x=0,y=0,width=80,height=10,
        phases={"Interface\\AddOns\\Skycoat\\Media\\Dust.tga"}}
end
local function bind(key,hidden)
    local f=C.native(UIParent,"Frame",10,10,180,30)
    api.RegisterTarget(key,function() return "Bank",f,f,180,30 end)
    api.RegisterProfile(key,"Bank",{width=180,height=30,layers={row("snow"),row("sand"),row("snowdust")}})
    A.setSurfaceEffectEnabled(key,hidden,false)
    assert(driver:bind(key,true))
    return driver:boundPlayback(key).classes.snowdust[1]
end
local bare=bind("bare","snow")
local exposed=bind("exposed","sand")
api.RegisterParticleClass({id="snowdust",label="Snow dust",material="snow",signals={wind="wind"}})
draw(true)
assert(not A.surfaceEffectEnabled("bare","snowdust") and not bare.shown,"late particles ignored their parent")
assert(exposed.shown,"late particles ignored exposed snow")
A.resetSurfaceEffects("exposed")
draw()
assert(not exposed.shown,"reset did not restore the layer above the snow")
print("Late particle classes inherit local material choices on already prepared surfaces.")

-- Third-party callbacks retain their public signature and one event clock.
local advances,samples=0,0
api.RegisterClass({id="blizzard",label="Blizzard",particle=true,material="snow",category="fast",
    companion="sand",
    sample=function(state,...)
        assert(select("#",...)==0)
        samples=samples+1
        return 1,false
    end,
    advance=function() advances=advances+1 end})
for i=1,2 do
    local f=C.native(UIParent,"Frame",100,200,180,30)
    local key="hud"..i
    api.RegisterTarget(key,function() return "HUD",f,f,180,30 end)
    api.RegisterProfile(key,"HUD",{width=180,height=30,layers={row("blizzard")}})
    if i==1 then A.setSurfaceEffectEnabled(key,"sand",false) end
    assert(driver:bind(key,true))
end
A.advanceProfileEvents(s,1,1,0)
draw(true)
assert(advances==1 and samples==1,"duplicated the external event clock or changed the public sample arguments")
