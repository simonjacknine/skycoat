local C=dofile("tests/client.lua")
-- The generic tracker/minimap tests place their mock frame near (250,250).
-- Keep the minimap in its stock upper corner above the bottom action-bar stack.
MinimapBackdrop.x,MinimapBackdrop.y=870,870
local main=dofile("tests/action_fixture.lua")(C)
local A=C.load()
local R=A.runtime
local function refresh() C.layout("EDIT_MODE_LAYOUTS_UPDATED") end
local function deposits(key)
    local edge=R.edges[key]
    assert(edge.active and edge.frame:IsVisible() and edge.frame:GetParent()==UIParent,key)
    for _,particle in pairs(edge.pool.bank or {}) do
        if particle.shown then return true end
    end
    return false
end
local function xpBar()
    local container=C.native(UIParent,"Frame",480,35,540,11)
    MainStatusTrackingBarContainer=container
    container.BarFrameTexture=C.native(container,"Texture",480,35,548,16,"UI-HUD-ExperienceBar-Frame")
    local track=C.native(container,"Frame",480,35,540,11)
    track.isExpBar=true
    track.ExhaustionTick=C.native(track,"Button",590,36,10,20)
    track.OverlayFrame=C.native(track,"Frame",480,35,540,11)
    track.OverlayFrame.Text=C.native(track.OverlayFrame,"FontString",480,44,60,12)
    container.GetShownBar=function() return track end
    return container,track
end

