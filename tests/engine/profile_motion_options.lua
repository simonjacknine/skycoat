-- Public layer options work on a new class, independently of event cadence.
local C=dofile("tests/client.lua")
local materials={cold={}}
dofile("tests/fixtures/native_flight_fixture.lua")(nil,materials)
local A=C.load()
local host=C.native(UIParent,"Frame",0,0,100,30)
local root="Interface\\AddOns\\Skycoat\\Media\\"
local function layer(motion,loop)
    return {class="example",point="TOP",relativePoint="TOP",x=0,y=0,width=100,height=30,
        loop=loop or {columns=4,rows=4,frames=16,seconds=2},motion=motion,phases={root.."Test.tga"}}
end
local function run(l)
    local p=A.newProfilePlayback("test")
    assert(p:bind(host,host,{width=100,height=30,layers={l}},100,30))
    p:setClass("example",1,0,false,false,true,nil,nil,nil,{seed=123})
    return p,p.pool[1]
end
-- A motion ID is optional for external packs and independent of the policy.
for _,key in ipairs({false,42,{},"","invalid key",root.."Test.tga"}) do
    local bad=layer()
    bad.motionKey=key
    assert(not A.validWeatherLayer(bad),"invalid motion key accepted")
end
local custom=layer()
custom.motionKey="example.rain-lane_1"
assert(A.validWeatherLayer(custom))
for _,options in ipairs({
    {mode="unknown"},{mode="continuous",speedMin=0},{mode="continuous",speedMax=0/0},
    {mode="continuous",speedMin=1.2,speedMax=1},{mode="continuous",opacityMax=1.1},
    {mode="continuous",pauseMin=2},{mode="intermittent",pauseMin=2,pauseMax=1},
    {mode="intermittent",support="lava"},{mode="intermittent",avoidRepeats=-1},
    {mode="continuous",speeedMin=.9},{mode="calibrated",jitter=1},
}) do assert(not A.validWeatherLayer(layer(options)),"bad motion policy accepted") end
local clip=layer({mode="intermittent",speedMin=.8,speedMax=.8,opacityMin=.6,opacityMax=.6,
    pauseMin=2.2,pauseMax=2.2,pauseChance=1,avoidRepeats=2},{columns=4,rows=4,frames=16,seconds=2,gust=true})
for i=2,5 do clip.phases[i]=root.."Test"..i..".tga" end
local p,row=run(clip)
local group=row.repeatGroup
local seen={}
for i=1,60 do
    assert(group.rate==.8 and row.texture.alpha==.6 and row.path~=seen[1] and row.path~=seen[2])
    seen[2],seen[1]=seen[1],row.path
    group.scripts.OnLoop()
    assert(row.texture.alpha==0 and math.abs(2/group.rate-2.2)<1e-6)
    group.scripts.OnLoop()
end
p:bind(nil)
print("Custom palette timing, quiet passes, opacity, history and validation verified.")

-- A late alternate must never unpaint the current book. While it loads, a
-- direction or intensity change must reselect the correct matching bank.
local nextPoll
C_Timer={After=function(_,cb) assert(not nextPoll);nextPoll=cb end}
local function poll()
    local cb=assert(nextPoll)
    nextPoll=nil
    cb()
end
local mult=layer({mode="continuous",speedMin=.95,speedMax=1.05,blendSeconds=.17,avoidRepeats=2})
mult.loop.byAmount=true
mult.phases[2]=root.."Heavy.tga"
mult.motionVariants={}
for _,file in ipairs(mult.phases) do
    local bank={file}
    for v=2,5 do bank[v]=file:gsub("%.tga$","V"..v..".blp") end
    mult.motionVariants[file]=bank
end
local heavy=mult.motionVariants[mult.phases[2]]
local light=mult.motionVariants[mult.phases[1]]
local last=heavy[5]
heavy[5]=heavy[1]
assert(not A.validWeatherLayer(mult))
heavy[5]=nil
assert(not A.validWeatherLayer(mult))
heavy[5]=last
local view,air=run(mult)
local function draw(power)
    view:setClass("example",power,0,false,false,true,nil,nil,nil,{seed=123})
end
local function settle()
    local group=air.mix.group
    assert(group.playing and air.mix.seconds==.17)
    group.playing=false
    group.scripts.OnFinished()
end
assert(air.path==heavy[1])
for i=2,5 do materials.cold["HeavyV"..i]=true end
local wrap=air.repeatGroup.scripts.OnLoop
wrap()
local first=air.motion.pending
assert(first>1 and air.loadChecks and air.path==heavy[1])
poll()
for _=1,20 do draw(1) end
assert(air.motion.pending==first and air.motion.index==1 and air.texture.alpha>0)
draw(.25)
poll()
settle()
assert(air.path==light[first] and air.motion.index==first and not nextPoll)
local before=air.path
for _=1,40 do
    wrap()
    local picked=air.path
    assert(picked~=before and air.shown)
    settle()
    draw(.25)
    assert(air.path==picked and not nextPoll)
    before=picked
end
draw(1)
view:bind(nil)
if nextPoll then poll() end
assert(not nextPoll and not air.shown)
print("A delayed variant never replaces a newer density or changes the live clock.")

-- A layout can reuse the same V01 and supply a shorter variant list.
materials.cold={}
local function reopen(seed)
    assert(view:bind(host,host,{width=100,height=30,layers={mult}},100,30))
    view:setClass("example",1,0,false,false,true,nil,nil,nil,{seed=seed})
    air=view.pool[1]
    assert(air.shown and air.repeatGroup.playing and air.path)
    wrap=air.repeatGroup.scripts.OnLoop
end
reopen(123)
for i=1,20 do
    if air.motion.index>3 then break end
    wrap()
    settle()
end
assert(air.motion.index>3)
view:bind(nil)
heavy[5],heavy[4],light[5],light[4]=nil,nil,nil,nil
reopen(123)
assert(air.motion.index==1 and air.path==heavy[1])
view:bind(nil)

-- If the first visible choice happens to be the preloaded silent sheet,
-- the alpha transition still consumes that choice.
mult.motion={mode="intermittent",leadMin=.5,leadMax=1,pauseChance=1,avoidRepeats=2,blendSeconds=.17}
for seed=1,20 do
    reopen(seed)
    local previous
    for _=1,10 do
        assert(air.motion.rest)
        wrap()
        assert(air.motion.index and air.path~=previous and not air.motion.pending)
        previous=air.path
        settle()
        wrap()
        settle()
    end
    view:bind(nil)
end
print("A shorter bank and a silent first pose preserve visible variant history.")

-- Even a single sheet can request an authored alpha transition.
local single=layer({mode="intermittent",pauseChance=1,blendSeconds=.31})
single.motionVariants=false
local solo,lane=run(single)
lane.repeatGroup.scripts.OnLoop()
assert(lane.mix.group.playing and lane.mix.front.duration==.31 and lane.mix.front.finish==0)
lane.mix.group.playing=false
lane.mix.group.scripts.OnFinished()
assert(lane.texture.alpha==0 and lane.mix.alpha==0)
solo:bind(nil)
