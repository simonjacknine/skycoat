local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local state=A.newState(1729)
local opts={effekt=3,reduced=false,blitz=false}
local light={}
A.mixLight(light,720,true)
A.restoreRunoff(state,nil)
local edges,surfaces=A.runtime.edges,A.runtime.surfaces
local function draw(key)
    if surfaces[key] then surfaces[key]:draw(state,light,opts,0,false) end
    edges[key]:draw(state,light,opts,0,false)
end
local function visible(edge,family)
    local rows={}
    for i,r in pairs(edge.pool[family] or {}) do
        if r.shown then
            assert(A.edgeClear(edge.geom,r.x,r.y,r.nx,r.ny,r.w/2,r.h/2))
            rows[i]=r
        end
    end
    return rows
end
local function film(key)
    local edge=edges[key]
    local s=surfaces[key]
    local n,opacity=0,0
    local f=s and s.frame or edge.contactFrame
    if f and f:IsVisible() then
        for _,t in ipairs(f.textures) do
            if t.shown and t.path:match("^Condensate[12]$") then
                assert(t.blend=="BLEND" and t.owner==f)
                assert(t.masks[1]==(s and s.nativeMask or edge.contactMask))
                if s then assert(t.masks[2]==s.cutout) end
                n=n+1; opacity=opacity+t.alpha
            end
        end
    end
    return n,opacity
end
for _,key in ipairs(C.nativeContourKeys) do draw(key); assert(film(key)==0) end
state.condensation=.84
for _,key in ipairs(C.nativeContourKeys) do
    local previous=0
    for level=1,3 do
        opts.effekt=level; draw(key)
        local n,opacity=film(key)
        assert(n>0 and opacity>0,"visible native condensate missing on "..key)
        if surfaces[key] then assert(level==1 or opacity==previous,"condensate brightness changed on "..key) end
        previous=opacity
    end
    assert(not next(visible(edges[key],"heatContact")) and state.rain==0 and state.mist==0)
end
state.condensation=0
for _,key in ipairs(C.nativeContourKeys) do draw(key); assert(film(key)==0) end

-- Exercise real humid air as the sole supply. Follow the same water token
-- along a curved section and one detached liquid drop below a lower pocket.
local jungle=A.newState(1729)
local previousWater,lastDrop={},{}
local curved,falling=false,false
for tick=1,900 do
    A.advance(jungle,720,"clear",nil,1,.1,true,29,{humidity=.96,sand=0})
    for _,key in ipairs({"target","actionbar"}) do edges[key]:draw(jungle,light,opts,tick*.1,false) end
    for _,bead in pairs(visible(edges.target,"runnel")) do
        local old=previousWater[bead.token]
        if old and bead.y<old.y-.01 and math.abs(bead.nx-old.nx)>.0001 then curved=true end
        previousWater[bead.token]={y=bead.y,nx=bead.nx}
    end
    for i,drop in pairs(visible(edges.actionbar,"overflow")) do
        if lastDrop[i] and drop.y<lastDrop[i]-.05 and drop.t.path=="OverDrop" then falling=true end
        lastDrop[i]=drop.y
    end
    if curved and falling then break end
end
assert(curved and falling and jungle.rain==0 and jungle.dew==0 and jungle.melt==0,
    "humid air must send an actual bead around the bezel and a liquid drop off the action bar")

for _,key in ipairs(C.nativeContourKeys) do
    local edge=edges[key]
    for i,c in ipairs(state.runoff[key]) do c.drift=i==1 and .18 or .80; c.driftSeed=881+i end
    draw(key)
    assert(next(visible(edge,"sandDrift")),"an exposed shoulder needs a real sand drift on "..key)
    for _,r in ipairs(edge.routes) do
        local dune=visible(edge,"sandDrift")[r.id]
        if dune then
            local x,y,nx,ny=A.runoffPoint(r,0)
            assert(math.abs(dune.x-nx*dune.h/2-x)<.001 and math.abs(dune.y-ny*dune.h/2-y)<.001)
            assert(dune.t.path:match("^SandDrift") and dune.h<edge.profile.reach)
            assert((dune.t.uv and dune.t.uv[1]==1 or false)==(r.side<0))
        end
    end
