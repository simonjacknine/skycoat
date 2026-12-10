local C=dofile("tests/client.lua")
local fixture=dofile("tests/action_fixture.lua")(C)
local A=C.load()
local bar=fixture.bar
local art=bar.BorderArt
local function close(a,b) return math.abs(a-b)<.00001 end
local function geometry()
    local g=assert(A.actionEdges(),"visible native main action bar")
    assert(g.owner==bar and g.anchor==art)
    return g
end
local function checkPerimeter(cols,rows,size,padding)
    local g=geometry()
    local w,h=art:GetSize()
    assert(close(w,cols*size+(cols-1)*padding+10) and close(h,rows*size+(rows-1)*padding+11))
    local faces={top=0,bottom=0,side=0}
    for _,s in ipairs(g.segments) do
        faces[s.face]=faces[s.face]+1
        if s.face=="side" then
            assert(math.abs(s.nx)==1 and s.ny==0 and s.y1<s.y2)
            assert(close(s.x1,s.nx*(w/2-3)) and close(s.x1,s.x2))
        else
            assert(s.nx==0 and s.ny==(s.face=="top" and 1 or -1) and s.x1<s.x2)
            assert(close(s.y1,s.ny*(h/2-3)) and close(s.y1,s.y2))
        end
    end
    assert(faces.top==1 and faces.bottom==1 and faces.side==2)
    return g
end
local function blocked(g,object)
    local b=assert(A.edgeBox(object,g.anchor))
    for _,r in ipairs(g.blocks) do
        if r.left<=b.left and r.right>=b.right and r.bottom<=b.bottom and r.top>=b.top then return true end
    end
    return false
end
local function clearAt(g,object,face)
    local b=assert(A.edgeBox(object,g.anchor))
    local top=face=="top"
    local y=g.segments[top and 1 or 2].y1+(top and 2 or -2)
    return A.edgeClear(g,(b.left+b.right)/2,y,0,top and 1 or -1,2,2)
end
local function disables(object,key,value)
    local old=object[key]
    object[key]=value
    assert(A.actionEdges()==nil,"unsupported "..key)
    object[key]=old
    geometry()
end

