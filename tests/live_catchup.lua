local C=dofile("tests/client.lua")
C.weather={type=2}
SkycoatDB={enabled=false,effectSetupComplete=true}
local A=C.load()
local function checkBudget(client,api)
    local advance=api.advance
    local stamp,count
    api.advance=function(state,minute,kind,level,gain,dt,...)
        if state==api.runtime.real and dt>0 then
            if stamp~=client.clock then stamp,count=client.clock,0 end
            count=count+1
            assert(count<=2,"a frame executed more than two outer model steps")
        end
        return advance(state,minute,kind,level,gain,dt,...)
    end
end
checkBudget(C,A)
C.command("off")
local profile={humidity=.95,sand=.08}
A.readZoneClimate=function() return -7,"Test zone","map",profile end
C.hour,C.minute,C.day=3,16,false
C.event("ZONE_CHANGED")
local reference=A.restoreState(A.saveState(A.runtime.real),1)
C.clock=120
C.hour,C.minute,C.day=12,0,nil
A.readZoneClimate=function() return nil end
C.weather={type=1}
C.event("WEATHER_CHANGED")
C.event("PLAYER_LOGOUT")
local checkpoint=SkycoatSurface.pending
assert(checkpoint.version==1 and checkpoint.entries[1].steps==78)
assert(checkpoint.entries[1].dt==1.5 and checkpoint.entries[1].kind=="snow")
assert(checkpoint.entries[1].materialOnly,"the first visible frame must consume historical motion")
assert(checkpoint.entries[1].thermal==-7 and checkpoint.entries[1].day==false)
profile.humidity=0
assert(checkpoint.entries[1].ambient.humidity==.95)
assert(checkpoint.entries[2].kind=="rain" and checkpoint.entries[2].dt==0)
for i=1,80 do A.advance(reference,196,"snow",1,1,1.5,false,-7,{humidity=.95,sand=.08}) end
A.advance(reference,720,"rain",1,1,0,nil,"unlocated")

-- Continue the original client with the same per-frame budget. After reload
-- every site, parcel and receiver must match this uninterrupted two-clock run.
for i=1,120 do
    C.clock=C.clock+.125
    C.event("WEATHER_CHANGED")
    A.advance(reference,720,"rain",1,1,.125,nil,"unlocated")
end
assert(not A.liveWorkPending())
local uninterrupted=A.saveState(A.runtime.real)

-- Login at an unrelated client timestamp, then drive the original interval
-- and all new rain slices through one weather event per frame.
C=dofile("tests/client.lua")
C.clock=730
C.weather={type=1}
A=C.load()
checkBudget(C,A)
for i=1,120 do
    C.clock=C.clock+.125
    C.event("WEATHER_CHANGED")
end
C.event("PLAYER_LOGOUT")
assert(not SkycoatSurface.pending and not A.liveWorkPending())
local function match(a,b,path)
    if type(a)=="table" then
        assert(type(b)=="table",path)
        for k,v in pairs(a) do match(v,b[k],path.."."..tostring(k)) end
        for k in pairs(b) do assert(a[k]~=nil,path.."."..tostring(k)) end
    elseif type(a)=="number" then
        assert(math.abs(a-b)<1e-8,path.." differs")
    else assert(a==b,path) end
end
match(uninterrupted,SkycoatSurface.world,"world")
-- Fixed weather inputs and material time remain identical to chronological
-- offline integration even when flight and landing times take their own path.
for _,field in ipairs({"age","episode","kind","cold","wind","windX","rain","fall","surfaceC","climateMemory"}) do
    match(reference[field],SkycoatSurface.world[field],field)
end
