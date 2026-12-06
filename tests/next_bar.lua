local C = dofile("tests/client.lua")
local A = C.load()
local function widget(parent, kind, x, y, w, h)
    return C.native(parent, kind, x, y, w, h)
end
local function texture(parent, path, uv)
    local p = widget(parent, "Texture", parent.x, parent.y, parent.w, parent.h)
    p.path, p.uv = "Interface\\AddOns\\QuestTargets\\Textures\\" .. path, uv
    p.GetTextureFilePath = function(self) return self.path end
    p.GetTexCoord = function(self) return unpack(self.uv) end
    return p
end
local function uv(l,r,t,b,vertical)
    if vertical then return {l,b,r,b,l,t,r,t} end
    return {l,t,l,b,r,t,r,b}
end

local cx, cy = 858, 688
local master = widget(UIParent,"Button",cx,cy,60,60)
QuestTargetsMaster = master
local item = widget(UIParent,"Button",cx,cy,60,60)
QuestTargetsItemTree = item
local border = widget(UIParent,"Frame",cx,cy,60,60)
master.barBorder = border
border.plate, border.dividers = {}, {}
for i=1,3 do border.plate[i] = texture(border,"TargetBarPlate",{}) end
for _, button in ipairs({master,item}) do
    button.face = texture(button,"QuestCompassUp",uv(-.5/256,255.5/256,-6.5/256,249.5/256,false))
    button.GetNormalTexture=function(self) return self.face end
end
item.inBar=true
local chevron = widget(master,"Button",cx,cy,20,10)
local function geometry(diameter,span,vertical,band)
    border.plateDiameter,border.plateSpan,border.plateVertical,border.plateBand = diameter,span,vertical,band
    border.w,border.h = diameter+(vertical and 0 or span),diameter+(vertical and span or 0)
    local edges = {0,.25,.75,1}
    for i,part in ipairs(border.plate) do
        local pos = (i-2)*(span/2+diameter/4)
        local length = i==2 and span or diameter/2
        part.w,part.h = vertical and diameter or length, vertical and length or diameter
        part.x,part.y = cx+(vertical and 0 or pos), cy-(vertical and pos or 0)
        part.visible = band~=nil and length>0
        if band then part.uv = uv(edges[i],edges[i+1],band/4,(band+1)/4,vertical) end
    end
    for i,button in ipairs({master,item}) do
        local pos = (i==1 and -1 or 1)*span/2
        button.x,button.y = cx+(vertical and 0 or pos),cy-(vertical and pos or 0)
        button.w,button.h = diameter,diameter
        button.face.x,button.face.y = button.x,button.y
        button.face.w,button.face.h = diameter,diameter
    end
    item.alpha = span>0 and 1 or 0
    chevron.x,chevron.y = master.x,master.y+diameter/2+8
end

local function refresh()
    C.layout("EDIT_MODE_LAYOUTS_UPDATED")
    return A.runtime.edges.nextbar
end
local function close(a,b) return math.abs(a-b)<.002 end
local function contains(list, obj)
    for _,v in ipairs(list) do if v==obj then return true end end
end
local function laneDistance(x,y,half,vertical)
    local along, across = vertical and y or x, vertical and x or y
    local beyond = math.max(0,math.abs(along)-half)
    return math.sqrt(across*across+beyond*beyond)
end

local state, light = A.newState(1729), {}
A.mixLight(light,720,true)
local function lightSnow(edge)
    local snow=A.newState(1729)
    local bank,flake=false,false
    for tick=1,200 do
        A.advance(snow,720,"snow",1,1,.1,true,-8)
        if tick>=190 then
            edge:draw(snow,light,{effekt=1,reduced=false,blitz=false},tick*.1,false)
            for _,q in pairs(edge.pool.bank or {}) do if q.shown and q.h>=2 then bank=true end end
            for _,q in pairs(edge.pool.flakes or {}) do if q.shown then flake=true end end
        end
    end
    assert(bank and flake,"light snow must settle and fall on visible Next! geometry")
