local function close(actual,expected,label)
    assert(math.abs(actual-expected)<1e-7,("%s: %.12g vs %.12g"):format(label,actual,expected))
end

local function measure(C,A,state,percent,preview)
    local step=preview and .05 or .1
    local input=preview and A.runtime.manual or A.runtime.live
    local thermal=input.thermal or (not preview and "unlocated" or nil)
    local advance=A.advance
    local function stepModel(s,dt)
        advance(s,input.minute,input.kind,input.level,1,dt,input.day,thermal,input.ambient)
    end
    local reference=A.newState(state.seed)
    -- Begin with active precipitation so all settings have the normal draw cadence.
    stepModel(reference,.1)
    stepModel(state,.1)
    C.event("WEATHER_CHANGED")
    local calls,seconds=0,0
    A.advance=function(s,m,k,n,g,dt,...)
        if s==state and dt>0 then calls,seconds=calls+1,seconds+dt end
        return advance(s,m,k,n,g,dt,...)
    end
    local clock=A.effectClock(GetTime())
    C.run(10,60)
    C.event("WEATHER_CHANGED")
    A.advance=advance
    local elapsed=10*percent/100
    local expected=math.floor(elapsed/step+.5)
    assert(calls==expected,("%d%% %s: %d calls, expected %d"):format(percent,input.kind,calls,expected))
    close(seconds,elapsed,"material seconds")
    close(A.effectClock(GetTime())-clock,10,"playback seconds")
    for i=1,expected do stepModel(reference,step) end
    for _,field in ipairs({"age","snow","wet","frost","wind","windX","rain","fall"}) do
        close(state[field],reference[field],field)
    end
    return calls
end

local function flightTrace(C,A,weather,family)
    C.command("live")
    C.command("test night "..weather.." heavy")
    local s=A.runtime.sim
    -- Reach steady wind and precipitation, so wind development itself cannot
    -- explain any difference in a particle's trajectory between settings.
    A.advance(s,1380,s.kind,3,1,25)
    local row=A.runtime.surfaces.tracker[family][1]
    local trace={}
    for i=1,12 do
        C.advance(.05)
        local t=row.texture
        if t and t.shown then trace[i]={t.x,t.y,t.alpha,s.sandTravel}
        else trace[i]={0,0,0,s.sandTravel} end
    end
    local moved=false
    for i=2,#trace do
        local a,b=trace[i-1],trace[i]
        if a[3]>0 and b[3]>0 and (a[1]~=b[1] or a[2]~=b[2]) then moved=true end
    end
    assert(moved,family.." texture did not move")
    return trace
end

local traces={}
for percent=0,200,10 do
    local C=dofile("tests/client.lua")
    SkycoatSurface=nil
    SkycoatDB={tracker=true,minimap=false,player=false,target=false,actionbar=false,xp=false,
        next=false,nextbar=false,calibration={snow={.1,.5,.9}}}
    C.weather,C.hour,C.day={type=2,intensity=.9},23,false
    local A=C.load()
    C.command("options")
    C.settings.select("simulationSpeed",percent)
    assert(SkycoatDB.simulationSpeed==percent and SkycoatDB.effectSpeed==100)
    local live=measure(C,A,A.runtime.real,percent,false)
    C.command("test day rain heavy")
    local manual=measure(C,A,A.runtime.sim,percent,true)
    for family,weather in pairs({flakes="snow",drops="rain",grains="sandstorm"}) do
        local trace=flightTrace(C,A,weather,family)
        if not traces[family] then traces[family]=trace end
        for i,sample in ipairs(trace) do
            for k=1,4 do close(sample[k],traces[family][i][k],family.." flight") end
        end
    end
    print(("%3d%%   %3d live snow steps   %3d manual rain steps   %2d model seconds"):format(percent,live,manual,percent/10))
end