local container,track=xpBar()
do
    local slot=A.newEdgeScratch and A.newEdgeScratch()
    local other=A.newEdgeScratch and A.newEdgeScratch()
    local ui={}
    local function inspect() return A.experienceEdges(slot) end
    local function resolve(buffer) return A.resolveEdges("xp",nil,nil,nil,ui,false,buffer) end
    local function buffered() return resolve(slot) end
    local originalBox=A.edgeBox
    local unbuffered=0
    A.edgeBox=function(obj,anchor,pad,ax,ay,scale,out)
        if not out then unbuffered=unbuffered+1 end
        return originalBox(obj,anchor,pad,ax,ay,scale,out)
    end
    local function measure(scan)
        for i=1,4 do assert(scan()) end
        collectgarbage("collect")
        collectgarbage("stop")
        assert(scan())
        local before=collectgarbage("count")
        unbuffered=0
        for i=1,100 do assert(scan()) end
        local kb=collectgarbage("count")-before
        collectgarbage("restart")
        return kb,unbuffered
    end
    local rawKB,rawBoxes=measure(inspect)
    local resolvedKB,resolvedBoxes=measure(buffered)
    A.edgeBox=originalBox
    print(("100 unchanged XP scans: native %.2f KiB (%d unbuffered boxes), resolved %.2f KiB (%d)"):format(
        rawKB,rawBoxes,resolvedKB,resolvedBoxes))
    assert(rawKB<2 and resolvedKB<2 and rawBoxes==0 and resolvedBoxes==0,"native XP queries allocated warm geometry")
    local standalone=assert(resolve())
    local published=assert(buffered())
    local art=container.BarFrameTexture
    assert(published==slot.geometry and A.sameEdges(published,standalone) and #published.segments==4)
    local rim,line,interior=published.rim,published.segments[1],published.blocks[1]
    assert(rim~=standalone.rim and line~=standalone.segments[1] and interior~=standalone.blocks[1])
    local corner=A.uiOuterEdge(track,art,"rect",4)
    local original=A.uiOuterEdge(track,art,"rect",4)
    corner.rim.top,corner.segments[1].x1,corner.blocks[1].left=0,0,0
    assert(original.rim.top==art.h/2 and original.segments[1].x1<0 and original.blocks[1].left<0)
    track.w=320
    track.OverlayFrame.Text.visible=false
    local narrow=assert(resolve(other))
    assert(narrow==other.geometry and narrow.anchor==track and narrow.width==320)
    assert(A.sameEdges(narrow,assert(resolve())) and not A.sameEdges(narrow,published))
    assert(A.sameEdges(standalone,published) and published.anchor==art and #narrow.blocks<#published.blocks)
    track.ExhaustionTick.forbidden=true
    assert(not resolve(other),"an unreadable XP tick reused old geometry")
    local secondary=C.native(UIParent,"Frame",230,640,120,7)
    local secondTrack=C.native(secondary,"Frame",230,640,120,7)
    local secondArt=C.native(secondary,"Texture",230,640,124,11,"UI-HUD-ExperienceBar-Frame")
    secondTrack.isExpBar=true
    secondary.BarFrameTexture,secondary.bars=secondArt,{secondTrack}
    SecondaryStatusTrackingBarContainer=secondary
    local fallback=assert(resolve(other))
    assert(fallback.owner==secondTrack and fallback.anchor==secondArt and A.sameEdges(fallback,assert(resolve())))
    SecondaryStatusTrackingBarContainer=nil
    track.ExhaustionTick.forbidden=false
    track.w=540
    track.OverlayFrame.Text.visible=true
    local getShownBar=container.GetShownBar
    local nested
    container.GetShownBar=function(owner)
        if not nested then
            nested=true
            nested=assert(A.experienceEdges(slot))
        end
        return getShownBar(owner)
    end
    local restored=assert(buffered())
    container.GetShownBar=getShownBar
    assert(nested~=restored and nested.owner==track and nested.segments[1]~=line)
    assert(restored.rim==rim and restored.segments[1]==line and restored.blocks[1]==interior)
    assert(A.sameEdges(restored,standalone))
    art.w=5
    local centerReads=0
    art.GetCenter=function() centerReads=centerReads+1; return art.x,art.y end
    assert(not A.uiOuterEdge(track,art,"rect",4,other) and centerReads==0,"undersized XP art read its transform")
    art.w,art.GetCenter=548,nil
end
C.command("test night snow heavy")
local function snowCoverage(key)
    local area,low,high=0,math.huge,0
    for _,patch in pairs(R.edges[key].pool.bank or {}) do
        if patch.shown then
            area=area+patch.w*patch.h
            low,high=math.min(low,patch.h),math.max(high,patch.h)
        end
    end
    return area,high-low
end
C.run(2)
local first=snowCoverage("actionbar")
C.run(16)
local mature,variation=snowCoverage("actionbar")
assert(mature>first*2 and variation>1,"main-bar snow must build unevenly over time")
assert(deposits("actionbar") and deposits("xp"),"main action bar and XP without auxiliary bars")
assert(R.edges.xp.geom.owner==track and R.edges.xp.geom.anchor==container.BarFrameTexture)
assert(not A.edgeClear(R.edges.xp.geom,0,10,0,1,4,2),"XP text outside the frame")
track.w=320
refresh()
assert(R.edges.xp.geom.anchor==track and R.edges.xp.geom.width==320,"resized experience bar")
track.w=540
track.isExpBar=false
refresh()
assert(not R.edges.xp.active,"reputation in the same container")
track.isExpBar=true
container.visible=false
refresh()
assert(not R.edges.xp.active and R.edges.actionbar.active)
container.visible=true

-- A 45-unit button inside a 47-unit grid step. AddRow art in the shipped
-- action-button template extends six units below and to the right of it.
local positions={{500,100},{500,147},{500,194},{968,510},{921,510},{400,728},{400,790},{400,852}}
local function makeBar(index)
    local key="actionbar"..index
    local name=A.actionBarNames[key]
    local count=index<=5 and 12 or index==8 and 1 or 6
    local vertical=index==4 or index==5
    local width=vertical and 45 or count*47-2
    local height=vertical and count*47-2 or 45
    local x,y=unpack(positions[index])
    local bar=C.native(UIParent,"Frame",x,y,width,height)
    _G[name]=bar
    bar.isHorizontal,bar.numRows,bar.isNormalBar=not vertical,1,true
    bar.buttonTemplate="MultiBar"..(index-1).."ButtonTemplate"
    bar.actionButtons,bar.shownButtonContainers={},{}
    for i=1,12 do
        local bx=vertical and x or x-width/2+22.5+(i-1)*47
        local by=vertical and y+height/2-22.5-(i-1)*47 or y
        local c=C.native(bar,"Frame",bx,by,45,45)
        local b=C.native(c,"Button",bx,by,45,45)
        b.objectType="CheckButton"
        b.container,b.bar,b.index=c,bar,i
        b.SlotArt=C.native(b,"Texture",bx,by,45,45,"ui-hud-actionbar-iconframe-slot")
        b.SlotArt.visible=false
        b.SlotBackground=C.native(b,"Texture",bx,by,45,45,"UI-HUD-ActionBar-IconFrame-Background")
        local atlas=index%2==0 and "UI-HUD-ActionBar-IconFrame-AddRow" or "UI-HUD-ActionBar-IconFrame-AddRow-C60"
        b.NormalTexture=C.native(b,"Texture",bx+3,by-3,51,51,atlas)
        c.visible=i<=count
        b.visible=index<=5 or i~=3
        bar.actionButtons[i]=b
        if c.visible then bar.shownButtonContainers[#bar.shownButtonContainers+1]=c end
        _G[name.."Button"..i]=b
    end
    return bar
end
for i=2,5 do makeBar(i) end
refresh()
local function visibleCount(key,family)
    local n=0
    for _,r in pairs(R.edges[key].pool[family] or {}) do
        if r.shown then
            n=n+1
            assert(A.edgeClear(R.edges[key].geom,r.x,r.y,r.nx,r.ny,r.w*.5,r.h*.5),key.." "..family)
        end
    end
    return n
end
for _,key in ipairs({"actionbar","actionbar2","actionbar3","actionbar4","actionbar5","actioncapleft","actioncapright"}) do
    assert(deposits(key),key.." must carry settled snow with 2–5 enabled")
    assert(visibleCount(key,"flakes")>0,key.." must carry falling flakes with 2–5 enabled")
end
assert(visibleCount("actionbar3","bank")>=5,"the exposed top row needs multiple snow patches")
-- Three empty slots in the middle of bar 2 leave a real shelf across bar 1.
-- Redistribute onto that opening even though every other top position is covered.
for i=4,6 do MultiBarBottomLeft.actionButtons[i].visible=false end
refresh()
local mainTop=R.edges.actionbar.geom.groups.snow
assert(mainTop.length>95 and deposits("actionbar") and visibleCount("actionbar","flakes")>0)
for _,ledge in ipairs(mainTop) do assert(ledge.ny==1 and ledge.x1>-155 and ledge.x2<5) end
for i=4,6 do MultiBarBottomLeft.actionButtons[i].visible=true end
MultiBarBottomRight.visible=false
refresh()
assert(not R.edges.actionbar3.frame:IsShown() and deposits("actionbar2"))
assert(R.edges.actionbar2.geom.groups.snow.length>400 and visibleCount("actionbar2","bank")>=5)
MultiBarBottomRight.visible=true
refresh()
local cap=main.bar.EndCaps.RightEndCap
cap.visible=false
C.advance(.15)
assert(not R.edges.actioncapright.frame:IsShown() and R.edges.actioncapleft.frame:IsShown())
cap.visible=true
local prev=cap.Texture.atlas
cap.Texture.atlas="UI-HUD-ActionBar-Gryphon-Right-C60"
refresh()
assert(deposits("actioncapright") and R.edges.actioncapright.geom.anchor==cap.Texture)
cap.Texture.atlas=prev
for i=6,8 do makeBar(i) end
refresh()
for i=2,8 do
    local key="actionbar"..i
    local bar=_G[A.actionBarNames[key]]
    assert(deposits(key),key.." must draw visible snow")
    assert(R.edges[key].geom.owner==bar and R.edges[key].geom.anchor==bar)
    assert(#R.edges[key].geom.segments>=4)
end
C.command("module actionbar off")
for key in pairs(A.actionBarNames) do assert(not R.edges[key].active,key) end
for key in pairs(A.actionCaps) do assert(not R.edges[key].frame:IsShown(),key) end
assert(R.edges.xp.active)
C.command("module actionbar on")
C.command("status")
assert(table.concat(C.messages,"\n"):find("Action Bars active [1, 2, 3, 4, 5, 6, 7, 8]",1,true),
    "status must list the individual bars Skycoat has actually bound")
C.command("module xp off")
assert(not R.edges.xp.active and R.edges.actionbar5.active)
MultiBarLeft.visible=false
refresh()
assert(not R.edges.actionbar5.active and R.edges.actionbar4.active)

-- Main-bar artwork can be disabled independently in Edit Mode. Its button
-- borders still carry deposits even with no additional action bars enabled.
for key,name in pairs(A.actionBarNames) do
    if key~="actionbar" then _G[name].visible=false end
end
main.bar.hideBarArt=true
main.bar.BorderArt.visible=false
main.bar.EndCaps.visible=false
for _,b in ipairs(main.buttons) do
    b.SlotArt.visible=false
    b.SlotBackground=C.native(b,"Texture",b.x,b.y,b.w,b.h,"UI-HUD-ActionBar-IconFrame-Background")
    b.NormalTexture.atlas="UI-HUD-ActionBar-IconFrame-AddRow"
end
refresh()
assert(deposits("actionbar") and R.edges.actionbar.geom.anchor==main.bar)
print("Numbered bars, single-bar layouts, hidden spacers and independent XP coatings passed.")