end
for i=1,180 do A.advance(state,720,"snow",3,1,.1,true,-10) end
for _,spec in ipairs({{60,0,false,2},{40,52,true,1},{60,72,false,0},{18,21,false,2}}) do
    local d,span,vertical = unpack(spec)
    geometry(unpack(spec))
    local edge = assert(refresh())
    assert(edge.active and edge.geom.owner==border and edge.geom.anchor==border and edge.geom.provider=="Next!")
    local g,r,half = edge.geom,d*60/128,span/2
    assert(#edge.routes==2)
    if span>0 then
        assert(g.uiShape=="segments" and g.capsule.vertical==vertical)
        for _,route in ipairs(edge.routes) do
            local x,y,nx,ny = A.runoffPoint(route,.5)
            assert(close(x,route.side*(r+(vertical and 0 or half))) and close(y,0))
            assert(close(nx,route.side) and close(ny,0))
        end
        local n = math.sqrt(.5)
        local x,y = (vertical and 0 or half)+n*(r-.3),(vertical and half or 0)+n*(r-.3)
        assert(not edge:clearQuad(x,y,n,n,.5,.5),"shifted cap must protect its compass face")
    else
        assert(g.uiShape=="round" and close(g.innerRadius,r))
    end
    for _,segment in ipairs(g.segments) do
        for j=0,10 do
            local u = j/10
            local x,y
            if segment.r then
                local angle = segment.a+(segment.b-segment.a)*u
                x,y = segment.cx+segment.r*math.cos(angle),segment.cy+segment.r*math.sin(angle)
            else
                x,y = segment.x1+(segment.x2-segment.x1)*u,segment.y1+(segment.y2-segment.y1)*u
            end
            assert(close(laneDistance(x,y,half,vertical),r),"contour must meet the painted lane")
        end
    end
    assert(not edge:clearQuad(chevron.x-cx,chevron.y-cy,0,1,1,1),"picker chevron covered")
    edge:draw(state,light,{effekt=3,reduced=false,blitz=false},0,false)
    local drawn=0
    for _,family in pairs(edge.pool) do
        for _,sprite in pairs(family) do
            if sprite.shown then
                drawn=drawn+1
                assert(sprite.owner==edge.frame and not edge.frame.mouse)
                for _,du in ipairs({-.5,0,.5}) do
                    for _,dv in ipairs({-.5,0,.5}) do
                        local x = sprite.x+du*sprite.w*sprite.ny+dv*sprite.h*sprite.nx
                        local y = sprite.y-du*sprite.w*sprite.nx+dv*sprite.h*sprite.ny
                        assert(laneDistance(x,y,half,vertical) >= d*114/256-.001,"compass face covered")
                    end
                end
            end
        end
    end
    assert(drawn>0,"visible decorated compass must receive weather")
    if d==60 and span>0 then lightSnow(edge) end
end

geometry(60,0,false,2)
master.alpha, item.alpha = 0,1
assert(refresh().active,"a hidden master can still anchor a visible module compass")
geometry(60,72,false,nil)
master.alpha=1
local bare=refresh()
assert(bare.active and #bare.geom.disks==2 and #bare.routes==2)
assert(not bare:clearQuad(72,0,0,1,3,3),"secondary compass face must remain readable")
lightSnow(bare)
local obstacles=A.inspectUI().nextbar.obstacles
assert(contains(obstacles,item))
geometry(60,72,false,0)
master.alpha=1
local platePath,facePath=border.plate[1].path,master.face.path
for _,part in ipairs(border.plate) do part.path=12345 end
master.face.path=12346
assert(refresh().active,"known plate slices and button faces can expose numeric texture IDs")
for _,part in ipairs(border.plate) do part.path=platePath end
master.face.path=facePath
border.plate[1].uv[2]=.102
assert(not refresh().active,"unsupported texture crop")
geometry(60,72,false,0)
border.plate[3].path="Interface\\Icons\\INV_Misc_QuestionMark"
assert(not refresh().active,"unrecognized artwork")
geometry(60,72,false,0)
border.plate[3].path=border.plate[1].path
border.plate[3].x=border.plate[3].x+3
assert(not refresh().active,"displaced cap")
geometry(60,72,false,0)
QuestTargetsMasterMove=widget(UIParent,"Frame",cx,cy,400,200)
local moved=refresh()
assert(not moved:clearQuad(0,32,0,1,1,1),"edit controls covered")
border.visible=false
assert(refresh().active and contains(A.inspectUI().nextbar.obstacles,chevron))
master.barBorder=nil
assert(refresh().active,"Next! does not create a border when all decorations are disabled")

print("Next! capsule atlas lanes, runoff, controls, hidden master and guarded rendering checked")
