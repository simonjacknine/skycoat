local C=dofile("tests/client.lua")
local units=dofile("tests/unit_fixture.lua")(C)
-- In the client GetTexCoord returns eight scalars, without building a Lua table.
local originalUV={0,0,0,1,1,0,1,1}
units.player.PlayerFrameContainer.FrameTexture.uv=originalUV
units.target.TargetFrameContainer.FrameTexture.uv=originalUV
local native=getmetatable(UIParent)
local calls={size=0,scale=0,center=0,regions=0,children=0}
local function count(method,key)
    local original=native[method]
    native[method]=function(self,...)
        calls[key]=calls[key]+1
        return original(self,...)
    end
end
count("GetSize","size")
count("GetCenter","center")
count("GetRegions","regions")
count("GetChildren","children")
function native:GetNumRegions() return #self.regions end
function native:GetNumChildren() return #self.children end
function native:IsAnchoringSecret() return self.privateAnchors or false end
-- The client returns the inherited scale in a single call to its widget API.
function native:GetEffectiveScale()
    calls.scale=calls.scale+1
    local ancestor=self
    while ancestor and not ancestor.scale do ancestor=ancestor.parent end
    return ancestor and ancestor.scale or 1
end
local A=C.load()
-- The driver has separate writable slots for currently displayed and candidate layouts.
local playerSlot=A.newEdgeScratch and A.newEdgeScratch()
local targetSlot=A.newEdgeScratch and A.newEdgeScratch()
local target=units.target
local contextual=target.TargetFrameContent.TargetFrameContentContextual
local art=target.TargetFrameContainer.FrameTexture
local function clear(g,x)
    return A.edgeClear(g,x,28,0,1,2,1)
end
local function targetEdges() return assert(A.unitEdges("target")) end
local function unitSample()
    assert(A.unitEdges("player",playerSlot))
    assert(A.unitEdges("target",targetSlot))
end
unitSample()
for key in pairs(calls) do calls[key]=0 end
for i=1,100 do unitSample() end
print(("100 player and target layout pairs: size=%d scale=%d center=%d regions=%d children=%d")
    :format(calls.size,calls.scale,calls.center,calls.regions,calls.children))
local noRescans=calls.regions==0 and calls.children==0
local boundedReads=calls.size==0 and calls.scale<4000 and calls.center<400
local function unitAllocationSample()
    local before=collectgarbage("count")
    for i=1,100 do unitSample() end
    return collectgarbage("count")-before
end
collectgarbage("collect")
collectgarbage("stop")
unitAllocationSample()
unitAllocationSample()
local unitKiB=unitAllocationSample()
collectgarbage("restart")
print(("100 warmed unit layout pairs: %.2f KiB allocated"):format(unitKiB))

local keys={minimap=true}
local panel=C.native(UIParent,"Frame",400,450,100,30)
local other=C.native(UIParent,"Frame",600,450,100,30)
local geometry=A.uiOuterEdge(panel,panel,"rect")
local attachments={panel}
local signal
A.onUIAdapterChanged=nil
A.registerUIAdapter({id="Steady",keys={"minimap","tracker"},inspect=function(key)
    if key=="minimap" then return geometry,true,nil,attachments end
end,subscribe=function(fn) signal=fn end})
local snapshot=A.inspectUI(keys)
local nestedKeys
A.onUIAdapterChanged=function(changed)
    if changed.minimap then
        signal("tracker")
        assert(changed.minimap and not changed.tracker)
    else
        nestedKeys=changed
    end
end
local function adapterSample()
    signal("minimap")
    A.inspectUI(keys,snapshot)
end
local function allocationSample()
    local before=collectgarbage("count")
    for i=1,500 do adapterSample() end
    return collectgarbage("count")-before
end
collectgarbage("collect")
collectgarbage("stop")
allocationSample()
local allocated=allocationSample()
collectgarbage("restart")
print(("500 stable scans with nested single-key notifications: %.2f KiB allocated"):format(allocated))
assert(nestedKeys.tracker and not nestedKeys.minimap)
assert(allocated<1,"steady adapter signals and snapshot inspections must reuse their buffers")
assert(noRescans,"stable public containers must reuse their known members")
assert(boundedReads,"repeated unit anchor queries must stay bounded")
assert(unitKiB<1,"warmed native layout slots must reuse their obstacle and geometry storage")

local first=snapshot.minimap
attachments[1]=other
geometry.rim.right=42
local second=A.inspectUI(keys).minimap
assert(first.obstacles[1]==panel and second.obstacles[1]==other)
assert(first.geometry.rim.right==50 and second.geometry.rim.right==42,
    "published geometry must survive a provider editing its source")
A.inspectUI(keys,snapshot)
assert(first.obstacles[1]==panel and first.geometry.rim.right==50,
    "a retained entry must survive another scan into the same snapshot")

