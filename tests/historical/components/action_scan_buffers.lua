local C=dofile("tests/client.lua")
local fixture=dofile("tests/action_fixture.lua")(C)
local A=dofile("tests/historical/contour_fixture.lua")(C)
local bar=fixture.bar
local cap=bar.EndCaps.LeftEndCap
local scratch=A.newEdgeScratch()
local capScratch=A.newEdgeScratch()
local getBox=A.edgeBox
local boxes=0
A.edgeBox=function(obj,anchor,pad,x,y,scale,out)
    if not out then boxes=boxes+1 end
    return getBox(obj,anchor,pad,x,y,scale,out)
end
local function measure(name,inspect)
    for i=1,4 do assert(inspect()) end
    collectgarbage("collect")
    collectgarbage("stop")
    assert(inspect())
    local before=collectgarbage("count")
    boxes=0
    for i=1,100 do assert(inspect()) end
    local delta=collectgarbage("count")-before
    collectgarbage("restart")
    print(("100 unchanged %s inspections: %.2f KiB, %d unbuffered boxes"):format(name,delta,boxes))
    return delta,boxes
end
local function inspect() return A.actionEdges(nil,"actionbar",scratch) end
local function inspectCap() return A.actionCapEdges("actioncapleft",capScratch) end
local barKB,barBoxes=measure("native bar",inspect)
cap.Texture.atlas="ui-hud-actionbar-gryphon-left-c60-2x"
local capKB,capBoxes=measure("C60 cap",inspectCap)
local resolvedSlot,ui=A.newEdgeScratch(),{}
local function resolve() return A.resolveEdges("actionbar",nil,nil,nil,ui,false,resolvedSlot) end
local resolvedKB=measure("resolved bar including snow ledges",resolve)

local published=assert(A.actionEdges())
local saved=assert(inspect())
local originalRight=saved.segments[1].x2
assert(originalRight==published.segments[1].x2)
local blockRight=saved.blocks[1].right
local other=A.newEdgeScratch()
fixture.layout{rows=3,count=8}
local resized=assert(A.actionEdges(nil,"actionbar",other))
assert(resized.segments[1].x2~=originalRight)
assert(saved.segments[1].x2==originalRight and saved.blocks[1].right==blockRight)
assert(published.segments[1].x2==originalRight and published.blocks[1].right==blockRight)
local nested=false
local function validate(b,g,slot,container)
    if not nested then
        nested=true
        assert(A.actionEdges(nil,"actionbar"))
        assert(A.actionCapEdges("actioncapleft",other))
    end
    return A.stockActionButton(b,slot,container)
end
local outer=assert(A.actionEdges(validate,"actionbar",other),"nested independent inspection overwrote the outer grid")
assert(outer.owner==bar and outer.anchor==bar.BorderArt,"reentrant cap inspection replaced the outer bar")
fixture.buttons[2].HotKey.forbidden=true
assert(not inspect(),"reused geometry concealed a newly forbidden nested label")
fixture.buttons[2].HotKey.forbidden=false
assert(inspect(),"a read failure contaminated the next scan")
assert(barBoxes==0 and capBoxes==0,"unchanged action controls allocated temporary rectangles")
assert(barKB<2 and capKB<2,"warm action inspection allocated transient geometry")
assert(resolvedKB<2,"measuring stable snow ledges allocated transient geometry")
