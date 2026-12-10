local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local A=C.load()
local original=A.effects.snowfall
assert(original and A.effectChannels.fall[1]==original and A.effectLayers.edge[1]==original)
assert(not pcall(A.registerEffect,original))
local function copy(t)
    local result={}
    for k,v in pairs(t) do result[k]=v end
    return result
end
local typo=copy(original)
typo.id,typo.salt,typo.channels,typo.activation="typo",991,{"snowfaall"},{"snowfaall"}
assert(not pcall(A.registerEffect,typo) and not A.effects.typo)
local sameSalt=copy(original)
sameSalt.id="collision"
assert(not pcall(A.registerEffect,sameSalt))
local calls=0
for n=1,100 do
    local def=copy(original)
    def.id,def.salt="unused"..n,5000+n
    def.isActive=function() return false end
    def.update=function() calls=calls+1 end
    A.registerEffect(def)
end
local tracker=A.runtime.edges.tracker
local s=A.newState(1729)
local l={}
A.mixLight(l,720,true)
local db={effekt=2}
s.fall=1
local function pose()
    local result={}
    for i,r in pairs(tracker.pool.flakes or {}) do
        if r.shown then result[i]=table.concat({r.asset,r.x,r.y,r.w,r.h,r.alpha,r.flight,r.flightSeed},"/") end
    end
    return result
end
local function equal(a,b)
    for k,v in pairs(a) do assert(v==b[k]) end
    for k,v in pairs(b) do assert(v==a[k]) end
end
s.flow=.35
tracker:draw(s,l,db,0,false)
local firstPose=pose()
assert(next(firstPose))
local instance=assert(tracker.snowfallInstance)
local target=A.runtime.edges.target
target:draw(s,l,db,0,false)
assert(target.snowfallInstance and target.snowfallInstance~=instance)
local group=tracker.pool.flakes
local region
for _,r in pairs(group) do if r.shown then region=r; break end end
-- A second family paints and cleans up during an ordinary Overhang pass
-- while reduced-motion snowfall sleeps. Its existing ink stays interactive.
db.reduced=true
tracker:draw(s,l,db,0,false)
local sleepingPass=instance.pass
s.sites.snow[1].mass=.87
tracker:draw(s,l,db,0,false)
assert(instance.pass==sleepingPass and region.effectPass==sleepingPass and region.pass~=tracker.pass)
assert(tracker.pool.bank[1].shown)
s.sites.snow[1].mass=0
local x,y=region.x,region.y
assert(tracker:brush(s,nil,x-1,y,x+1,y,1,false,0))
assert(not region.shown)
tracker:clearBrush()
db.reduced=false
local sizes={}
for i,r in pairs(group) do sizes[i]=r.t end
tracker:hide()
assert(instance.released and not tracker.snowfallInstance)
assert(target.snowfallInstance and not target.snowfallInstance.released)
for _,r in pairs(group) do assert(not r.shown and not r.flight) end
tracker:bind(tracker.geom)
tracker:draw(s,l,db,0,false)
equal(firstPose,pose())
for i,t in pairs(sizes) do assert(group[i].t==t) end
tracker:bind(tracker.geom)
s.fall=0
tracker:draw(s,l,db,0,false)
assert(not tracker.snowfallInstance and calls==0)
-- A skipped frame samples the current logical flights. Replaying all missed
-- emission slots would change these IDs and could exceed the station budget.
local function replay(fps,jump)
    tracker:hide()
    tracker:bind(tracker.geom)
    s.fall=1
    for tick=0,3*fps do
        if not jump or tick==0 or tick>=2*fps then
            C.clock=tick/fps
            s.flow=tick/fps
            A.drawEdgeSnowfall(tracker,s,db,1,false,C.clock)
        end
    end
    return pose()
end
equal(replay(30),replay(60))
equal(replay(60),replay(144,true))
local inst=tracker.snowfallInstance
inst.tokens,inst.frameLimit=0,0
s.flow=100
A.drawEdgeSnowfall(tracker,s,db,1,false,C.clock)
assert(not next(pose()))
inst.frameLimit=12
C.clock=C.clock+1
s.flow=101
A.drawEdgeSnowfall(tracker,s,db,1,false,C.clock)
assert(next(pose()))
print("Tracker snowfall registry, family ownership, brush, replay and budget passed.")

-- An independent module uses the regular driver and draws in its own family.
-- Its first deadline wakes once. Subsequent fall changes wake the sleeping pose.
local starts,releases,deadlines,updates=0,0,0,0
local owned
A.registerEffect({
    id="testRibbon",salt=8801,layer="edge",key="tracker",activation={"fall"},channels={"fall"},
    requires={"top"},isActive=function(state) return state.fall>.01 end,
    update=function(item,c)
        updates=updates+1
        if not item.started then item.started=true; starts=starts+1 end
        local x,y=A.edgePoint(c.geometry,"top",.30,2)
        owned=item:quad(1,1,"OverFlake1",x,y+3,0,1,2,2,.8,.9,.9,1)
        if c.reason=="deadline" then deadlines=deadlines+1; return end
        if deadlines==0 then return c.now+.001 end
    end,
    release=function() releases=releases+1 end,
})
C.command("test 19:30 snow heavy")
C.run(2,60)
assert(owned and owned.shown and starts==1 and updates>0 and deadlines==1)
local before=updates
C.command("off")
assert(releases==1 and not owned.shown and not A.nextEdgeEffectDue())
C.run(.5,60)
assert(updates==before and calls==0)
print("A registered effect activates on its selected edge, redraws on a deadline and releases its family.")