end
local edge=edges.actionbar
local left,right=visible(edge,"sandDrift")[1],visible(edge,"sandDrift")[2]
assert(left and right and right.w>left.w and right.h>left.h)
local w,h,shape=right.w,right.h,right.asset
state.flow=state.flow+40; draw("actionbar")
assert(right.w==w and right.h==h and right.asset==shape,"clear desert air must leave a settled dune still")

local function impacts(amount,wind)
    state.sandImpact,state.windX,state.blowSeed=amount,wind,793
    local n,movement,previousP,wasIncoming=0,0,nil,false
    local approaching,bounced=false,false
    for tick=0,60 do
        state.flow=tick*(.24+.78*amount)/20
        draw("actionbar")
        for _,family in ipairs({"sandStrike","sandBounce"}) do
            for i,r in pairs(visible(edge,family)) do
                assert(r.t.path:match("SandStrike%d+$") and r.x*wind<0,"only the windward corner can be struck")
                n=n+1
                if family=="sandStrike" then
                    assert(r.ny*wind>0,"incoming streaks must point downwind")
                    approaching=true
                    if i==1 and wasIncoming then movement=movement+math.abs(r.x-previousP) end
                    if i==1 then previousP=r.x end
                else bounced=true end
            end
        end
        wasIncoming=visible(edge,"sandStrike")[1]~=nil
    end
    assert(approaching and bounced,"an airborne grain must strike the rim and rebound")
    return n,movement
end
local low,slow=impacts(.32,1)
local medium=impacts(.62,1)
local high,fast=impacts(1,1)
assert(low<medium and medium<high and fast>slow*1.4,"weather strength must change density and actual grain travel")
impacts(1,-1)
for _,key in ipairs(C.nativeContourKeys) do
    for _,wind in ipairs({1,-1}) do
        local arriving,leaving=false,false
        state.windX=wind
        for i=0,30 do
            state.flow=i/15; draw(key)
            arriving=arriving or next(visible(edges[key],"sandStrike"))
            leaving=leaving or next(visible(edges[key],"sandBounce"))
        end
        assert(arriving and leaving,"missing windward impact or rebound on "..key)
    end
end
opts.reduced=true
state.flow=2; draw("actionbar")
local still={}
for i,r in pairs(visible(edge,"sandStrike")) do still[i]={r.x,r.y,r.w,r.h,r.alpha} end
assert(next(still) and not next(visible(edge,"sandBounce")))
state.flow=99; draw("actionbar")
for i,r in pairs(visible(edge,"sandStrike")) do
    local old=assert(still[i]); assert(r.x==old[1] and r.y==old[2] and r.w==old[3] and r.h==old[4] and r.alpha==old[5])
end
state.sandImpact=0; draw("actionbar")
assert(not next(visible(edge,"sandStrike")) and visible(edge,"sandDrift")[2].asset==shape)

-- A moved native widget covers only the windward shoulder. Its new box
-- must remove the source of a strike as well as the deposit at that contact.
local ax,ay=edge.geom.anchor:GetCenter()
local x,y=A.runoffPoint(edge.routes[1],0)
MainStatusTrackingBarContainer=C.native(UIParent,"Frame",ax+x,ay+y+5,37,17)
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
state.sandImpact,state.windX,state.condensation=1,1,.85
draw("actionbar")
assert(not visible(edge,"sandDrift")[1] and visible(edge,"sandDrift")[2])
assert(not visible(edge,"sandStrike")[1] and not visible(edge,"sandBounce")[1])
assert(next(visible(edge,"condensate")))
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
MinimapCompassTextureUnderlay.visible=true
local host,art,arcs,clip=A.findSurface("minimap")
local circle=A.newSurface("minimap")
assert(circle:bind(host,art,arcs,clip))
circle:draw(state,light,opts,0,false)
assert(circle.rotating and circle.guarded)
for _,r in ipairs(circle.condensate) do
    assert(r.texture.shown and r.texture.masks[3]==circle.guard)
end
C.combat=true; C.event("PLAYER_REGEN_DISABLED")
for _,key in ipairs(C.nativeContourKeys) do assert(edges[key].active and edges[key].frame:IsVisible()) end
print("Masked humid rims, fixed leeward dunes, directed impact and rebound, graded movement and combat verified")
