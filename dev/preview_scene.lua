-- Only this offline fixture moves native mock frames. The installable addon is
-- loaded from its TOC and issues every weather-related WoW texture call.
local C=dofile("tests/client.lua")
local units=dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
local P={width=960,height=403}
local H=P.height
UIParent.x,UIParent.y,UIParent.w,UIParent.h=P.width/2,H/2,P.width,H
local module=QuestObjectiveTracker
module.ContentsFrame=C.native(module,"Frame",710,214.5,260,45)
local function movable(root,anchor)
    local ax,ay=anchor:GetCenter()
    local base=anchor:GetEffectiveScale()
    local nodes={}
    local function remember(obj)
        local k=obj:GetEffectiveScale()
        nodes[#nodes+1]={obj=obj,k=k/base,dx=obj.x*k/base-ax,dy=obj.y*k/base-ay}
        for _,list in ipairs({obj.children,obj.regions}) do for _,child in ipairs(list or {}) do remember(child) end end
    end
    remember(root)
    return function(x,y,scale)
        for _,n in ipairs(nodes) do
            local k=n.k*scale
            n.obj.scale=k
            n.obj.x=(x+n.dx*scale)/k
            n.obj.y=(H-y+n.dy*scale)/k
        end
    end
end
local moveMap=movable(MinimapCluster,MinimapCompassTexture)
local moveQuest=movable(ObjectiveTrackerFrame,ObjectiveTrackerFrame.Header.Background)
local A=C.load()
P.A=A; P.C=C
local function unitAt(key,x,y,k)
    units.scale(key,k)
    units.move(key,x/k,(H-y)/k)
end
local function ease(t) return A.smooth(t) end
local function mix(a,b,x) return a+(b-a)*x end

-- Literal Edit Mode fixture settings. The native action button objects persist
-- across each reflow. The addon's adapters are rediscovered just as after an edit.
function P.layout(t,kind)
    local big=0
    local second=0
    local narrow=false
    local returned=false
    if kind=="layouts" then
        big=ease((t-11)/5)*(1-ease((t-59)/6))
        second=ease((t-29)/5)*(1-ease((t-56)/5))
        narrow=t>=38 and t<56
        returned=t>=59
    end
    unitAt("player",mix(157,193,big)+85*second,mix(86,89,big),mix(1.23,1.52,big))
    unitAt("target",mix(466,535,big),mix(83,98,big),mix(1.16,.83,big))
    TargetFrame.visible=not (kind=="layouts" and t>=46 and t<55)
    local mapScale=kind=="contour" and .90 or mix(1.00,.84,big)
    moveMap(mix(817,823,big),mix(141,137,big),mapScale)
    moveQuest(mix(458,477,big),mix(181,174,big),mix(1.02,1.13,big))
    local count=12; local rows=1; local horizontal=true
    if kind=="layouts" and t>=21 and t<60 then rows=2 end
    if narrow then count=6;rows=1;horizontal=false end
    local cx=narrow and 60 or mix(451,471,big)
    local cy=narrow and 253 or (rows==2 and 325 or 337)
    local k=narrow and .80 or (rows==2 and .90 or .97)
    -- This fixed Edit Mode layout exposes the stock left pocket and leaves
    -- free space below the bar for the last drop. The native buttons stay put.
    if kind=="contour" then cx,cy,k=476,325,.95 end
    local icons=rows==2 and 1.10 or 1
    local cols=horizontal and math.ceil(count/rows) or rows
    local right=cx+(45*cols+2*(cols-1))*k*icons/2
    bar.layout{x=cx,y=H-cy,scale=k,iconScale=icons,count=count,rows=rows,horizontal=horizontal,
        padding=2,endcaps=horizontal and rows==1 and kind~="contour",
        paging=horizontal and kind~="contour",bagsRight=right+9*k}
    C.event("EDIT_MODE_LAYOUTS_UPDATED")
    if kind=="layouts" and (t==46 or t==55) then C.event("PLAYER_TARGET_CHANGED") end
end
function P.start(kind)
    C.command("seed 1729"); C.command("effekt stark")
    P.layout(0,kind)
    if kind=="weather" then C.command("lang")
    elseif kind=="loop" then C.command("loop")
    elseif kind=="thaw" then C.command("schmelze")
    elseif kind=="contour" then
        C.command("kanten")
        assert(A.runtime.mode=="kanten","the contour capture requires /skycoat kanten")
    else
        C.command("test nacht schnee stark"); C.run(19,20)
    end
end

-- Pin the magnifiers to the same route geometry used for the rendered
-- sprites. Include occluded stations so the camera stays fixed across gaps.
function P.route(key,id)
    local edge=assert(A.runtime.edges[key])
    local g=assert(edge.geom)
    local k=g.anchor:GetEffectiveScale()
    local ax,ay=g.anchor:GetCenter()
    for _,route in ipairs(assert(edge.routes)) do
        if route.id==id then
            local points={}
            for i=0,64 do
                local x,y,nx,ny,visible=A.runoffPoint(route,i/64)
                if i==64 then assert(visible,"the filmed receiving lip must be exposed") end
                points[#points+1]={(ax+x)*k,H-(ay+y)*k,nx,-ny}
            end
            return points,A.maxOverhang*k
        end
    end
    error("missing filmed route on "..key)
end
local function box(o)
    local x,y,w,h=o:GetRect()
    local k=o:GetEffectiveScale()
    return {x*k,H-(y+h)*k,(x+w)*k,H-y*k}
end
function P.art(key)
    local owner,anchor,extra
    if key=="player" or key=="target" then
        owner=key=="player" and PlayerFrame or TargetFrame
        local container=key=="player" and owner.PlayerFrameContainer or owner.TargetFrameContainer
        anchor=container.FrameTexture
    elseif key=="actionbar" then owner=MainActionBar;anchor=owner.BorderArt
    elseif key=="minimap" then owner=MinimapCompassTexture;anchor=owner
    else owner=module.Header;anchor=owner.Background end
    if not owner:IsVisible() then return end
    local b=box(owner);local art=box(anchor)
    if key=="minimap" or key=="tracker" then b=art end
    extra={art=art,nativeWidth=anchor:GetWidth(),nativeHeight=anchor:GetHeight(),atlas=anchor:GetAtlas()}
    if key=="player" then extra.nameBox=box(PlayerName)
    elseif key=="target" then extra.nameBox=box(TargetFrame.TargetFrameContent.TargetFrameContentMain.Name) end
    if key=="actionbar" then
        extra.rects={}; extra.caps={}
        for _,button in ipairs(bar.buttons) do
            if button:IsVisible() then extra.rects[#extra.rects+1]=box(button) end
        end
        b={art[1],art[2],art[3],art[4]}
        local function expand(r)
            b[1]=math.min(b[1],r[1]);b[2]=math.min(b[2],r[2])
            b[3]=math.max(b[3],r[3]);b[4]=math.max(b[4],r[4])
        end
        if owner.EndCaps:IsVisible() then
            for _,side in ipairs({"LeftEndCap","RightEndCap"}) do
                local r=box(owner.EndCaps[side]);extra.caps[#extra.caps+1]=r;expand(r)
            end
        end
        if owner.ActionBarPageNumber:IsVisible() then extra.pager=box(owner.ActionBarPageNumber);expand(extra.pager) end
    end
    return b,extra
end
function P.regions(key,outer)
    local surface=outer and A.runtime.edges[key] or A.runtime.surfaces[key]
    if not surface or not surface.active then return "" end
    local frame=surface.frame
    if outer=="contact" then frame=surface.contactFrame end
    if not frame or not frame:IsVisible() then return "" end
    local anchor=outer and surface.geom.anchor or surface.art
    local k=anchor:GetEffectiveScale()
    local ax,ay=anchor:GetCenter()
    local rows={}
    for _,r in ipairs(frame.textures) do
        if r.shown then
            if outer=="contact" then
                assert(#r.masks==1 and r.masks[1]==surface.contactMask,
                    "contact pixels must use the mask attached by the live renderer")
            end
            local w,h=r.w,r.h
            local angle=r.angle or 0
            if r.all then w,h=anchor:GetSize()
            elseif r.vertices then
                local v=r.vertices
                local vx,vy=w+v[3][1]-v[1][1],v[3][2]-v[1][2]
                local hx,hy=v[1][1]-v[2][1],h+v[1][2]-v[2][2]
                w=math.sqrt(vx*vx+vy*vy);h=math.sqrt(hx*hx+hy*hy)
                angle=math.atan2(vy,vx)
            end
            local uv=r.uv
            local flip=uv and uv[1]>uv[2]
            local row=("%s %d %d %.4f %.4f %.4f %.4f %.6f %.5f %.5f %.5f %.5f %d"):format(
                r.path,r.sub,r.blend=="ADD" and 1 or 0,(ax+(r.x or 0))*k,H-(ay+(r.y or 0))*k,
                w*k,h*k,angle,r.alpha*(frame.alpha or 1),r.r,r.g,r.b,flip and 1 or 0)
            if uv and (math.min(uv[1],uv[2])~=0 or math.max(uv[1],uv[2])~=1 or uv[3]~=0 or uv[4]~=1) then
                row=row..(" %.8f %.8f %.8f %.8f"):format(uv[1],uv[2],uv[3],uv[4])
            end
            rows[#rows+1]=row
        end
    end
    return table.concat(rows,"\n")
end

function P.contactMask(key)
    local edge=A.runtime.edges[key]
    local mask=edge.contactMask
    assert(mask.all==edge.contactFrame and mask.atlas==edge.geom.anchor:GetAtlas(),
        "expected the full native art atlas on the separate contact frame")
    return mask.atlas:lower()
end
return P
