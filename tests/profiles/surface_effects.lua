-- One external surface owns the last subscription to a cold FlipBook.
local C=dofile("tests/client.lua")
local materials={cold={["Test/DelayedRain"]=true}}
dofile("tests/fixtures/native_flight_fixture.lua")(nil,materials)
local A=C.load()
local driver=A.profileRenderer
local key="singlePanel"
local host=C.native(UIParent,"Frame",0,0,180,30)
local api=SkycoatWeatherProfiles
api.RegisterTarget(key,function() return "Narrow",host,host,180,30 end)
api.RegisterProfile(key,"Narrow",{width=180,height=30,layers={{
    class="rain",point="TOP",relativePoint="TOP",x=0,y=0,width=180,height=20,
    phases={"Interface\\AddOns\\Skycoat_Palettes\\Media\\Test\\DelayedRain.blp"},
    loop={columns=4,rows=4,frames=16,seconds=1},
}}})
local timer
C_Timer={After=function(seconds,callback)
    assert(not timer and seconds>0)
    timer=callback
end}
assert(driver:bind(key,true))
local view=driver:boundPlayback(key)
local rain=view.classes.rain[1]
local state=A.newWeatherState(6257)
state.kind,state.rain="rain",1
driver:update(state,1,1,true,1)
assert(timer and not rain.repeatGroup.playing and driver:hasSubscribers())
A.setSurfaceEffectEnabled(key,"rain",false)
assert(not driver:hasSubscribers() and driver.nextDue==math.huge)
materials.cold["Test/DelayedRain"]=nil
local publish=timer
timer=nil
publish()
assert(not timer and not rain.texture.shown and not rain.repeatGroup.playing,"late rain returned after disable")
local calls=C.observeProfiles(A)
driver:update(state,2,2,true,1)
assert(calls.samples==0 and calls.updates==0 and calls.assignments==0)
A.resetSurfaceEffects(key)
driver:update(state,3,3,false,1)
assert(driver:boundPlayback(key)==view and calls.resolutions==0)
assert(rain.texture.shown and rain.repeatGroup.playing and rain.repeatGroup.starts==1)
calls.stop()
print("Disabling the last surface cancels pending rain and retires its subscriber until reset.")

-- Switching off an icicle mid-flight must not replay it on reactivation.
C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,false,true)
driver=A.profileRenderer
assert(driver:bind("player",true))
assert(driver:bind("target",true))
local tip=driver:boundPlayback("player").classes.icicle[1]
local other=driver:boundPlayback("target").classes.icicle[1]
state=A.newWeatherState(6257)
state.kind,state.surfaceC,state.snow,state.icicle="snow",-14,1,1
driver:update(state,1,1,true,1)
state.icicle,state.icicleBreaks=.04,1
driver:update(state,2,2,true,1)
assert(tip.flight.group.playing and other.flight.group.playing)
A.setSurfaceEffectEnabled("player","icicle",false)
assert(not tip.shown and not tip.flight.shown and not tip.flight.group.playing)
tip.flight.group.scripts.OnFinished()
assert(not tip.shown and not tip.texture.shown)
assert(other.flight.shown and other.flight.group.playing)
A.resetSurfaceEffects("player")
driver:update(state,3,3,false,1)
assert(tip.shown and tip.path==tip.split.rest and tip.flight.group.starts==1)
assert(other.flight.group.playing and other.flight.group.starts==1)
print("A retired icicle stays hidden on late completion and never replays on reset.")

-- An embedded plate can stop breaking without hiding its parent glaze.
state=A.newWeatherState(6257)
state.kind,state.surfaceC,state.ice,state.iceplateStage="clear",-12,1,"armed"
driver:update(state,4,4,true,1)
local player=driver:boundPlayback("player")
local plate=player.classes.glaze[2]
state.surfaceC,state.ice,state.melt=9,.99,.5
A.advanceProfileEvents(state,.1)
driver:update(state,5,5,true,1)
assert(plate.flight.shown and plate.flight.group.playing)
A.setSurfaceEffectEnabled("player","iceplate",false)
assert(not plate.flight.shown and not plate.flight.group.playing)
driver:update(state,6,6,false,1)
assert(plate.shown and plate.path~=plate.split.rest and not plate.flight.shown)
assert(A.surfaceEffectEnabled("player","glaze"))
A.resetSurfaceEffects("player")
driver:update(state,7,7,false,1)
assert(not plate.flight.shown and plate.flight.group.starts==1)

-- Hiding the sideways shower restores the full straight shower only here.
state=A.newWeatherState(6257)
state.kind,state.charge,state.rain="storm",1,1
driver:update(state,8,8,true,1)
local target=driver:boundPlayback("target")
local function shower(view)
    local rain=view.classes.rain[1]
    assert(rain.shown and rain.repeatGroup.playing)
    return rain.texture.alpha
end
local faint=shower(target)
assert(faint<.25 and shower(player)==faint)
A.setSurfaceEffectEnabled("player","storm",false)
driver:update(state,9,9,false,1)
assert(shower(player)==1 and shower(target)==faint)
A.resetSurfaceEffects("player")
driver:update(state,10,10,false,1)
assert(shower(player)==faint)
print("Embedded plate fractures and the rain mix follow per-frame controls.")
