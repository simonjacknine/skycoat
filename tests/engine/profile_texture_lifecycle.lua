-- The safe path must work without opting a new effect into a list of IDs.
local C=dofile("tests/client.lua")
local media={cold={}}
dofile("tests/fixtures/native_flight_fixture.lua")(nil,media)
local A=C.load()
local host=C.native(UIParent,"Frame",0,0,100,30)
local tick
C_Timer={After=function(interval,callback)
    assert(not tick and interval==.025)
    tick=callback
end}
local function poll(count)
    for _=1,count or 1 do
        local cb=assert(tick)
        tick=nil
        cb()
    end
end
local function layer(class,...)
    local paths={...}
    for i,name in ipairs(paths) do paths[i]="Interface\\AddOns\\Skycoat\\Media\\"..name..".tga" end
    return {class=class,phases=paths,point="TOP",relativePoint="TOP",x=0,y=0,width=100,height=30}
end
local function book(row)
    row.loop={columns=4,rows=4,frames=16,seconds=1.5}
    return row
end
local view=A.newProfilePlayback("test")
local function bind(...)
    assert(view:bind(host,host,{width=100,height=30,layers={...}},100,30))
    return unpack(view.pool)
end
local function draw(row,amount,clock)
    view:setClass(row.class,amount,clock or 0,false,false,true)
end

-- A missed pulse must not be replayed by a timer or the next binding.
local flash=book(layer("lightning","Strike"))
local row=bind(flash)
media.cold.Strike=true
draw(flash,1)
assert(not row.shown and not tick)
media.cold.Strike=nil
draw(flash,.75)
assert(not row.shown and not tick,"late flash in the same pulse")
draw(flash,0)
draw(flash,1)
assert(row.shown and row.repeatGroup.playing)
local veil=layer("veil","Haze")
local drops=book(layer("trickle","Drops"))
local a,b=bind(veil,drops)
assert(not a.mix and not b.mix)
media.cold.Haze,media.cold.Drops=true,true
draw(veil,1)
draw(drops,1)
poll()
draw(veil,.5)
draw(drops,.25)
assert(a.texture.alpha==0 and b.texture.alpha==0 and not b.repeatGroup.playing)
media.cold.Haze=nil
poll()
assert(a.shown and a.texture.alpha==.5 and not b.shown)
view:clearClass("trickle")
media.cold.Drops=nil
poll()
assert(not tick and not b.texture.shown and not b.repeatGroup.playing)
draw(drops,.25)
assert(b.shown and b.texture.alpha==.25 and b.repeatGroup.playing)

-- Unknown multi-stage and time-based strips share the same cold queue.
local deposit=layer("ash","Thin","Middle","Full")
local cells=layer("spray","A","B","C")
cells.frameSeconds=.1
a,b=bind(deposit,cells)
draw(deposit,.1)
draw(cells,1)
local first,old=a.texture,b.texture
media.cold.Middle,media.cold.B=true,true
draw(deposit,.5)
draw(cells,1,.12)
poll()
assert(a.texture==first and b.texture==old and old.shown)
draw(deposit,1)
draw(cells,1,.25)
assert(a.texture.path=="Full" and not first.shown and old.shown)
media.cold.Middle,media.cold.B=nil,nil
poll()
assert(not tick and a.texture.path=="Full" and b.texture.path=="B")
draw(cells,1,.26)
assert(b.texture.path=="C" and b.shown)
media.cold.Middle=true
draw(deposit,.5)
draw(deposit,0)
poll()
assert(not a.shown and not tick)

-- An unavailable gust cannot appear in the middle of a pass. Changing
-- density at a water outlet must keep both its clock and seeded jitter.
local gust=book(layer("snowdrift","East","North","West"))
gust.loop.gust=true
local rain=book(layer("rain","Fine","Heavy"))
rain.loop.water,rain.loop.byAmount=true,true
a,b=bind(gust,rain)
draw(gust,1)
if a.motion.leading then
    assert(a.texture.alpha==0 and not a.mix.staged)
    a.repeatGroup.scripts.OnLoop()
    assert(a.texture.alpha>0)
end
local current,nextSheet=a.path,a.mix.staged
assert(nextSheet and nextSheet~=current)
local nextName=a.mix.texture.path
media.cold[nextName]=true
local wrap=a.repeatGroup.scripts.OnLoop
wrap()
if not a.mix.retry then wrap() end
assert(not tick and a.path==current and a.motion.rest and a.texture.alpha==0 and a.mix.retry,
    "a late gust repeated the previous book")
