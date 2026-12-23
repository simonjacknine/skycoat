local C=dofile("tests/client.lua")
local A={}
for _,name in ipairs({"Live","Scene","Model","ProfileGeometry","ProfileBindings","ProfileClasses","ProfileTextures","ProfileMotion","ProfilePlayback","ProfileDriver"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end
SkycoatDB={effekt=1,blitz=true}
local base="Interface\\AddOns\\Skycoat\\Media\\"
local function layer(class,first,second)
    return {class=class,point="TOP",relativePoint="TOP",x=0,y=0,width=80,height=10,
        phases={base..first..".tga",base..second..".tga"}}
end
local rain=layer("rain","Near","Far")
rain.frameSeconds=.25
local extra=layer("sand","A","B")
extra.minEffect=3
local snow=layer("snow","Trace","Bank")
snow.thaw={base.."Slush.tga",base.."WetBank.tga"}
local lightning=layer("lightning","Flash1","Flash2")
lightning.frameSeconds=.1
local profile={width=100,height=40,layers={rain,snow,lightning,extra}}
local host=C.native(UIParent,"Frame",0,0,100,40)
A.resolveWeatherProfile=function() return host,host,profile,100,40,"profile" end
local driver=A.profileRenderer
assert(driver:bind("test",true))
local frame=C.frames[#C.frames]
assert(#frame.textures==3,"subtle intensity must omit immersive-only regions at setup")
local drops,bank,flash=unpack(frame.textures)
local s={seed=123,episode=1,kind="rain",snow=.7,surfaceC=-8,rain=.92,dust=.9}
driver:update(s,0,0,true,1)
local initial=drops.alpha
assert(bank.shown and bank.path=="Bank" and drops.shown and initial>.8)
s.kind,s.episode,s.surfaceC,s.snow,s.melt,s.rain="clear",2,4,.54,.25,.25
driver:update(s,.2,.2,true,1)
assert(bank.path=="WetBank" and drops.shown and drops.alpha>0 and drops.alpha<.4,
    "the rain tail should fade while thaw retains the current snow footprint")
s.kind,s.episode,s.surfaceC,s.snow,s.rain="snow",3,-2,.51,.10
driver:update(s,.4,.4,true,1)
assert(bank.path=="Bank" and drops.shown and drops.alpha<.2,"rapid refreeze lost a live deposit or reset the rain tail")
s.rain,s.snow,s.melt=0,0,0
driver:update(s,.6,.6,true,1)
assert(not bank.shown and not drops.shown)
s.kind,s.charge,s.episode="storm",1,4
local firstFlash, lastFlash, quietDeadline
for i=1,240 do
    local t=.6+i*.05
    driver:update(s,t,t,true,1)
    if flash.shown then firstFlash=firstFlash or t; lastFlash=t
    else quietDeadline=math.max(quietDeadline or 0,driver.nextDue-t) end
end
assert(firstFlash and lastFlash and lastFlash-firstFlash<11.8 and quietDeadline>4,
    "storm lighting needs brief separated flashes and must sleep between them")
-- A fast rain strip must not call a sleeping lightning class on its clock
-- ticks. The class next wakes at the start of its next authored impulse.
local lightningClass
for _,def in ipairs(A.profileClasses) do if def.id=="lightning" then lightningClass=def end end
local pulses=0
local oldPulse=lightningClass.pulse
lightningClass.pulse=function(...) pulses=pulses+1; return oldPulse(...) end
s.rain=.5
local t=13
while select(1,oldPulse(s,t)) or select(3,oldPulse(s,t))<2 do t=t+.5 end
driver:update(s,t,t,true,1)
pulses=0
for i=1,10 do driver:update(s,t+i*.1,t+i*.1,false,1) end
assert(pulses==0,"rain-only playback ticks repeatedly queried a sleeping strike")
driver:update(s,t+1.1,t+1.1,true,1)
assert(pulses==0,"a model sample unnecessarily recalculated the authored dark interval")
-- A static strip at 1 Hz need not wake for a rate change, but its next
-- genuine model change must observe the newly selected interval.
A.setProfileCadenceHz("material",1)
s.snow=.25
driver:update(s,t+3,t+3,true,1)
assert(bank.path=="Trace")
A.setProfileCadenceHz("material",20)
s.snow=.75
driver:update(s,t+3.1,t+3.1,true,1)
assert(bank.path=="Bank","a static strip retained its obsolete one-second throttle")
-- The separate lightning preference must immediately extinguish a strike,
-- even when the flash category is limited to one update per second.
A.setProfileCadenceHz("flash",1)
local strike=t+5
while not oldPulse(s,strike) do strike=strike+.05 end
driver:update(s,strike,strike,true,1)
assert(flash.shown)
SkycoatDB.blitz=false
driver:update(s,strike+.001,strike+.001,true,1)
assert(not flash.shown,"disabled lightning remained visible until the next category tick")
local rates=SkycoatDB.profileRates
SkycoatDB.effekt,SkycoatDB.profileRates,SkycoatDB.profileClasses=3,{flash=7},{rain=false}
assert(driver:bind("test",true),"changing the active intensity must reevaluate an unchanged binding")
driver:update(s,strike+2,strike+2,true,1)
assert(#frame.textures==4 and frame.textures[4].shown and not flash.shown)
assert(not A.profileClassEnabled("rain") and A.profileCadenceHz("flash")==7 and SkycoatDB.effekt==3)
-- A two-frame strip with quarter-second frames completes exactly one cycle
-- per tick at 2 Hz (and at 1 Hz with half-speed playback).
SkycoatDB.effekt,SkycoatDB.profileRates,SkycoatDB.profileClasses=1,rates,nil
SkycoatDB.blitz=true
local function checkLoop(hz,rate)
    driver:clear()
    A.setProfileCadenceHz("fast",hz)
    assert(driver:bind("test",true))
    local state={seed=123,kind="rain",episode=1,rain=1}
    driver:update(state,0,0,true,rate)
    local initial=drops.path
    driver:update(state,1/hz,rate/hz,false,rate)
    assert(drops.path~=initial,"a whole loop between ticks froze the rain strip")
    driver:update(state,2/hz,2*rate/hz,false,rate)
    assert(drops.path==initial,"a throttled rain strip must keep cycling")
end
checkLoop(2,1)
checkLoop(1,.5)

-- Material can keep changing while motion is reduced. Each opacity change
-- must retain the previously painted frame, including after pool reuse.
SkycoatDB.reduced=true
local paused={seed=123,kind="rain",episode=1,rain=.9}
driver:clear()
A.setProfileCadenceHz("fast",10)
assert(driver:bind("test",true))
driver:update(paused,0,0,true,0)
local held=drops.path
paused.rain=.2
driver:update(paused,.3,.3,true,0)
assert(drops.alpha<.3 and drops.path==held,"a reduced-motion fade advanced the rain strip")
SkycoatDB.reduced=false
driver:update(paused,.61,.61,true,1)
driver:update(paused,.91,.91,false,1)
assert(drops.path~=held,"rain failed to resume after reduced motion ended")

-- The 1 Hz preference limits intermediate drawings inside a flash. A storm
-- still begins and ends each 450 ms strike at its authored pulse boundaries.
driver:clear()
assert(driver:bind("test",true))
local storm={kind="storm",episode=1,charge=1,seed=123}
local start=11.3-A.unit(storm.seed,17)*13
if start<.1 then start=start+11.3 end
driver:update(storm,0,start-.1,true,1)
assert(not flash.shown)
driver:update(storm,.11,start+.01,false,1)
assert(flash.shown,"a fresh 1 Hz binding swallowed the first lightning strike")
driver:update(storm,.56,start+.46,false,1)
assert(not flash.shown,"a 1 Hz strike remained visible past its authored end")

-- Selecting a different preview starts an independent weather state and
-- effect clock. It must paint the new scene even halfway to the next tick.
A.setProfileCadenceHz("material",1)
local scene={kind="snow",episode=1,snow=1,rain=1}
driver:update(scene,2,.3,true,1)
assert(bank.shown and drops.path=="Far")
driver:update({kind="rain",episode=1,snow=0,rain=1},2.01,0,true,0)
assert(not bank.shown and drops.path=="Near","switching scenes retained the old snow or frozen playhead")
print("Weather transitions preserve authored phases, paused frames and lightning boundaries at low cadences.")
