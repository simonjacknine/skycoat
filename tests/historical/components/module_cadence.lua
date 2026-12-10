local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local state,edge=A.newState(11),A.runtime.edges.tracker
local options={effekt=2,reduced=false}
local first,updates
A.registerEffectChannel("fixturePhase")
A.registerEffectChannel("fixtureMass")
A.registerEffect({id="meltProbe",key="tracker",layer="edge",salt=90817,
    channels={"fixturePhase","fixtureMass"},activation={"fixturePhase"},requires={"top"},
    isActive=function(s) return s.fixturePhase~=nil end,
    cadence=function(s) return s.fixturePhase end,
    update=function(instance,context)
        first=first or context.now
        updates=(updates or 0)+1
    end,release=function() end})
local function publish(phase)
    state.fixturePhase=phase
    A.publishEdgeEffects(edge,state,options,0,false,C.clock)
end
local function wait(t) C.clock=C.clock+t; A.runDueEdgeEffects(C.clock) end
publish("resting")
wait(1)
assert(updates==1 and A.nextEdgeEffectDue()==nil)
publish("fast")
wait(.066)
assert(updates==2)
wait(.001)
assert(updates==3,"registered fast module missed its 15 Hz deadline")
publish("gentle")
wait(.199)
assert(updates==4)
wait(.002)
assert(updates==5)
publish("material")
wait(.0015)
state.fixtureMass=.02
publish("material")
assert(updates==6)
wait(.0006)
assert(updates==7)
publish("resting")
wait(4)
assert(updates==8 and A.nextEdgeEffectDue()==nil)
A.runtime.effectRate=0
publish("fast")
wait(.5)
assert(updates==9 and A.nextEdgeEffectDue()==nil)
A.runtime.effectRate=1
options.reduced=true
publish("gentle")
wait(.5)
assert(updates==10 and A.nextEdgeEffectDue()==nil)
A.runtime.simulationRate=2
publish("material")
wait(.0008)
assert(updates==11)
wait(.0003)
assert(updates==12,"fast material rate must scale material deadlines in reduced motion")
print("Registered modules can enter and leave material, gentle, fast, and event-driven cadence.")
