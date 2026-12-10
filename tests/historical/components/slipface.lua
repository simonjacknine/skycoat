local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=dofile("tests/historical/contour_fixture.lua")(C)
local state=A.newState(1701)
local function close(a,b) return math.abs(a-b)<.0000001 end
local function elapsed(s,kind,level,dt)
    A.advance(s,720,kind,level,1,dt,true,"unlocated")
end
local launched,landed,previous={}, {}, {}
local snapshot
for tick=1,850 do
    elapsed(state,"sand",2,.1)
    local lee=state.windX<0 and 1 or 2
    for _,key in ipairs(C.nativeModuleKeys) do
        local c=state.runoff[key][lee]
        local exposed=state.runoff[key][3-lee]
        assert((exposed.slipMass or 0)==0 and (exposed.sandToe or 0)==0,"windward sand slipped")
        if (c.slipMass or 0)>0 then
            assert(c.slipMass+c.sandToe<=c.drift and c.slipScar>0,"the missing crest must supply the parcel")
            if not previous[key] then launched[key]=(launched[key] or 0)+1 end
            if key=="actionbar" and not snapshot then snapshot=A.saveState(state) end
            previous[key]=true
        elseif previous[key] then
            assert(c.sandToe>0,"the local toe did not receive the slide")
            landed[key]=(landed[key] or 0)+1
            previous[key]=nil
        end
    end
end
for _,key in ipairs(C.nativeModuleKeys) do
    assert((landed[key] or 0)>=3,"a medium dry storm must repeatedly release a lee-face parcel on "..key)
end

local s=A.restoreState(snapshot,42)
local lee=s.windX<0 and 1 or 2
local c=s.runoff.actionbar[lee]
local original=snapshot.runoff.actionbar[lee]
for _,field in ipairs({"drift","driftSeed","sandToe","slipP","slipMass","slipScar","slipLoad"}) do
    assert(original[field]==c[field],"reload moved the avalanche: "..field)
end
-- Remove the external supply and advance only the material solver. All
-- original sand receives the same measurable loss while the parcel lands.
s.sandImpact,s.groundSand,s.blow,s.rain=0,0,0,0
local toe,flight,drift=c.sandToe,c.slipMass,c.drift
for i=1,60 do A.advanceRunoff(s,.05,1,0,0) end
assert(c.slipMass==0 and c.slipP==1 and c.slipScar>0)
assert(close(c.sandToe/c.drift,(toe+flight)/drift),"crest sand disappeared or was counted twice on landing")
assert(close(c.drift,drift*math.exp(-.012*3)),"the avalanche must not change the total local inventory")

local loaded=A.restoreState(A.saveState(s),7)
local other=loaded.runoff.actionbar[3-lee].drift
local pocket=loaded.runoff.actionbar[lee]
local kind,removed=A.displace(loaded,"actionbar","outer","drift",lee,.75)
assert(kind=="sand" and close(removed,c.drift*.75) and close(pocket.drift,c.drift*.25))
assert(close(pocket.sandToe,c.sandToe*.25) and close(pocket.slipScar,c.slipScar*.25)
    and close(loaded.runoff.actionbar[3-lee].drift,other),"a wipe must debit every share of only its local dune")
local mid=A.restoreState(snapshot,42)
local moving=mid.runoff.actionbar[lee]
A.displace(mid,"actionbar","outer","drift",lee,1)
assert(moving.drift==0 and moving.slipMass==0 and moving.sandToe==0 and moving.slipScar==0)
mid.sandImpact,mid.groundSand,mid.blow=0,0,0
A.advanceRunoff(mid,3,1,0,0)
assert(moving.drift==0 and moving.sandToe==0,"a wiped parcel must never land later")
-- Older saves keep their entire inventory at its original footprint.
local old=snapshot.runoff.actionbar[lee]
for _,field in ipairs({"sandToe","slipMass","slipScar","slipP","slipLoad"}) do old[field]=nil end
local legacy=A.restoreState(snapshot,11).runoff.actionbar[lee]
assert(legacy.drift==old.drift and legacy.sandToe==0 and legacy.slipMass==0 and legacy.slipScar==0)

local pictured=A.newState(1701)
A.restoreRunoff(pictured,nil)
local light,opts={}, {effekt=2,reduced=false,blitz=false}
A.mixLight(light,720,true)
local function shown(edge,family,id)
    local q=edge.pool[family] and edge.pool[family][id]
    return q and q.shown and q
end
local function draw(edge) edge:draw(pictured,light,opts,0,false) end
local function posed(c,p)
    c.drift,c.sandToe,c.slipScar,c.slipMass,c.slipP=.80,.08,.105,.105,p
