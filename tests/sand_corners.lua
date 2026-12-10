local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local state=A.newState(1701)
A.restoreRunoff(state,nil)
local light,opts={}, {effekt=3,reduced=false,blitz=false}
A.mixLight(light,780,true)
local edges=A.runtime.edges
local function draw(key) edges[key]:draw(state,light,opts,0,false) end
local function shown(edge,family,id)
    local q=edge.pool[family] and edge.pool[family][id]
    return q and q.shown and q
end
local function snapshot(q)
    return table.concat({q.asset,q.x,q.y,q.nx,q.ny,q.w,q.h,q.alpha}," ")
end

local action=edges.actionbar
local left,right=unpack(state.runoff.actionbar)
left.drift,right.drift=.17,.89
draw("actionbar")
local toe=assert(shown(action,"sandDrift",2))
local crest=assert(shown(action,"sandCrest",2),"a storm-sized corner needs its own packed slip face")
assert(toe.w>44 and crest.h>14 and crest.h>toe.h+3 and crest.w<toe.w,
    "a full sheltered bank must spread along the rail and stack above the low toe")
assert(not shown(action,"sandCrest",1) and shown(action,"sandDrift",1).h<5*action.profile.scale,
    "a clear-desert dusting remains a single shallow deposit")
local strongW,strongH=toe.w,crest.h
right.drift=.55; draw("actionbar")
assert(shown(action,"sandCrest",2) and toe.w<=strongW and crest.h<strongH,
    "the crest must shrink with stored mass even when the toe fills the available shelf")

local abs,sqrt=math.abs,math.sqrt
local function fitted(edge,route)
    local base=shown(edge,"sandDrift",route.id)
    local lip=shown(edge,"sandCrest",route.id)
    if not base then assert(not lip,"a blocked catchment cannot leave a detached ridge"); return end
    assert(lip and lip.asset:match("^SandCrest[12]$"),"missing packed sand on "..edge.key)
    local part=route.parts[1]
    local x,y=A.runoffPoint(route,0)
    local xx,yy=lip.x-lip.nx*lip.h/2,lip.y-lip.ny*lip.h/2
    assert(sqrt((xx-x)^2+(yy-y)^2)<base.w*.45,"the crest has to join its own toe")
    for _,q in ipairs({base,lip}) do
        assert(edge:clearQuad(q.x,q.y,q.nx,q.ny,q.w,q.h))
        assert(q.t.blend=="BLEND" and (q.flip==true)==(route.side<0))
        if part.radius then
            local bx,by=q.x-q.nx*q.h*.5-part.cx,q.y-q.ny*q.h*.5-part.cy
            assert(abs(bx-part.radius*q.nx)<.001 and abs(by-part.radius*q.ny)<.001,
                "curved sand must touch the actual gilt circle on its own tangent")
            for _,side in ipairs({-1,1}) do
                local px=q.x+q.nx*q.h*.5+q.ny*q.w*.5*side-part.cx
                local py=q.y+q.ny*q.h*.5-q.nx*q.w*.5*side-part.cy
                assert(sqrt(px^2+py^2)<=part.radius+edge.profile.reach+.001,"curved crest exceeds the rim band")
            end
        else
            assert(q.ny>.999 and abs(q.y-q.h*.5-y)<.001 and q.h<=edge.profile.reach,
                "flat deposits must touch the measured upper lip")
        end
    end
    if part.radius then
        assert(abs(lip.nx-base.nx)>.004,"the denser face must turn with the neighbouring bezel")
        if edge.key=="target" then
            assert(lip.w>base.w*.55 and lip.h>base.h+1,
                "use the exposed top of a portrait when its ornament pinches the outer face")
        end
    else
        assert((xx-x)*route.side>.1,"the lee face belongs toward the end of the metal shelf")
    end
    return true
end
for _,key in ipairs(C.nativeContourKeys) do
    for _,c in ipairs(state.runoff[key]) do c.drift=.9 end
    draw(key)
    local count=0
    for _,route in ipairs(edges[key].routes) do
        if fitted(edges[key],route) then count=count+1 end
    end
    assert(count>0,"no storm bank on "..key)
end

local toePose,crestPose=snapshot(toe),snapshot(crest)
opts.reduced=true
state.flow,state.windX,state.sandImpact=42,-1,0
draw("actionbar")
assert(snapshot(toe)==toePose and snapshot(crest)==crestPose,
    "settled sand keeps its shape when the gust leaves or motion is reduced")

MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
MinimapCompassTextureUnderlay.visible=true
C.facing=0
local map=dofile("tests/contour_reference_fixture.lua")(A)
for _,c in ipairs(state.runoff.minimap) do c.drift=.9 end
map:draw(state,light,opts,0,false)
assert(shown(map,"sandCrest",1))
C.facing=math.rad(7); map:guardCompass()
assert(not shown(map,"sandDrift",1) and not shown(map,"sandCrest",1),
    "a turning compass must hide the attached crest as soon as its toe is occluded")

bar.layout{x=500,y=60,rows=1,count=12,horizontal=true,size=45,padding=2,endcaps=true,paging=true,bagsRight=790}
C.layout("EDIT_MODE_LAYOUTS_UPDATED"); draw("actionbar")
for _,route in ipairs(action.routes) do
    assert(fitted(action,route),"an exposed ledge beside the gryphon should hold the dune")
end
local ax,ay=action.geom.anchor:GetCenter()
local x,y=A.runoffPoint(action.routes[1],0)
MainStatusTrackingBarContainer=C.native(UIParent,"Frame",ax+x,ay+y+5,37,17)
C.layout("EDIT_MODE_LAYOUTS_UPDATED"); draw("actionbar")
assert(A.runoffPoint(action.routes[1],0)>x+18.5 and fitted(action,action.routes[1]),
    "the gryphon route must relocate the whole dune to the next exposed metal ledge")
local rim=action.geom.rim
local mid=(rim.left+rim.right)/2
MainStatusTrackingBarContainer.x=ax+(rim.left+mid)/2
MainStatusTrackingBarContainer.w=mid-rim.left
C.layout("EDIT_MODE_LAYOUTS_UPDATED"); draw("actionbar")
assert(not shown(action,"sandDrift",1) and not shown(action,"sandCrest",1) and shown(action,"sandCrest",2),
    "a fully covered half of the bar cannot leave a disconnected crest")
MainStatusTrackingBarContainer.visible=false
bar.layout{count=1,horizontal=false,endcaps=false,paging=false}
C.layout("EDIT_MODE_LAYOUTS_UPDATED"); draw("actionbar")
mid=(action.geom.rim.left+action.geom.rim.right)/2
for _,r in ipairs(action.routes) do
    assert(fitted(action,r))
    for _,family in ipairs({"sandDrift","sandCrest"}) do
        local q=shown(action,family,r.id)
        assert((q.x-mid)*r.side>=q.w*.5-.001,"opposite pockets must remain separate on a narrow bar")
    end
end
for i=1,130 do A.advance(state,780,"rain",3,1,.1,true,30) end
draw("actionbar")
assert(not shown(action,"sandCrest",1) and not shown(action,"sandCrest",2) and right.drift<.15,
    "rain must wash the packed faces down with their real local sand")
print("Layered sand settles on measured rims, fits gryphons and small bars, and washes down with local mass.")
