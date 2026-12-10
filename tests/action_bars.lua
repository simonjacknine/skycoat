local C=dofile("tests/client.lua")
-- The generic tracker/minimap tests place their mock frame near (250,250).
-- Keep the minimap in its stock upper corner above the bottom action-bar stack.
MinimapBackdrop.x,MinimapBackdrop.y=870,870
local main=dofile("tests/action_fixture.lua")(C)
local A=C.load()
local R=A.runtime
local function refresh() C.layout("EDIT_MODE_LAYOUTS_UPDATED") end
local function bare(key)
    local edge=R.edges[key]
    assert(A.weatherTargets[key] and not A.profileRenderer:isBound(key),key)
    assert(not edge.active and not edge.geom and not edge.frame,key)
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
C.run(2)
bare("actionbar")
bare("actioncapleft")
bare("actioncapright")
bare("xp")
track.w=320
refresh()
bare("xp")
track.w=540
track.isExpBar=false
refresh()
bare("xp")
track.isExpBar=true
container.visible=false
refresh()
bare("xp")
bare("actionbar")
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
for i=2,8 do makeBar(i) end
local function checkBars()
    for key in pairs(A.actionBarNames) do bare(key) end
    for key in pairs(A.actionCaps) do bare(key) end
end
refresh()
checkBars()

-- Exercise retained geometry queries independently of live routing.
for i=2,8 do
    local key="actionbar"..i
    local g=assert(A.resolveEdges(key))
    assert(g.owner==_G[A.actionBarNames[key]] and g.anchor==g.owner and #g.segments>=4)
end
-- Missing artwork suppresses the legacy renderer across changes to native
-- slot visibility, individual bars, artwork variants and module settings.
for i=4,6 do MultiBarBottomLeft.actionButtons[i].visible=false end
local top=assert(A.resolveEdges("actionbar")).groups.snow
assert(top.length>95)
for _,ledge in ipairs(top) do assert(ledge.ny==1 and ledge.x1>-155 and ledge.x2<5) end
for i=4,6 do MultiBarBottomLeft.actionButtons[i].visible=true end
MultiBarBottomRight.visible=false
assert(not A.resolveEdges("actionbar3") and A.resolveEdges("actionbar2").groups.snow.length>400)
main.bar.EndCaps.RightEndCap.visible=false
refresh()
checkBars()
main.bar.EndCaps.RightEndCap.visible=true
main.bar.EndCaps.RightEndCap.Texture.atlas="UI-HUD-ActionBar-Gryphon-Right-C60"
C.command("module actionbar off")
checkBars()
C.command("module actionbar on")
refresh()
checkBars()
C.command("module xp off")
bare("xp")
checkBars()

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
checkBars()
assert(A.resolveEdges("actionbar").anchor==main.bar)
print("Unprofiled XP, numbered action bars and both endcaps stay bare across native layout changes.")
