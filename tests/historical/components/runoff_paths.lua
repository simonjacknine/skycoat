local C=dofile("tests/client.lua")
local units=dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
local A=dofile("tests/historical/contour_fixture.lua")(C)
assert(type(A.runoffPaths)=="function" and type(A.runoffPoint)=="function",
    "native downhill runoff contours are missing")

local abs,sqrt=math.abs,math.sqrt
local function close(a,b,tolerance)
    return abs(a-b)<(tolerance or .00001)
end
local function geometry(key)
    if key=="tracker" or key=="minimap" then
        local host,art,mask=A.findSurface(key)
        return assert(A.resolveEdges(key,host,art,mask))
    end
    return assert(A.resolveEdges(key))
end
local function routes(key)
    local g=geometry(key)
    return A.runoffPaths(key,g),g
end
local function sample(route,p)
    local x,y,nx,ny,visible,room=A.runoffPoint(route,p)
    assert(A.finite(x) and A.finite(y) and close(nx*nx+ny*ny,1))
    assert(type(visible)=="boolean" and type(room)=="number" and room>=0)
    return x,y,nx,ny,visible,room
end
local function checkDownhill(route)
    local x,y=sample(route,0)
    local distance=0
    for i=1,320 do
        local xx,yy=sample(route,i/320)
        local advance=sqrt((xx-x)^2+(yy-y)^2)
        assert(advance<=route.length/320+.002 and yy<=y+.0001,"discontinuous or uphill route")
        x,y,distance=xx,yy,distance+advance
    end
    assert(close(distance,route.length,.18),"progress should measure distance along the contour")
end