end
local function checkBand(e,r,q)
    local part=r.parts[1]
    assert(e:clearQuad(q.x,q.y,q.nx,q.ny,q.w,q.h),"native HUD collision on "..e.key)
    for _,normal in ipairs({-1,1}) do
        for _,tangent in ipairs({-1,1}) do
            local x=q.x+normal*q.nx*q.h*.5+tangent*q.ny*q.w*.5
            local y=q.y+normal*q.ny*q.h*.5-tangent*q.nx*q.w*.5
            local h
            if part.radius then h=math.sqrt((x-part.cx)^2+(y-part.cy)^2)-part.radius
            else h=(x-part.x1)*part.nx+(y-part.y1)*part.ny end
            assert(h>=-.00001 and h<=22.00001,"slipface vertex outside the native band on "..e.key)
        end
    end
end
local edges=bar.contours(A)
local circle=dofile("tests/historical/minimap_fixture.lua")(A)
for _,key in ipairs({"minimap","tracker","target","actionbar"}) do
    local e=key=="minimap" and circle or edges[key]
    for _,corner in ipairs(pictured.runoff[key]) do posed(corner,.12) end
    draw(e)
    local first={}
    for _,r in ipairs(e.routes) do
        local q=shown(e,"sandSlide",r.id)
        if q then
            local cut=assert(shown(e,"sandCrest",r.id),"sliding sand has no cut source")
            assert(cut.asset:match("^SandCrestCut") and q.asset:match("^SandGrains"))
            checkBand(e,r,q); checkBand(e,r,cut)
            first[r.id]={x=q.x,y=q.y,nx=q.nx,ny=q.ny}
        end
    end
    assert(next(first),"moving grains missing from "..key)
    for _,corner in ipairs(pictured.runoff[key]) do corner.slipP=.83 end
    draw(e)
    local complete=0
    for _,r in ipairs(e.routes) do
        local a,q=first[r.id],shown(e,"sandSlide",r.id)
        if a and q then
            local foot=assert(shown(e,"sandToe",r.id),"delivered sand is invisible on "..key)
            checkBand(e,r,q); checkBand(e,r,foot)
            local x,y=A.runoffPoint(r,r.sandToeP)
            assert(close(foot.x-foot.nx*foot.h*.5,x) and close(foot.y-foot.ny*foot.h*.5,y))
            assert((q.x-x)^2+(q.y-y)^2<(a.x-x)^2+(a.y-y)^2,"grains move away from their own foot")
            assert(q.y<a.y-.2,"grains must descend off the lee face")
            if key=="minimap" then assert(math.abs(a.nx-q.nx)>.012,"grains must turn with the real bezel")
            elseif not r.parts[1].radius then
                assert((q.x-a.x)*r.side>.4 and q.ny>.999 and foot.ny>.999,"flat banks settle on their own ledge")
            end
            complete=complete+1
        end
    end
    assert(complete>0,"the whole avalanche must be visible on at least one exposed "..key.." route")
    opts.reduced=true; draw(e)
    for _,r in ipairs(e.routes) do
        assert(not shown(e,"sandSlide",r.id),"moving avalanche survived reduced motion")
        if first[r.id] then
            assert(shown(e,"sandCrest",r.id).asset:match("^SandCrestCut") and shown(e,"sandToe",r.id),
                "reduced motion lost the changed dune silhouette")
        end
    end
    opts.reduced=false
end

local action=edges.actionbar
for _,family in ipairs({"sandToe","sandSlide","sandCrest"}) do
    local corner=pictured.runoff.actionbar[2]
    posed(corner,.54)
    corner.furrow=nil
    draw(action)
    local q=assert(shown(action,family,2))
    for name,group in pairs(action.pool) do
        for i,other in pairs(group) do if name~=family or i~=2 then other.shown=false; other.t:Hide() end end
    end
    local touched
    for row=1,8 do
        local offset=(.5-(row-.5)/8)*q.h
        local x,y=q.x+q.nx*offset,q.y+q.ny*offset
        local dx,dy=q.ny*q.w*.5,-q.nx*q.w*.5
        if action:brush(pictured,nil,x-dx,y-dy,x+dx,y+dy,.5,true,0) then touched=true; break end
    end
    assert(touched and close(corner.drift,.80) and corner.furrow and not pictured.runoff.actionbar[1].furrow)
    local moved=0; for _,m in ipairs(corner.furrow.piles) do moved=moved+m end
    assert(moved>0 and close(corner.sandToe,family=="sandToe" and .04 or .08)
        and close(corner.slipMass,family=="sandSlide" and .0525 or .105),
        "only the painted "..family.." can supply the endpoint berm")
end

MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
MinimapCompassTextureUnderlay.visible=true
C.facing=0
local map=dofile("tests/historical/minimap_fixture.lua")(A,circle)
draw(map)
local base=assert(shown(map,"sandDrift",1))
C.facing=math.atan2(base.y+.012*map.geom.height,base.x)
map:guardCompass()
for _,family in ipairs({"sandDrift","sandCrest","sandSlide","sandToe"}) do
    assert(not shown(map,family,1),"the rotating compass left a detached "..family)
end
print("Conserved lee-face slips, curved and straight grain paths, reduced motion, wipes and reload checked.")
