local C=dofile("tests/client.lua")
local A=C.load()
local ui={}
local mh,ma,arcs=A.findSurface("minimap",ui)
local th,ta=A.findSurface("tracker",ui)
assert(ma and ta)
A.runtime.nativeTrackerRequested=true
local function scratch() return A.newEdgeScratch and A.newEdgeScratch() or {} end
local first,second=scratch(),scratch()
local function map(slot,mask)
    return A.resolveEdges("minimap",mh,ma,mask or arcs,ui,nil,slot)
end
local function tracker(slot)
    return A.resolveEdges("tracker",th,ta,nil,ui,nil,slot)
end

-- Keep the validation result independent of the active renderer and of public
-- snapshots that did not volunteer their own reusable buffer.
local plain=assert(map())
local original=assert(map(first))
local contacts=#original.segments
local one=assert(map(second,1))
assert(#one.segments<contacts and #original.segments==contacts and #plain.segments==contacts)
assert(A.sameEdges(original,plain) and not A.sameEdges(one,plain))
local pin=C.native(Minimap,"Button",345,252,24,24)
pin.Icon=true
local obstacle=assert(map(second))
assert(not A.sameEdges(original,obstacle) and obstacle.mapLips and #obstacle.mapLips>0)
pin.visible=false
assert(A.sameEdges(assert(map(second)),plain),"a removed control left a rail or a blocker in the reused geometry")
pin.forbidden=true
assert(not map(second),"inaccessible native decoration must invalidate the entire probe")
pin.forbidden=false
assert(A.sameEdges(assert(map(second)),plain),"a failed probe poisoned the next safe layout")

local held=assert(tracker(first))
local separate=assert(tracker())
assert(held.trackerGuard and A.sameEdges(held,separate))
local headerText=th.Text
headerText.visible=false
local fewer=assert(tracker(second))
assert(not A.sameEdges(held,fewer) and #held.blocks==#separate.blocks)
for _,entry in ipairs(fewer.trackerGuard) do
    if entry.object==headerText then assert(not entry.box,"a hidden watched region retained its previous collision box") end
end
headerText.visible=true
assert(A.sameEdges(held,assert(tracker(second))))
A.runtime.nativeTrackerRequested=false
assert(not tracker(second).trackerGuard)
A.runtime.nativeTrackerRequested=true
assert(A.sameEdges(held,assert(tracker(second))))

local flight={geom=held}
assert(A.trackerFlightGeometryReady(flight))
headerText.visible=false
flight.geom=assert(tracker(first))
local oldY=headerText.y
headerText.visible,headerText.y=true,ta.y+.35*ta.h+4
assert(not A.trackerFlightGeometryReady(flight),"a refreshed tracker reused the prior layout's flight guard from this tick")
headerText.y=oldY

local nested
local originalRect=headerText.GetRect
function headerText:GetRect()
    if not nested then nested=assert(map(second,1)) end
    return originalRect(self)
end
local outer=assert(tracker(second))
headerText.GetRect=nil
assert(outer.owner==th and nested.owner==mh and outer~=nested,"a nested inspection overwrote a geometry under construction")

local top=outer.groups.top[1]
local x2,y2,reads=top.x2,top.y2,0
top.x2,top.y2=nil,nil
setmetatable(top,{__index=function(_,k)
    if k=="x2" then reads=reads+1; return x2 end
    if k=="y2" then reads=reads+1; return y2 end
end})
for i=1,20 do
    local x,y,nx,ny=A.edgePoint(outer,"top",.5,4)
    assert(math.abs(x-(top.x1+x2)*.5)<1e-10 and y==top.y1 and nx==0 and ny==1)
end
setmetatable(top,nil)
top.x2,top.y2=x2,y2
assert(reads==0,"sampling a measured straight rail rebuilt its direction from its endpoints")

local function allocation(probe,slot)
    for i=1,3 do assert(probe(slot)) end
    collectgarbage("collect")
    collectgarbage("stop")
    assert(probe(slot)) -- A full collection can shrink the interpreter's call stack.
    local before=collectgarbage("count")
    for i=1,120 do assert(probe(slot)) end
    local kb=collectgarbage("count")-before
    collectgarbage("restart")
    return kb
end
local mapKB,trackerKB=allocation(map,first),allocation(tracker,second)
print(("120 native edge samples: minimap %.3f KiB, tracker %.3f KiB."):format(mapKB,trackerKB))
assert(mapKB<2 and trackerKB<2,"unchanged native edge probes allocated geometry on every brush or idle check")
