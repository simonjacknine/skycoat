local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local edge=dofile("tests/historical/minimap_fixture.lua")(A)
local state,light=A.newState(1729),{}
local options={effekt=2,reduced=true}
A.mixLight(light,720,true)
A.advance(state,720,"clear",nil,1,0,true)
for _,site in ipairs(state.sites.snow) do site.mass,site.shape=.37,793 end
local function draw() edge:draw(state,light,options,1,false,true) end
draw()
local group=edge.placements.bank
assert(#group>2 and edge.geom.groups.top[1].r,"fixture needs several curved snow stations")
local calls=0
local point=A.edgePoint
A.edgePoint=function(g,face,u,width,slide)
    if g==edge.geom and face=="top" and width==1 and not slide then
        for _,station in ipairs(group) do
            if station.u==u then calls=calls+1; break end
        end
    end
    return point(g,face,u,width,slide)
end
local function patch()
    for _,r in pairs(edge.pool.bank) do if r.shown then return r end end
end
local r=assert(patch())
local before=r.h
for n=1,20 do
    for _,site in ipairs(state.sites.snow) do site.mass=.37+.005*n end
    draw()
end
assert(r.shown and before~=r.h,"growing snowbanks must change footprint")
print(("20 growing curved snowbanks passes: %d fixed-direction probes"):format(calls))
assert(calls==0,"the same station and unit-width normal were resolved again")
state.sites.snow[1].shape=974
draw()
assert(calls==1,"changing one seed must resample its station")
local g=edge.geom
edge:hide()
assert(edge:bind(g))
draw()
assert(calls==1+#group,"a new binding must resample even if it reuses the same geometry table")

local probe=A.newOverhang("tracker")
probe.frame=A.runtime.edges.tracker.frame
probe.geom={blocks={},scale=1}
local function ink(opacity)
    return probe:effectQuad("flakes",1,1,"OverFlake1",30,40,.6,.8,8,10,opacity,1,1,1)
end
local first=14.5/2048
assert(not ink(first-1e-12) and not ink(-1) and not ink(0/0))
assert(ink(first).alpha==15/2048 and ink(first+1e-12).alpha==15/2048)
assert(ink(1.5).alpha==1 and ink(.375).alpha==.375)
probe.geom.blocks[1]={left=29,right=31,bottom=39,top=41}
assert(not ink(.375),"moving a blocker onto the previous quad must clip it immediately")
probe.geom.blocks[1]=nil
assert(ink(.375),"clearing the blocker must restore the identical pose")

local air=A.runtime.edges.tracker
-- Cached stations must agree with the general contour sampler even when a
-- gust takes a flake off its original segment or across a clipped endpoint.
for _,e in pairs(A.runtime.edges) do
    if e.active then
        local face=e.geom.groups.snow and "snow" or "top"
        for i=1,17 do
            local slot={u=(i-1)/16}
            A.prepareFlightStation(e.geom,face,slot)
            for _,drift in ipairs({-.027,0,.027}) do
                local u=slot.u+drift
                local x,y,nx,ny,w=A.edgePoint(e.geom,face,u,8)
                local xx,yy,nxx,nyy,ww=A.flightPoint(e.geom,face,u,8,slot)
                assert(x==nil and xx==nil or math.abs(x-xx)<1e-8 and math.abs(y-yy)<1e-8
                    and nx==nxx and ny==nyy and w==ww,"cached flake moved off its contour")
            end
        end
    end
end
local readPlacement,reads=air.effectPlacement,0
air.effectPlacement=function(self,...)
    reads=reads+1
    return readPlacement(self,...)
end
local firstU,firstV
local drawFlake=air.effectSprite
air.effectSprite=function(self,family,i,layer,asset,face,u,...)
    if family=="flakes" and i==1 then firstU,firstV=u,asset end
    return drawFlake(self,family,i,layer,asset,face,u,...)
end
state.fall,state.flow,state.windX,state.fallSeed=1,.5,.4,1234
local function snow(loop)
    C.clock=C.clock+.05
    A.drawEdgeSnowfall(air,state,options,1,loop,C.clock)
end
options.reduced=false
snow(false)
local n=reads
assert(n>1 and firstU and firstV)
reads=0
local hashes,hash=0,A.hash
A.hash=function(...) hashes=hashes+1; return hash(...) end
for i=1,20 do
    state.flow=state.flow+.00001
    snow(false)
end
print(("20 moving snowfall passes: %d repeated seed-placement lookups"):format(reads))
assert(reads==0 and hashes==0,"an ongoing flight recalculated its seeded path")
A.hash=hash
state.fallSeed=538
snow(false)
assert(reads==n,"a new snowfall seed must refresh the flake stations")
reads,n=0,n-1
air.effectSlots=function() return n end
snow(true)
assert(reads==n,"changing the contour count must refresh even the first station")

-- Follow one emitter across many full flights on the normal paths used by
-- edges and masked surfaces. Sample the painted horizontal position at both
-- ends and check that a skipped sequence replays the same middle pose.
local function checkFlights(draw,clock,minRange,label)
    local function sample(cycle,phase)
        local speed,stagger=clock()
        return draw((cycle+phase-stagger)/speed,false)
    end
    local minStart,maxStart,minEnd,maxEnd=math.huge,-math.huge,math.huge,-math.huge
    local left,right,bent=false,false,false
    for cycle=1,28 do
        local a=sample(cycle,.08)
        local b=sample(cycle,.50)
        local c=sample(cycle,.92)
        minStart,maxStart=math.min(minStart,a),math.max(maxStart,a)
        minEnd,maxEnd=math.min(minEnd,c),math.max(maxEnd,c)
        if c-a>.005*minRange then right=true end
        if a-c>.005*minRange then left=true end
        if math.abs(b-(a+c)*.5)>.005*minRange then bent=true end
    end
    assert(maxStart-minStart>minRange and maxEnd-minEnd>minRange and left and right and bent,label.." repeated a lane or flight shape")
    local mid=sample(9,.41)
    sample(255,.88)
    assert(math.abs(mid-sample(9,.41))<1e-6,label.." changed the same seeded flight after a time jump")
    local seam=draw(0,true)
    assert(math.abs(seam-draw(1,true))<1e-6 and math.abs(seam-draw(.9999999,true))<.001,label.." jumped at the loop seam")
    options.reduced=true
    local still=draw(.32,false)
    assert(still==draw(250.7,false),label.." moved in reduced motion")
    options.reduced=false
end
state.windX=0
local function drawAir(flow,loop)
    state.flow=flow
    -- Skipped logical flights refill the normal edge start budget.
    C.clock=C.clock+1
    snow(loop)
    return firstU
end
local function airClock()
    local emitter=air.snowfallStations[1]
    return emitter.speed,emitter.stagger
end
checkFlights(drawAir,airClock,.65,"edge")
for _,key in ipairs({"tracker","minimap"}) do
    local host,art,arcs,clip=A.findSurface(key)
    local surface=A.newSurface(key)
    assert(surface:bind(host,art,arcs,clip))
    local function drawSurface(flow,loop)
        state.flow=flow
        surface:draw(state,light,options,C.clock,loop,true)
        local flake=surface.flakes[1]
        assert(flake.alpha>0,key.." flake absent at "..flow)
        return flake.texture.x
    end
    options.reduced=true
    drawSurface(.5,false)
    options.reduced=false
    local function surfaceClock()
        local flake=surface.flakes[1]
        return .7+flake.variation*.42,flake.phase
    end
    checkFlights(drawSurface,surfaceClock,surface.w*.45,key)
    state.fall=.05
    local speed,stagger=surfaceClock()
    local flow=(1.4-stagger)/speed
    drawSurface(flow,false)
    hashes=0
    A.hash=function(...) hashes=hashes+1; return hash(...) end
    for frame=1,20 do drawSurface(flow+.001*frame,false) end
    A.hash=hash
    assert(hashes==0,key.." recalculated the active flake's random path")
    state.fall=1
end
print("Snow launches, landings and curved paths vary across the ledge, replay by seed, and close at the loop seam.")
