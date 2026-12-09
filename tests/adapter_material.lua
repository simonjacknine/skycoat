local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local settings,light={effekt=3,reduced=false,blitz=false},{}
A.mixLight(light,720,true)

local function shown(edge,family)
    for _,r in pairs(edge.pool[family] or {}) do if r.shown then return r end end
end
local function weather(kind,temperature)
    local s=A.newState(1729)
    for i=1,180 do A.advance(s,720,kind,3,1,.1,true,temperature) end
    return s
end
local snow=weather("snow",-10)
local rain=weather("rain",10)
local sand=weather("sand",25)
local fog=weather("fog",12)
local heat=weather("clear",42)
local humid=weather("clear",28)
humid.condensation=.84
-- An independently evaporating local deposit also exercises the map's
-- available tangent room when the map is square or is a partial rail.
heat.sites.wet[1].mass,heat.sites.wet[1].steam=.65,.8
heat.sites.wet[1].zone,heat.sites.wet[1].steamZone="top","top"

local function geometry(key,shape)
    local h=shape=="round" and 140 or 46
    local f=C.native(UIParent,"Frame",1450,900,140,h)
    local g=A.uiOuterEdge(f,f,shape=="segments" and "rect" or shape)
    if shape=="segments" then
        local y=h*.5
        g.rim,g.uiShape=nil,"segments"
        -- Two independently supported upper edges with no connecting wall.
        g.segments={
            {x1=-61,y1=y,x2=-11,y2=y,nx=0,ny=1,face="top"},
            {x1=7,y1=y,x2=63,y2=y,nx=0,ny=1,face="top"},
            {x1=-50,y1=-y,x2=50,y2=-y,nx=0,ny=-1,face="bottom"},
        }
    end
    g.blocks[#g.blocks+1]={left=26,right=34,bottom=h*.5-2,top=h*.5+22}
    g.provider=shape=="rect" and "FlareUI" or "DaylightUI"
    return assert(A.resolveEdges(key,nil,nil,nil,{[key]={geometry=g}}))
end

local function validate(edge)
    local g=edge.geom
    assert(edge.frame:GetParent()==UIParent and edge.frame.anchor==g.anchor)
    assert(edge.frame.mouse==false and edge.frame.wheel==false)
    assert(not edge.contactFrame or not edge.contactFrame:IsShown())
    for _,family in pairs(edge.pool) do
        for _,r in pairs(family) do
            if r.shown then
                assert(r.t.shown and r.owner==edge.frame and #r.t.masks==0)
                assert(A.edgeClear(g,r.x,r.y,r.nx,r.ny,r.w*.5,r.h*.5))
                if g.uiShape=="round" then
                    for _,u in ipairs({-.5,.5}) do
                        for _,v in ipairs({-.5,.5}) do
                            local x=r.x+u*r.w*r.ny+v*r.h*r.nx
                            local y=r.y-u*r.w*r.nx+v*r.h*r.ny
                            local a=math.atan2(y,x)%(2*math.pi)
                            local open=false
                            for _,s in ipairs(g.segments) do
                                if a>=s.a-.0001 and a<=s.b+.0001 then open=true end
                            end
                            assert(open and x*x+y*y<=(g.width*.5+A.maxOverhang+.001)^2,r.asset)
                        end
                    end
                end
            end
        end
    end
end

for _,key in ipairs(C.nativeModuleKeys) do
    local edge=A.runtime.edges[key]
    local native=assert(edge.geom)
    -- Reuse the same pools, including native contact textures allocated before
    -- an unmasked replacement takes over and when Blizzard's frame returns.
    edge:draw(humid,light,settings,0,false)
    for _,shape in ipairs({"rect","round","segments"}) do
        local g=geometry(key,shape)
        assert(edge:bind(g) and not g.anchorAtlas)
        assert(#edge.routes==(shape=="segments" and 0 or 2))
        for _,r in ipairs(edge.routes) do
            local x,y,nx,ny=A.runoffPoint(r,.5)
            assert(r.round==(shape=="round"))
            if shape=="rect" then assert(math.abs(x)==g.width*.5 and nx==r.side and ny==0) end
        end
        local function check(state,...)
            edge:draw(state,light,settings,0,false)
            validate(edge)
            for i=1,select("#",...) do
                local family=select(i,...)
                assert(shown(edge,family),key.." "..shape.." missing "..family)
            end
        end
        check(snow,"lighttop","flakes","bank")
        if shape=="segments" then
            assert(not edge.snowRim[1] and not edge.snowRim[2],"a horizontal rail has no side wall")
        else
            for side=1,2 do
                local flank=edge.pool.rimSnow and edge.pool.rimSnow[side]
                local shoulder=edge.pool.shoulderSnow and edge.pool.shoulderSnow[side]
                assert(flank and flank.shown or shoulder and shoulder.shown,key.." "..shape.." missing side "..side)
            end
        end
        check(rain,"incoming","water","rainOutlets")
        check(sand,"silt","sand")
        if #edge.routes>0 then assert(shown(edge,"sandDrift")) end
        check(fog,"mist")
        check(heat,"heatRim")
        check(humid,"rimCondensate")
        assert(not shown(edge,"heatContact"))
        if shape=="segments" then
            assert(not edge:clearQuad(-2,g.height*.5+3,0,1,13,4),"unpainted gap")
        end
    end
    assert(edge:bind(native))
    edge:draw(heat,light,settings,0,false)
    assert(shown(edge,"heatRim") and not shown(edge,"rimCondensate"))
    if key=="player" or key=="target" or key=="actionbar" then
        assert(shown(edge,"heatContact") and edge.contactMask.atlas==native.anchor:GetAtlas())
    end
end
print("Adapter weather, runoff contours, isolated ledges, collisions and native mask restoration passed")