A.onUIAdapterChanged=nil
A.unregisterUIAdapter("Steady")
local outer=true
A.registerUIAdapter({id="First",keys={"minimap"},inspect=function()
    return nil,true,outer and panel or other
end})
A.registerUIAdapter({id="Last",keys={"minimap"},inspect=function()
    if outer then
        outer=false
        local inside=A.inspectUI(keys).minimap
        assert(inside.obstacles[1]==other)
        outer=true
    end
    return nil,true,other
end})
local collision=A.inspectUI(keys).minimap
assert(collision.provider==nil and #collision.obstacles==2 and collision.obstacles[1]==panel
    and collision.obstacles[2]==other,"recursive scans must keep their own obstacle lists")
A.unregisterUIAdapter("Last")
A.registerUIAdapter({id="Replacement",keys={"minimap"},inspect=function()
    A.unregisterUIAdapter("First")
    return nil,true,other
end})
local survivor=A.inspectUI(keys).minimap
assert(survivor.provider=="Replacement" and #survivor.obstacles==1 and survivor.obstacles[1]==other,
    "a provider removed by a later inspector must release its claim in the same snapshot")
A.unregisterUIAdapter("Replacement")

local activated=0
C_AddOns={IsAddOnLoaded=function() return false end}
A.registerUIAdapter({id="LeaveOnLoad",addons={"FixtureUI"},keys={"minimap"},inspect=function() end,
    subscribe=function() A.unregisterUIAdapter("LeaveOnLoad") end})
A.registerUIAdapter({id="StayOnLoad",addons={"FixtureUI"},keys={"tracker"},inspect=function() return nil,true,panel end,
    subscribe=function() activated=activated+1 end})
local loaded=A.uiAddonLoaded("FixtureUI")
assert(loaded.tracker and activated==1 and A.inspectUI().tracker.provider=="StayOnLoad")
assert(not A.uiAddonLoaded("FixtureUI"))
A.unregisterUIAdapter("StayOnLoad")

local raw1,raw2=targetEdges(),targetEdges()
assert(raw1.blocks[1]~=raw2.blocks[1] and raw1.segments[1]~=raw2.segments[1],
    "standalone layout descriptions must have independently writable rows")
local live=A.unitEdges("target",targetSlot)
assert(live==targetSlot.geometry and live.blocks[1]~=raw1.blocks[1])
local swap=A.newEdgeScratch()
local ui={}
local player=assert(A.resolveEdges("player",nil,nil,nil,ui,nil,swap))
assert(player==swap.geometry and player.portraitRim and player.disks)
local swapped=assert(A.resolveEdges("target",nil,nil,nil,ui,nil,swap))
assert(swapped==swap.geometry and swapped.owner==target and not swapped.portraitRim and not swapped.disks)
local host,mapArt,arcs=A.findSurface("minimap",ui)
local map=assert(A.resolveEdges("minimap",host,mapArt,arcs,ui,nil,swap))
assert(map==swap.geometry and map.owner==host and not map.standby and not map.portraitRim
    and not map.disks and map.groups.all[1]==map.segments[1])
assert(clear(targetEdges(),-55))
local badge=C.native(contextual,"Texture",target.x-55,target.y+28,8,8)
assert(not clear(targetEdges(),-55))
badge.visible=false
assert(clear(targetEdges(),-55))
badge.visible=true
badge.y=badge.y+40
assert(clear(targetEdges(),-55))
-- A reparent and an addition between polls can leave the child count unchanged.
for i,obj in ipairs(contextual.regions) do
    if obj==badge then table.remove(contextual.regions,i); break end
end
badge.parent=UIParent
local replacement=C.native(contextual,"Texture",target.x-40,target.y+28,8,8)
assert(not clear(targetEdges(),-40))
replacement.GetParent=function() error("parent withheld") end
assert(not clear(targetEdges(),-40),"a public member with a private parent can use fresh enumeration")
replacement.GetParent=nil
replacement.forbidden=true
assert(not A.unitEdges("target"),"a previously public obstacle can become forbidden")
replacement.forbidden=nil
local secret={}
issecretvalue=function(v) return rawequal(v,secret) end
contextual.GetNumRegions=function() return secret end
assert(not A.unitEdges("target"),"a cached list cannot stand in for a private hierarchy")
contextual.GetNumRegions=nil
art.GetEffectiveScale=function() return secret end
assert(not A.unitEdges("target"),"a cached anchor scale cannot hide a new restriction")
art.GetEffectiveScale=nil
art.privateAnchors=true
assert(not A.unitEdges("target"),"the cached dimensions must respect anchoring restrictions")
art.privateAnchors=nil
art.w=300
assert(not A.unitEdges("target"),"a silent texture resize must invalidate the dimension check")
art.w=194
assert(targetEdges())
art.scale=1.5
assert(not A.unitEdges("target"),"a silently rescaled decoration no longer matches its owner")
art.scale=nil
assert(targetEdges())
for _,event in ipairs({"UI_SCALE_CHANGED","EDIT_MODE_LAYOUTS_UPDATED","DISPLAY_SIZE_CHANGED"}) do
    unitSample()
    calls.size,calls.regions,calls.children=0,0,0
    C.event(event)
    assert(calls.size==0 and calls.regions==0,"event handlers must only invalidate the cached layout")
    unitSample()
    assert(calls.size>0 and calls.regions>0 and calls.children>0,"the next unit resolve must refresh "..event)
end
print("Stable adapter snapshots, UI calls, hierarchy replacement, resizing and secret transitions passed")
