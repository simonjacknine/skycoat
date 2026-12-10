local C=dofile("tests/client.lua")
local A={}
for _,name in ipairs({"Live","Scene","Model","ProfileGeometry","ProfileBindings","ProfileClasses","ProfilePlayback","ProfileDriver"}) do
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
A.profileSettings={effekt=3,blitz=false,profileRates={flash=7},profileClasses={rain=false}}
assert(driver:bind("test",true),"changing the active intensity must reevaluate an unchanged binding")
driver:update(s,strike+2,strike+2,true,1)
assert(#frame.textures==4 and frame.textures[4].shown and not flash.shown)
assert(not A.profileClassEnabled("rain") and A.profileCadenceHz("flash")==7 and SkycoatDB.effekt==1)
print("Authored weather survives quick reversals, fades precipitation, spaces flashes and respects the selected intensity.")
