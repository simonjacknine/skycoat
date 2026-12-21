local C,A,groups=dofile("tests/player_winter_fixture.lua")(6257,true,true)
local driver=A.profileRenderer
local wind
for _,def in ipairs(A.profileClasses) do if def.id=="icewind" then wind=def end end
assert(wind and wind.advance and wind.sample,"ice wind class")
local function series(seed,kind,temp)
    local s=A.newWeatherState(seed)
    s.surfaceC,s.kind=temp,kind
    local times={}
    for i=1,1600 do
        local n=s.iceWindSerial or 0
        wind.advance(s,.05)
        if n~=(s.iceWindSerial or 0) then times[#times+1]=i end
    end
    return table.concat(times,","),times
end
local seq,t=series(37,"clear",-10)
assert(#t>=4 and t[1]>=60 and t[1]<=120)
assert(seq==series(37,"clear",-10) and seq~=series(38,"clear",-10))
assert(series(37,"snow",-2)~="" and series(37,"indoors",-10)=="" and series(37,"clear",18)=="")
assert(series(37,"snow",18)=="","warm snowfall launched ice wind")
SkycoatDB.reduced=true
assert(series(37,"snow",-10)=="")
SkycoatDB.reduced=false
SkycoatDB.fractures=false
local keys={"player","minimap","minimapHeader","target"}
for _,k in ipairs(keys) do
    assert(driver:isBound(k) or driver:bind(k,true),k)
end
local s=A.newWeatherState(37)
s.surfaceC,s.kind=-10,"clear"
local time=100
local function step(dt,rate)
    time=time+dt
    wind.advance(s,dt)
    driver:update(s,time,time,true,rate or 1)
    assert(driver.nextDue==math.huge,"native gusts should not schedule a Lua frame")
end
local function count()
    local n=0
    for _,g in ipairs(groups) do
        if g.texture.shown and g.texture.path:find("^IceWind/") then
            n=n+1
            assert(g.looping=="NONE" and g.plays>0)
        end
    end
    return n
end
for i=1,24 do step(.1) end
assert(count()==0)
for i=1,45 do step(.1) end
assert(count()==#keys and s.fall==0 and s.snow==0,"dry cold must launch one gust per visible surface")
step(.1,2)
for _,g in ipairs(groups) do
    if g.texture.shown and g.texture.path:find("^IceWind/") then
        assert(g.rate==2 and g.plays==1)
        g.scripts.OnFinished(g)
    end
end
assert(count()==0)
local writes,previous=0,A.countBenchmark
A.countBenchmark=function(name)
    if name=="Profile playback updates" or name=="Profile texture assignments" then writes=writes+1 end
end
for _=1,1200 do driver:update(s,time,time,true,2) end
A.countBenchmark=previous
assert(writes==0 and count()==0,"idle wind touched a visible layer")
step(60)
assert(count()==0,"no backlog after a long sleep")
for i=1,240 do
    step(.1)
    if count()>0 then break end
end
assert(count()==#keys)
driver:unbind("minimap")
assert(count()==#keys-1)
assert(driver:bind("minimap",true))
step(.1)
assert(count()==#keys-1,"a new subscriber replayed a gust")
s.surfaceC=9
step(.2)
assert(count()==0)
s.surfaceC=-10
for i=1,70 do step(.1) end
assert(count()==#keys)
A.setProfileClassEnabled("icewind",false)
assert(count()==0)
print("Native ice wind idle, seed, visibility, controls and dry cold verified.")