local g=checkPerimeter(12,1,45,2)
assert(close(art.x,499) and close(art.y,100.5) and #g.blocks<12)
for _,b in ipairs(fixture.buttons) do
    for _,control in ipairs({b,b.icon,b.HotKey,b.Count,b.Name,b.cooldown,b.NormalTexture}) do
        assert(blocked(g,control))
    end
end
assert(blocked(g,bar.EndCaps.LeftEndCap.Texture))
assert(blocked(g,bar.ActionBarPageNumber.Text) and blocked(g,bar.ActionBarPageNumber.UpButton))
local middle=fixture.buttons[6]
local pending=C.native(middle,"Texture",middle.x,middle.y,36,36)
pending.GetRect=function() return nil end
pending.GetNumPoints=function() return 0 end
geometry()
assert(clearAt(g,middle,"top") and clearAt(g,middle,"bottom"))

-- A blank spacer can be invisible while its native container still participates
-- in layout. Rows can wrap short on the right or bottom in either orientation.
middle.visible=false
checkPerimeter(12,1,45,2)
fixture.layout{rows=2}
checkPerimeter(6,2,45,2)
fixture.layout{rows=3,count=11,padding=7,size=40}
checkPerimeter(4,3,40,7)
fixture.layout{horizontal=false}
checkPerimeter(3,4,40,7)
fixture.layout{rows=1}
checkPerimeter(1,11,40,7)
fixture.layout{rows=11}
checkPerimeter(11,1,40,7)
fixture.layout{count=1,rows=1}
checkPerimeter(1,1,40,7)

-- Whole-frame and independent Edit Mode child scales, moved away from the
-- initial bar position on a scaled UIParent. All edge points are anchor-local.
UIParent.scale=.82
fixture.layout{x=660,y=310,rows=3,count=11,horizontal=true,iconScale=.7,scale=1.35}
g=checkPerimeter(4,3,40,7)
assert(close(art:GetEffectiveScale(),.82*1.35*.7))
assert(close(art.x*1.35*.7,660-1.35*.7))
for i=1,11 do assert(blocked(g,fixture.buttons[i])) end
UIParent.scale=1
fixture.layout{x=500,y=100,rows=1,count=12,horizontal=true,iconScale=1,scale=1,size=45,padding=2}

middle.SpellActivationAlert.visible=true
g=geometry()
assert(blocked(g,middle.SpellActivationAlert))
assert(not clearAt(g,middle,"top") and not clearAt(g,middle,"bottom"))
assert(clearAt(g,fixture.buttons[9],"top"))
middle.SpellActivationAlert.visible=false
local origY=middle.HotKey.y
middle.HotKey.y=art.y+art.h*.5+3
assert(blocked(geometry(),middle.HotKey) and not clearAt(geometry(),middle,"top"))
middle.HotKey.y=origY

-- These native HUD systems can be positioned freely in Edit Mode. The second
-- bar's proc extends into our weather band even though its buttons don't.
MainStatusTrackingBarContainer=C.native(UIParent,"Frame",middle.x,art.y-art.h*.5-2,66,8)
MainStatusTrackingBarContainer.BarFrameTexture=C.native(MainStatusTrackingBarContainer,"Texture",
    middle.x,art.y-art.h*.5-3,72,11,"UI-HUD-ExperienceBar-Frame")
local xp=C.native(MainStatusTrackingBarContainer,"Frame",middle.x,art.y-art.h*.5-2,66,8)
MainStatusTrackingBarContainer.bars={[2]=xp}
xp.OverlayFrame=C.native(xp,"Frame",xp.x,xp.y,66,8)
xp.OverlayFrame.Text=C.native(xp.OverlayFrame,"FontString",xp.x,xp.y-5,86,13)
xp.ExhaustionTick=C.native(xp,"Button",xp.x+30,xp.y,10,14)
MultiBarBottomLeft=C.native(UIParent,"Frame",middle.x,art.y+art.h*.5+30,80,40)
local otherButton=C.native(MultiBarBottomLeft,"Button",middle.x,MultiBarBottomLeft.y,40,40)
otherButton.SpellActivationAlert=C.native(otherButton,"Frame",middle.x,otherButton.y,64,64)
MultiBarBottomLeft.actionButtons={otherButton}
g=geometry()
assert(blocked(g,MainStatusTrackingBarContainer.BarFrameTexture) and blocked(g,otherButton.SpellActivationAlert))
assert(blocked(g,xp.OverlayFrame.Text) and blocked(g,xp.ExhaustionTick))
assert(not clearAt(g,middle,"top") and not clearAt(g,middle,"bottom"))
MainStatusTrackingBarContainer.visible=false
MultiBarBottomLeft.visible=false
local cap=bar.EndCaps.RightEndCap
cap.x,cap.y=middle.x,art.y+art.h*.5+5
cap.Texture.x,cap.Texture.y=cap.x,cap.y
assert(blocked(geometry(),cap.Texture) and not clearAt(geometry(),middle,"top"))
fixture.layout()
assert(clearAt(geometry(),middle,"top") and clearAt(geometry(),middle,"bottom"))

disables(bar,"visible",false)
disables(bar,"alpha",0)
disables(art,"visible",false)
disables(art,"atlas","Replacement-Action-Bar")
disables(art,"x",art.x+15)
disables(bar,"parent",Minimap)
disables(bar,"hideBarArt",true)
disables(bar.Selection,"visible",true)
disables(bar,"buttonTemplate","ThirdPartyButton")
disables(middle.SlotArt,"visible",false)
disables(middle.NormalTexture,"atlas","Unrelated-Button-Skin")
disables(middle,"parent",UIParent)
disables(middle.HotKey,"forbidden",true)
disables(middle,"GetRect",function() error("restricted anchor") end)
disables(_G,"ActionButton6",fixture.buttons[7])
disables(_G,"MainActionBar",nil)
disables(_G,"OverrideActionBar",C.native(UIParent,"Frame",500,100,560,40))
disables(_G,"C_ActionBar",{HasVehicleActionBar=function() return true end})
disables(_G,"C_ActionBar",{HasOverrideActionBar=function() return true end})
disables(_G,"C_PetBattles",{IsInBattle=function() return true end})
disables(_G,"KeybindFrames_InQuickKeybindMode",function() return true end)
disables(C,"combat",true)
local replacement=C.native(middle.container,"Button",middle.x,middle.y,middle.w,middle.h)
assert(A.actionEdges()==nil)
replacement.visible=false
local foreign=C.native(bar,"Texture",bar.x,bar.y,bar.w,bar.h)
assert(A.actionEdges()==nil)
foreign.visible=false
geometry()

-- Exercise the isolated contour renderer with particles on both sides of the
-- actual border and ensure the complete quads stay clear of protected content.
C.command("seed 1729")
C.command("test nacht schnee stark")
C.run(18)
local edge=fixture.contour(A)
local function draw() edge:draw(A.runtime.sim,A.runtime.light,SkycoatDB,A.runtime.play,A.runtime.mode=="loop") end
draw()
assert(edge.active and edge.frame:GetParent()==UIParent and edge.frame.anchor==art)
local function projected(family,sign)
    local count=0
    local line=edge.geom.groups[sign==1 and "top" or "bottom"][1].y1
    for _,r in pairs(edge.pool[family] or {}) do
        if r.shown and (family~="rainOutlets" or r.rainOutlet.ny<-.999) then
            assert((r.y-line)*sign-r.h/2>=-A.edgeSeam-.00001)
            assert(A.edgeClear(edge.geom,r.x,r.y,r.nx,r.ny,r.w/2,r.h/2))
            count=count+1
        end
    end
    return count
end
assert(projected("bank",1)>0)
C.command("loop")
local dripping=0
for i=1,25 do C.advance(.05); draw(); dripping=dripping+projected("rainOutlets",-1) end
assert(dripping>0)
print("Außenkontur der Aktionsleiste, Edit-Mode-Raster, Skalierung, geschützte Inhalte, Überlappungen und Ersatzlayouts geprüft.")