local map,g=routes("minimap")
assert(#map==2)
for id,route in ipairs(map) do
    assert(route.id==id and route.side==(id==1 and -1 or 1) and route.round)
    checkDownhill(route)
    local upper,lower,gap,westMetal=0,0,0,0
    for i=0,360 do
        local x,y,nx,ny,visible=sample(route,i/360)
        -- The actual fixed 215 x 226 bezel is centered 2.712 units below
        -- the anchor. Even the hidden samples must travel along the circle.
        local cy,r=-2.712,98.04
        assert(close(sqrt(x*x+(y-cy)^2),r,.001) and close(nx,x/r,.001) and close(ny,(y-cy)/r,.001))
        local a=math.deg(math.atan2(ny,nx))%360
        if a>171 and a<189 or a>346 or a<13 then
            assert(not visible,"compass cutout must interrupt the visible stream")
            gap=gap+1
        end
        if a>165 and a<169 or a>191 and a<197 then
            assert(visible,"the ordinary external west bezel flanks the fixed gold compass tip")
            westMetal=westMetal+1
        end
        if visible and ny>.4 then upper=upper+1 end
        if visible and ny<-.88 then lower=lower+1 end
    end
    assert(gap>20 and upper>30 and lower>4,"stream must reappear on the same bezel below the gap")
    if id==1 then assert(westMetal>18) end
    local _,_,_,ny,visible,room=sample(route,1)
    assert(visible and ny<-.9 and room>5)
    if id==2 then assert(room<12,"right receiver must fit between the native zoom and compass sectors") end
end
local east=A.runoffPaths("minimap",A.resolveEdges("minimap",g.owner,g.anchor,9))
assert(#east==1 and east[1].id==2 and east[1].side==1,"removing a quadrant must preserve the other route ID")
assert(#A.runoffPaths("minimap",A.resolveEdges("minimap",g.owner,g.anchor,1))==0,
    "an open top arc alone has no supported receiving lip")
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
MinimapCompassTextureUnderlay.visible=true
local rotating,rotated=routes("minimap")
assert(rotated.rotating and rotating[1].id==1)
for i=0,320 do
    local _,_,nx,ny,visible=sample(rotating[1],i/320)
    local a=math.deg(math.atan2(ny,nx))%360
    if a>162 and a<200 then assert(not visible,"the rotating ring retains the original compass guard") end
end
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame"
MinimapCompassTextureUnderlay.visible=false
local pin=C.native(MinimapBackdrop,"Button",154,267,3,3)
local west,guarded=routes("minimap")
local visitedPin=false
pin.visible=false
local reference=routes("minimap")
pin.visible=true
local pinBox=A.edgeBox(pin,guarded.anchor,2)
for i=0,360 do
    local x,y,_,_,visible=sample(west[1],i/360)
    if x>pinBox.left and x<pinBox.right and y>pinBox.bottom and y<pinBox.top then
        local _,_,_,_,expected=sample(reference[1],i/360)
        assert(visible==expected)
        visitedPin=true
    end
end
assert(visitedPin,"the reference path must pass the button")
pin.visible=false

local function checkHeader()
    local header,geom=routes("tracker")
    assert(#header==2)
    for id,route in ipairs(header) do
        assert(route.id==id and not route.round)
        checkDownhill(route)
        local x0,y0,_,n0=sample(route,0)
        local x1,y1,_,n1=sample(route,1)
        assert(x0*route.side>69 and x1*route.side>100 and n0>.94 and n1<-.94)
        assert(y0>9 and y0<geom.height/2 and y1< -8 and y1> -geom.height/2)
        local hasBacking=false
        for i=0,160 do
            local x,y,nx,_,visible=sample(route,i/160)
            if abs(y)<4 then
                assert(x*route.side>123 and x*route.side<134 and nx*route.side>.92,
                    "the tracker side belongs to the feathered backing")
                hasBacking=true
            end
            if visible then
                for _,b in ipairs(geom.blocks) do
                    assert(x<=b.left or x>=b.right or y<=b.bottom or y>=b.top)
                end
            end
        end
        assert(hasBacking)
    end
end
checkHeader()
QuestObjectiveTracker.visible=false
checkHeader()
QuestObjectiveTracker.visible=true

for _,key in ipairs({"player","target"}) do
    local pair=routes(key)
    assert(#pair==2)
    local player=key=="player"
    local portrait,plate=pair[player and 1 or 2],pair[player and 2 or 1]
    assert(portrait.round and not plate.round)
    checkDownhill(portrait)
    checkDownhill(plate)
    local cx,cy,r=player and -62 or 61,player and 1 or 2,player and 32 or 31
    local ax,ay=sample(portrait,0)
    assert(abs(ax-cx)<7 and ay>cy+r-2)
    for i=0,160 do
        local x,y,nx,ny=sample(portrait,i/160)
        if y>cy-r+.1 then
            assert(close(sqrt((x-cx)^2+(y-cy)^2),r,.8))
            assert(nx*(x-cx)+ny*(y-cy)>r-1)
        end
    end
    local bx,by,_,bn=sample(portrait,1)
    assert(close(by,cy-r,.9) and bn<-.99)
    if player then assert(bx>cx+6,"the player has a short flat gilt lip at the foot of the portrait") end
    local sideSeen=false
    for i=0,160 do
        local x,y,nx=sample(plate,i/160)
        if abs(y)<5 then
            assert(close(x*plate.side,96.25,.25) and nx*plate.side>.99,"the plate must follow the backed side")
            sideSeen=true
        end
    end
    assert(sideSeen)
end
units.move("player",84,456)
units.scale("player",.78)
local moved=routes("player")
assert(#moved==2 and moved[1].round and close(select(2,sample(moved[1],1)),-31,1))
local portrait=units.player.PlayerFrameContainer.PlayerPortrait
portrait.x=portrait.x+15
local displaced=routes("player")
assert(#displaced==1 and displaced[1].id==2,"a moved portrait cannot move the ring painted on the stock atlas")

bar.layout{endcaps=false,paging=false}
local function checkBar()
    local pair,geom=routes("actionbar")
    assert(#pair==2)
    for id,route in ipairs(pair) do
        assert(route.id==id and not route.round)
        checkDownhill(route)
        local outside=route.side==-1 and geom.rim.left or geom.rim.right
        local x0,y0,_,n0,v0=sample(route,0)
        local x1,y1,_,n1,v1=sample(route,1)
        assert(close(y0,geom.rim.top) and close(y1,geom.rim.bottom) and n0>.99 and n1<-.99)
        assert((outside-x0)*route.side>7 and (outside-x1)*route.side>6)
        assert(v0 and v1,"exposed shoulders and lower rim must receive water")
        local topTurn,bottomTurn,side=false,false,false
        for i=0,400 do
            local x,y,nx,ny=sample(route,i/400)
            if abs(ny)<.01 and nx*route.side>.99 then
                assert(close(x,outside,.05))
                side=true
            elseif nx*route.side>.60 and nx*route.side<.81 then
                local dx=abs(outside-x)
                local dy=ny>0 and geom.rim.top-y or y-geom.rim.bottom
                assert(dx+dy>3 and dx+dy<8,"the native frame corner has a clipped diagonal")
                if ny>.60 then topTurn=true elseif ny<-.60 then bottomTurn=true end
            end
        end
        assert(topTurn and bottomTurn and side)
    end
end
checkBar()
bar.layout{rows=3,count=11,size=40,padding=7,iconScale=.75,scale=1.35,x=704,y=164}
checkBar()
bar.layout{horizontal=false,rows=1}
checkBar()
bar.layout{count=1}
checkBar()
-- Camelot can park both sculptures at the bar ends. Sites must sit on the
-- first portion of their own straight lip with room for a 32 x 10 deposit.
bar.layout{x=500,y=60,scale=1,iconScale=1,rows=1,count=12,horizontal=true,size=45,padding=2,
    endcaps=true,paging=true,bagsRight=790}
local covered,capped=routes("actionbar")
assert(#covered==2)
for _,r in ipairs(covered) do
    checkDownhill(r)
    local outside=r.side==-1 and capped.rim.left or capped.rim.right
    local cap=r.side==-1 and bar.bar.EndCaps.LeftEndCap or bar.bar.EndCaps.RightEndCap
    local box=A.edgeBox(cap.Texture,capped.anchor,.75)
    for _,p in ipairs({0,1}) do
        local x,y,_,ny,visible,room=sample(r,p)
        assert(visible and ny==(p==0 and 1 or -1) and close(y,p==0 and capped.rim.top or capped.rim.bottom))
        assert(A.edgeClear(capped,x,y+ny*5,0,ny,16,5),"the sculpted actionbar needs a full exposed resting site")
        local distance=abs(outside-x)
        assert(distance<80 and x*r.side>0,"the junction belongs to the corner's own lip")
        if distance>(p==0 and 38 or 20)+2 then
            assert(not A.edgeClear(capped,x+r.side*2.01,y+ny*5,0,ny,16,5),
                "use the first fitting metal beside the cap")
        end
        local space=math.max(box.left-x,x-box.right)
        assert(room>=16 and room<=space+.001,"larger basins must fit in the exposed horizontal metal")
    end
    local hidden=0
    for i=0,160 do
        local x,y,_,_,visible=sample(r,i/160)
        if x>box.left and x<box.right and y>box.bottom and y<box.top then
            assert(not visible,"water stays behind a native sculpture on the connecting descent")
            hidden=hidden+1
        end
    end
    assert(hidden>10)
end
-- A neighbouring experience bar can occupy all of the left receiving lip.
-- An upper site stays available, the missing lower shelf cannot emit a drop.
local ah=capped.anchor
MainStatusTrackingBarContainer=C.native(UIParent,"Frame",ah.x-150,ah.y+capped.rim.bottom-4,320,12)
local obstructed=routes("actionbar")
assert(obstructed[1].id==1 and select(5,sample(obstructed[1],0)) and not select(5,sample(obstructed[1],1)))
assert(#A.runoffPaths("thirdParty",g)==0 and #A.runoffPaths("tracker",nil)==0)
assert(A.runoffPoint(nil,.5)==nil)
print("Runoff contours cover native map gaps, both header backings, portrait and plate lips, chamfered action layouts and occlusions.")
