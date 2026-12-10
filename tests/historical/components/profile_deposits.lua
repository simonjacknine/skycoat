local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=dofile("tests/historical/contour_fixture.lua")(C)
local s=A.newState(1701)
A.advance(s,720,"clear",nil,1,0,true)
A.restoreRunoff(s,nil)
local light,settings={},{blitz=false,reduced=false}
A.mixLight(light,720,true)

local function shown(e,f,id)
    local q=e.pool[f] and e.pool[f][id]
    return q and q.shown and q
end
local function equal(a,b)
    if type(a)~="table" or type(b)~="table" then return a==b end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function draw(e,level)
    settings.effekt=level
    e:draw(s,light,settings,0,false)
end
local function outline(q)
    return {q.x,q.y,q.nx,q.ny,q.w,q.h}
end
for _,key in ipairs(C.nativeModuleKeys) do
    for _,c in ipairs(s.runoff[key]) do
        c.bank,c.footSnow,c.drift,c.sandToe=.64,.22,.71,.04
        c.pool,c.glaze,c.poolSediment,c.feed,c.headIce=.38,.05,.06,.12,.02
        c.ripples={{age=.25,strength=1,serial=1}}
    end
end
local saved=A.saveState(s)
local edges=bar.contours(A)
for key in pairs(edges) do
    local e=edges[key]
    local previous={}
    local peakDepth=0
    for tier=1,3 do
        draw(e,tier)
        for _,r in ipairs(e.routes) do
            for _,f in ipairs({"cornice","toe","feed","basin","sandDrift","sandCrest","sandToe"}) do
                local q=shown(e,f,r.id)
                if q then
                    assert(e:clearQuad(q.x,q.y,q.nx,q.ny,q.w,q.h) and q.h<=e.profile.reach)
                    local part=r.parts[(f=="toe" or f=="basin") and #r.parts or 1]
                    if part.radius then
                        for _,side in ipairs({-.5,.5}) do
                            local x=q.x+q.nx*q.h*.5+q.ny*q.w*side-part.cx
                            local y=q.y+q.ny*q.h*.5-q.nx*q.w*side-part.cy
                            assert(x*x+y*y<=(part.radius+e.profile.reach+.001)^2,key.." exceeds curved band")
                        end
                    end
                    if key=="actionbar" then
                        local id=f..r.id
                        assert(tier==1 or q.w*q.h>=previous[id],f.." lacks a distinct footprint")
                        previous[id]=q.w*q.h
                        if tier==3 then peakDepth=math.max(peakDepth,q.h) end
                    end
                elseif key=="actionbar" then error("missing "..f) end
            end
            local pool=shown(e,"basin",r.id)
            if pool then
                local ice=assert(shown(e,"glaze",r.id))
                local wash=assert(shown(e,"sandWashPool",r.id))
                assert(equal(outline(pool),outline(ice)) and equal(outline(pool),outline(wash)))
                local reflected=false
                for _,q in pairs(e.pool.poolRing or {}) do
                    if q.shown and q.routeID==r.id then
                        assert(q.rippleBasin==pool and q.w<=pool.w and q.h==pool.h)
                        reflected=true
                    end
                end
                assert(reflected,"ring lost the resized meniscus")
                if key=="target" and r.id==1 then
                    assert(not previous.targetPool or pool.h>=previous.targetPool)
                    previous.targetPool=pool.h
                end
            end
        end
        assert(equal(saved,A.saveState(s)),"drawing a profile changed the material save")
    end
    if key=="actionbar" then assert(peakDepth>22,"Immersive should use the extra rim depth") end
end

-- Sweep the same painted puddle at a point above the low-profile surface.
-- The enlarged surface can be touched there and the other basin keeps its water.
local e=edges.actionbar
local c=s.runoff.actionbar[1]
c.pool,c.glaze,c.poolSediment,c.footSnow=.65,0,0,0
draw(e,1)
local low=assert(shown(e,"basin",1))
local footX,footY=low.x-low.nx*low.h*.5,low.y-low.ny*low.h*.5
local depth=low.h+1
local function wipe(q)
    local x,y=footX+q.nx*depth,footY+q.ny*depth
    return e:brush(s,nil,x-q.ny*q.w*.36,y+q.nx*q.w*.36,x+q.ny*q.w*.36,y-q.nx*q.w*.36,1,true,0)
end
assert(not wipe(low) and c.pool==.65)
draw(e,3)
local high=assert(shown(e,"basin",1))
assert(high.h>depth and wipe(high) and c.pool==0 and s.runoff.actionbar[2].pool==.38)
local restored=A.restoreState(A.saveState(s),7)
assert(restored.runoff.actionbar[1].pool==0 and restored.runoff.actionbar[2].pool==.38)
print("Three deposit profiles change painted area on surveyed rims and preserve material saves, rings and brush hits.")
