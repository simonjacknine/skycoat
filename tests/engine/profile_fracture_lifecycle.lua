-- Drive the shipped player palette through material changes between native
-- callbacks. A paused fragment must never pin an obsolete material cycle.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local media={cold={}}
dofile("tests/fixtures/native_flight_fixture.lua")(nil,media)
local timer
C_Timer={After=function(_,callback) assert(not timer); timer=callback end}
local driver,create,view=A.profileRenderer,A.newProfilePlayback
A.newProfilePlayback=function(key)
    view=create(key)
    return view
end
assert(driver:bind("player",true))
A.newProfilePlayback=create
local tip=view.classes.icicle[1]
local now=1000
local function draw(s,rate)
    now=now+.25
    driver:update(s,now,now,true,rate or 1)
    for _,row in ipairs(view.pool) do
        local group=row.mix and row.mix.group
        if group and group.playing then
            group.playing=false
            group.scripts.OnFinished()
        end
    end
end
local function weather(s,kind,temp,seconds,rate)
    for _=1,seconds*4 do
        A.advanceWeather(s,0,kind,3,1,.25,false,temp)
        draw(s,rate)
    end
end
local function breakTip()
    local s=A.newWeatherState(6257)
    for _=1,300 do
        weather(s,"snow",-14,.25)
        if tip.flight.group.playing then
            assert(s.icicleBreaks==1 and tip.path==tip.split.rest)
            return s
        end
    end
    error("missing first I04 break")
end

local s=breakTip()
local flight=tip.flight
draw(s,0)
assert(flight.group.paused and flight.shown and tip.holding)
draw(s,1)
assert(flight.group.playing and tip.holding,"a brief pause discarded the active fragment")
local plays=flight.group.plays
weather(s,"snow",-14,100,0)
assert(s.icicleBreaks>1 and s.icicle>.15)
assert(not flight.shown and not tip.holding,"a paused flight survived a new tip")
assert(tip.path==tip.phases[math.ceil(s.icicle*#tip.phases)])
draw(s,1)
assert(flight.group.plays==plays,"resumed an obsolete flight")

-- A new tip after a total thaw must use the first growth pose. Keep the
-- serial for the next hold roll, including across in-session copies.
s=breakTip()
flight.group.scripts.OnFinished()
s=A.restoreWeatherState(A.saveWeatherState(s),6257)
draw(s)
assert(tip.path==tip.split.rest)
local regrown=A.restoreWeatherState(A.saveWeatherState(s),6257)
weather(regrown,"snow",-14,4)
assert(regrown.icicle>.15)
for _=1,200 do
    weather(regrown,"clear",20,.25)
    if regrown.icicle<.1 then break end
end
assert(regrown.icicle>0 and tip.path==tip.thaw[1],"thaw exposed an already repaired socket")
weather(s,"clear",20,300)
assert(s.icicle==0 and not tip.shown)
for _=1,120 do
    weather(s,"snow",-14,.25)
    if s.icicle>0 then break end
end
assert(s.icicleBreaks==1 and s.icicle>0 and s.icicle<.1)
assert(tip.path==tip.phases[1],"an old I04 rest returned after a complete thaw")
s=A.restoreWeatherState(A.saveWeatherState(s),6257)
draw(s)
assert(tip.path==tip.phases[1])

-- The same deposit continues to heal behind the snow-lip switch.
s=A.newWeatherState(6257)
weather(s,"snow",-14,160)
weather(s,"wind",-14,4)
assert(s.snowlipStage=="broken" and view.activeCover.flight.shown)
view.activeCover.flight.group.scripts.OnFinished()
A.setProfileClassEnabled("snowlip",false)
weather(s,"clear",15,15)
assert(s.snow>0 and s.snow<1 and s.snowlipLow==s.snow)
weather(s,"snow",-14,200)
A.setProfileClassEnabled("snowlip",true)
weather(s,"snow",-14,1)
local cover=view.activeCover
assert(s.snowlipStage=="healed" and cover.path==cover.phases[#cover.phases])
weather(s,"wind",-14,4)
assert(s.snowlipBreaks==1)

s=A.newWeatherState(6257)
weather(s,"snow",-14,160)
assert(s.snowlipStage=="armed")
A.setProfileClassEnabled("snowlip",false)
weather(s,"wind",-14,4)
A.setProfileClassEnabled("snowlip",true)
weather(s,"wind",-14,2)
assert(not s.snowlipBreaks,"a disabled gust was delivered on re-enable")

-- Only the fragment is unavailable. The ready rest must not be reported.
s=A.newWeatherState(6257)
s.kind,s.surfaceC,s.ice,s.iceplateStage="clear",-12,1,"armed"
draw(s)
local plate=view.classes.glaze[2]
media.cold["PlayerFrame/Surface/I05V01Motion"]=true
s.surfaceC,s.ice,s.melt=9,.99,.5
A.advanceProfileEvents(s,.1)
draw(s)
assert(plate.flight.pending)
for _=1,80 do
    local check=assert(timer)
    timer=nil
    check()
end
assert(not timer and not plate.holding and plate.path==plate.split.intact)
assert(A.profileTextures.lastFailure==plate.split.texture)
print("Fracture pauses, regrowth, hidden repairs and cold fragments verified.")