draw(gust,.6)
assert(a.texture.alpha==0 and a.mix.staged==nextSheet)
media.cold[nextName]=nil
wrap()
if a.motion.rest then wrap() end
assert(a.path==nextSheet and a.repeatGroup.plays==1)
for i=1,48 do
    local last=a.path
    draw(gust,0)
    if i%2==0 then a,b=bind(gust,rain) end
    draw(gust,1)
    if a.motion.leading then a.repeatGroup.scripts.OnLoop() end
    assert(a.texture.alpha>0 and a.path~=last,"brief lull repeated a gust after discarding its prefetch")
end
draw(rain,.2)
local water=b.repeatGroup
local previous=b.motion.draw
media.cold.Heavy=true
draw(rain,1)
poll()
water.scripts.OnLoop(water)
assert(b.motion.draw~=previous and b.texture.path=="Fine")
media.cold.Heavy=nil
poll()
assert(b.texture.path=="Heavy" and b.mix.group.playing and water.plays==1)
A.setProfileFlightRate(0)
assert(not b.mix.group.playing and not water.playing)
A.setProfileFlightRate(1)
assert(water.playing and water.rate==b.motion.rate)
view:bind(nil)
assert(not water.scripts.OnLoop and not tick)

-- A side stream must not spend its first visible release while its bank
-- is cold. When a different density sheet is also cold, its native fade
-- from the silent lead-in must survive the delayed publication.
local bank=layer("sand","Bank")
local side=book(layer("sandstorm","Dust","Stream","Dense"))
side.loop.support,side.loop.byAmount="sand",true
local surface={dust=1,seed=6258}
a,b=bind(bank,side)
media.cold.Bank=true
view:setClass("sand",1,0,false,false,false,nil,nil,nil,surface)
local function release()
    view:setClass("sandstorm",1,0,false,false,true,nil,nil,nil,surface)
end
release()
local flanks=b.repeatGroup
flanks.scripts.OnLoop(flanks)
assert(not a.shown and b.motion.rest and b.texture.alpha==0)
media.cold.Bank=nil
poll()
assert(a.shown)
media.cold.Dust,media.cold.Stream=true,true
flanks.scripts.OnLoop(flanks)
assert(not b.motion.rest and b.loadChecks and b.texture.path=="Dense" and b.texture.alpha==0)
release()
media.cold.Dust,media.cold.Stream=nil,nil
poll()
assert(b.mix.group.playing and b.mix.front.start==0 and b.mix.front.finish>0)
view:bind(nil)
assert(not tick and not flanks.scripts.OnLoop)

-- The old picture wins if either part of a fracture fails. No retry loop
-- or detached rest is allowed to outlive the 80 checks.
local slab=layer("slab","Solid")
local extra=layer("slab","Chip","Remainder")
slab.fracture={intact=slab.phases[1],x=0,y=-5,seconds=.6,fadeSeconds=.3,
    texture=extra.phases[1],rest=extra.phases[2],after={extra.phases[2]}}
for _,file in ipairs({"Chip","Remainder"}) do
    row=bind(slab)
    draw(slab,1)
    media.cold[file]=true
    view:setClass("slab",1,0,false,true,false,nil,true,1)
    assert(row.flight.pending)
    poll(80)
    assert(A.profileTextures.lastFailure:find(file,1,true))
    assert(not tick and not row.holding and not row.flight.shown and not row.flight.pending)
    assert(row.shown and row.texture.path=="Solid" and row.texture.alpha==1)
    media.cold[file]=nil
    view:bind(nil)
end
-- Ask for a first flash during the dark interval and a one-shot wind
-- during the quiet lead-in. Neither book may start early or poll.
local wind=book(layer("icewind","Breeze"))
wind.loop.once=true
local profile={width=100,height=30,layers={flash,wind}}
A.resolveWeatherProfile=function() return host,host,profile,100,30,"storm" end
local driver=A.profileRenderer
SkycoatDB.blitz=true
assert(driver:bind("test",true))
local frame=C.frames[#C.frames]
local strike,breeze=unpack(frame.textures)
local s=A.newWeatherState(6257)
s.kind,s.charge,s.surfaceC,s.iceWindSerial="storm",1,-5,0
local clock=11.3-A.unit(s.seed,17)*13+11.3
media.cold.Strike,media.cold.Breeze=true,true
driver:update(s,20,clock-2,true,1)
assert(strike.path=="Strike" and breeze.path=="Breeze","impulses were not prepared")
assert(not strike.shown and not breeze.shown and not tick)
media.cold.Strike,media.cold.Breeze=nil,nil
s.iceWindSerial=1
driver:update(s,22.01,clock+.01,true,1)
assert(strike.shown and breeze.shown and not tick)
driver:unbind("test")
print("New effects inherit cold loading, pulse suppression, native clocks and atomic fracture cleanup.")