local completions={}
for n=1,2 do
    local id="deadline"..n
    A.registerEffect({
        id=id,salt=8801+n,layer="edge",key="tracker",activation={"seed"},channels={"seed"},requires={"top"},
        isActive=function() return true end,
        update=function(item,c)
            if c.reason=="deadline" then
                completions[#completions+1]=item.definition.id
                A.releaseEffect(item)
            else
                return c.now
            end
        end,
        release=function() end,
    })
end
C.command("on")
C.advance(.015)
C.advance(.015)
assert(table.concat(completions,",")=="deadline1,deadline2")
print("Due effects release themselves in stable order without skipping adjacent work.")

-- A due callback during combat must never inspect native anchor geometry.
local combatReleased,combatRun=0,0
A.registerEffect({
    id="combatTimer",salt=8810,layer="edge",key="tracker",activation={"seed"},channels={"seed"},requires={"top"},
    isActive=function() return true end,
    update=function(_,c) combatRun=combatRun+1; return c.now+.01 end,
    release=function() combatReleased=combatReleased+1 end,
})
A.publishEdgeEffects(tracker,s,db,C.clock,false,C.clock)
local realNeeds,realVisible=tracker.needsLayout,tracker.sourceVisible
tracker.needsLayout=function() error("combat geometry read") end
tracker.sourceVisible=function() error("combat visibility read") end
local lock=InCombatLockdown
InCombatLockdown=function() return true end
A.runDueEdgeEffects(C.clock+.1)
assert(combatReleased==1 and combatRun==1)
InCombatLockdown=lock
tracker.needsLayout,tracker.sourceVisible=realNeeds,realVisible
local surface=copy(original)
surface.id,surface.salt,surface.layer="innerEffect",8899,"surface"
assert(not pcall(A.registerEffect,surface))

-- Submit twelve clear quads on each of the seventeen possible parents.
-- Quotas apply across targets, leave room for every parent, and recycle
-- the same textures across releases. A sleeping visible pose costs no starts.
A.registerEffectChannel("load")
A.registerEffectChannel("pulse")
A.registerEffect({
    id="capacity",salt=8911,layer="edge",activation={"load"},channels={"load","pulse"},requires={"top"},
    isActive=function(st) return st.load end,
    update=function(item,c)
        local x,y=A.edgePoint(c.geometry,"top",.30,2)
        for i=1,12 do item:quad(i,1,"OverFlake1",x,y+3,0,1,2,2,.8,.9,.9,1) end
    end,release=function() end,
})
local startTimes,regions={},{}
local countStarts,totalCreated=0,0
A.countBenchmark=function(name,n)
    if name=="Registered effect starts" then
        countStarts=countStarts+n
        startTimes[#startTimes+1]=C.clock
    elseif name=="New textures" then totalCreated=totalCreated+n end
end
local loadState=A.newState(3188)
loadState.load=true
for _,key in ipairs(A.edgeKeys) do
    -- The ribbon already allocated one of the tracker's reserved textures.
    local e=key=="tracker" and tracker or A.newOverhang(key)
    e:bind(tracker.geom)
    regions[#regions+1]=e
    A.publishEdgeEffects(e,loadState,db,C.clock,false,C.clock)
end
assert(countStarts<=12)
for i=1,210 do
    C.clock=C.clock+1/60
    A.runDueEdgeEffects(C.clock)
end
assert(totalCreated<=96 and countStarts>=90)
for _,e in ipairs(regions) do
    local group=e.pool["effect/capacity"]
    local visible=0
    for _,r in pairs(group or {}) do if r.shown then visible=visible+1 end end
    assert(visible>=4,"each target gets a turn")
end
local first=1
for i,t in ipairs(startTimes) do
    while startTimes[first]+1<=t do first=first+1 end
    assert(i-first+1<=48,"rolling start cap exceeded")
end
local firstFrame=1
for i,t in ipairs(startTimes) do
    if t~=startTimes[firstFrame] then firstFrame=i end
    assert(i-firstFrame+1<=12,"frame start cap exceeded")
end
local creations=totalCreated
local alreadyStarted=countStarts
loadState.pulse=1
for _,e in ipairs(regions) do A.publishEdgeEffects(e,loadState,db,C.clock,false,C.clock) end
assert(countStarts==alreadyStarted)
loadState.load=false
for _,e in ipairs(regions) do A.publishEdgeEffects(e,loadState,db,C.clock,false,C.clock) end
loadState.load=true
for _,e in ipairs(regions) do A.publishEdgeEffects(e,loadState,db,C.clock,false,C.clock) end
for i=1,210 do C.clock=C.clock+1/60; A.runDueEdgeEffects(C.clock) end
assert(totalCreated==creations and countStarts>alreadyStarted)
print("Combat release, aggregate texture and start limits, fair admission and warm reuse passed.")
