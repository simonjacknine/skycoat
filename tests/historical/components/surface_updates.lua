local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local surface=A.runtime.surfaces.tracker
local state=A.newState(1729)
local light,options={},{effekt=2}
A.mixLight(light,720,true)
state.sites.snow[1].mass=.6
state.rain=.8
local function draw(clock) surface:draw(state,light,options,clock,false,true) end
draw(0)
local snow=surface.snow[1]
local initialAlpha=snow.alpha
local oldSmooth=A.smooth
local smoothCalls=0
A.smooth=function(...) smoothCalls=smoothCalls+1; return oldSmooth(...) end
draw(0)
assert(smoothCalls==0 and snow.alpha==initialAlpha,"a stable interior rebuilt deposits or moving families")
state.flow=state.flow+.1
draw(.1)
assert(smoothCalls>0 and smoothCalls<=#surface.drops,"rain playback rebuilt unrelated effect families")
state.rain=0
draw(.2)
for _,drop in ipairs(surface.drops) do assert(drop.alpha==0) end
state.sites.snow[1].mass=.3
draw(.3)
assert(snow.alpha<initialAlpha and snow.alpha>0,"a local transition with unchanged aggregate mass was skipped")
state.sites.snow[1].mass=0
draw(.4)
assert(snow.alpha==0 and surface.crust[1].alpha==0)
state.flow=1
smoothCalls=0
draw(.5)
assert(smoothCalls==0,"inactive particle families continued to update")
A.smooth=oldSmooth
-- A hidden tracker can miss several changes, including a reversal during thaw.
state.sites.snow[1].mass=.85
draw(1)
local originalCrust=surface.crust[1].alpha
state.melt=.6
draw(2)
assert(surface.crust[1].alpha<originalCrust and surface.crust[1].alpha>0)
local host,art,arcs=surface.frame:GetParent(),surface.art,surface.openArcs
surface:hide()
state.sites.snow[1].mass=.67
state.melt=.2
assert(surface:bind(host,art,arcs))
draw(5)
local alpha=surface.crust[1].alpha
local fresh=A.newSurface("tracker")
assert(fresh:bind(host,art,arcs))
fresh:draw(state,light,options,5,false,true)
assert(alpha==fresh.crust[1].alpha and alpha>0 and snow.alpha==fresh.snow[1].alpha,
    "a revealed tracker should immediately reflect current deposits and melt")
print("Stable interior layers are retained and moving rain, transitions and final hides remain independent.")
