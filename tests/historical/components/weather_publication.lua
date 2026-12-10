local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local A=dofile("tests/historical/contour_fixture.lua")(C)
local R=A.runtime
local tracker,target=R.edges.tracker,R.edges.target
local db={effekt=2,reduced=false}
local s=A.newState(7)
local calls={}
A.registerEffectChannel("testCover")
A.registerEffect({
    id="coverProbe",salt=95321,layer="edge",channels={"testCover"},activation={"testCover"},requires={"top"},
    isActive=function(state) return (state.testCover or 0)>0 end,
    update=function(instance,c)
        assert(c.phases==R.effectPhases)
        local values=calls[instance.edge.key]
        if not values then values={}; calls[instance.edge.key]=values end
        values[#values+1]=c.state.testCover
    end,
    release=function() end,
})
local function publish(amount,withTracker)
    s.testCover=amount
    A.beginEffectPublication(s)
    A.publishEdgeEffects(target,s,db,0,false,GetTime())
    if withTracker then A.publishEdgeEffects(tracker,s,db,0,false,GetTime()) end
    A.endEffectPublication()
end
publish(.3,true)
publish(.3,true)
assert(#calls.tracker==1 and #calls.target==1)
A.releaseEdgeEffects(tracker)
publish(.6,false)
publish(.2,false)
publish(.2,true)
assert(#calls.tracker==2 and calls.tracker[2]==.2)
assert(#calls.target==3 and calls.target[3]==.2)
publish(0,true)
assert(not tracker.effectBinding.instances[A.effects.coverProbe])
print("Visible subscribers share changes and resumed modules receive the current material immediately.")
