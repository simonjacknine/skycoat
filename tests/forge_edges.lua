local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local edges=A.runtime.edges
local s=A.newState(1729)
local light={}
A.mixLight(light,720,true)
local settings={effekt=3,reduced=false,blitz=false}
local function draw(key)
    edges[key]:draw(s,light,settings,0,false)
end
local function count(edge,asset)
    local n,opacity=0,0
    for _,rows in pairs(edge.pool) do
        for _,r in pairs(rows) do
            if r.shown and r.asset:match(asset) then
                assert(r.t.shown and A.edgeClear(edge.geom,r.x,r.y,r.nx,r.ny,r.w/2,r.h/2))
                n=n+1; opacity=opacity+r.alpha
            end
        end
    end
    return n,opacity
end
local function shown(edge,family,i)
    local r=edge.pool[family] and edge.pool[family][i]
    return r and r.shown and r
end
local function root(r)
    return r.x-r.nx*r.h/2,r.y-r.ny*r.h/2
end
local function overlapsSource(plume,x,y,nx,ny,w,h)
    local px,py=root(plume)
    local dx,dy=px-x,py-y
    local depth=dx*nx+dy*ny
    assert(depth>=-.001 and depth<=h+.001 and math.abs(dx*ny-dy*nx)<=w/2+.001,
        "the wisp must start inside the evaporating footprint")
    assert(plume.ny>0 and plume.h*plume.ny>.5,"vapour rises in screen space")
end

-- A hot zone name or an aggregate steam value cannot paint a dry surface.
s.steam=1; s.glow=0
for _,key in ipairs(C.nativeModuleKeys) do
    draw(key)
    assert(count(edges[key],"^Heat")==0)
end
s.glow=1
for _,key in ipairs(C.nativeModuleKeys) do
    local e=edges[key]
    local previous=0
    for level=1,3 do
        settings.effekt=level; draw(key)
        local n,total=count(e,"^HeatRim$")
        assert(n>=2 and total>0,"missing dry metal glow on "..key)
        local h=e.pool.heatRim[1].h
        assert(h>previous,"a higher profile should cover more of the rim")
        assert(count(e,"^HeatVapor")==0)
        previous=h
    end
    if key=="player" or key=="target" or key=="minimap" then
        local curved=false
        for _,pass in ipairs({"heatRim","heatContact"}) do
            for _,r in pairs(e.pool[pass] or {}) do
                if r.shown and math.abs(r.nx)>.12 and math.abs(r.ny)>.12 then curved=true end
            end
        end
        assert(curved,"heat must follow the rounded native metal on "..key)
    end
    if key=="player" or key=="target" or key=="actionbar" then
        local face=assert(e.contactFrame,"opaque native metal needs a protected front contact pass on "..key)
        assert(face:IsVisible() and face:GetParent()==UIParent and face.mouse==false and face.wheel==false
            and face.anchor==e.geom.anchor)
        assert(e.contactMask.all==face and e.contactMask.atlas==e.geom.anchor:GetAtlas())
        local long=false
        for _,r in pairs(e.pool.heatContact) do
            if r.shown then
                assert(r.t.owner==face and r.t.blend=="BLEND" and r.t.masks[1]==e.contactMask)
                assert(r.h<=2.25 and A.edgeClear(e.geom,r.x,r.y,r.nx,r.ny,r.w/2,r.h/2))
                if r.w>e.geom.width*.45 then long=true end
            end
        end
        assert(long,"a clear metal rail must retain a continuous copper filament on "..key)
    end
end

local map=edges.minimap
local sources={
    {"snow","bank","snowSteam"}, {"frost","ice","frostSteam"}, {"wet","water","wetSteam"},
}
for _,row in ipairs(sources) do
    local site=s.sites[row[1]][1]
    site.mass,site.shape,site.steam,site.steamShape=.63,9281,.8,9281
    if row[1]=="wet" then site.zone,site.steamZone="top","top" end
    draw("minimap")
    local deposit=assert(shown(map,row[2],1))
    local plume=assert(shown(map,row[3],1),"missing local evaporation from "..row[1])
    assert(plume.w<plume.h*.70 and plume.alpha<=.32 and plume.t.blend=="BLEND",
        "even the highest effect level keeps evaporation thin and translucent")
    local x,y=root(deposit)
    overlapsSource(plume,x,y,deposit.nx,deposit.ny,deposit.w,deposit.h)
    assert(count(map,"^HeatVapor")==1)
    if row[1]=="wet" then
        site.mass=.001; draw("minimap")
        local beforeX,beforeY=root(assert(shown(map,"wetSteam",1)))
        -- The model can clear the film and choose an unrelated site for the
        -- next episode while the last visible strand is still dispersing.
        site.mass,site.shape,site.zone=0,17493,"edges"
        draw("minimap")
        local afterX,afterY=root(assert(shown(map,"wetSteam",1)))
        assert(math.abs(afterX-beforeX)<.02 and math.abs(afterY-beforeY)<.02,
            "a fading film must retain its own steam shape and zone")
    end
    site.steam,site.mass=0,0
end

-- The two runoff reservoirs are independent of global surface sites.
A.advance(s,720,"clear",nil,1,.05,true,"cold")
local action=edges.actionbar
local c=s.runoff.actionbar[1]
c.bank,c.feed,c.footSnow,c.pool=.46,.20,.43,.57
c.headSteam,c.footSteam=.92,0
draw("actionbar")
assert(shown(action,"headSteam",1) and not shown(action,"footSteam",1))
c.headSteam,c.footSteam=0,.92
draw("actionbar")
local vapor=assert(shown(action,"footSteam",1))
assert(not shown(action,"headSteam",1) and count(action,"^HeatVapor")==1)
local basin=assert(shown(action,"basin",1))
local x,y=root(basin)
overlapsSource(vapor,x,y,basin.nx,basin.ny,basin.w,basin.h)
assert(A.edgeClear({blocks={action.geom.rim}},vapor.x,vapor.y,vapor.nx,vapor.ny,vapor.w/2,vapor.h/2),
    "vapour at a lower pocket must stay outside the bar")
local px,py=root(vapor)
local asset,h,orientation=vapor.asset,vapor.h,vapor.nx
s.flow=s.flow+.67; draw("actionbar")
local xx,yy=root(vapor)
assert(math.abs(px-xx)<.00001 and math.abs(py-yy)<.00001 and vapor.asset==asset)
assert(math.abs(vapor.h-h)>.01 or math.abs(vapor.nx-orientation)>.001,"the wisp should unfurl at its rooted source")
local previous=0
for level=1,3 do
    settings.effekt=level; draw("actionbar")
    assert(vapor.alpha>0 and (level==1 or vapor.alpha==previous) and vapor.asset==asset)
    previous=vapor.alpha
end
settings.reduced=true; draw("actionbar")
local still={vapor.x,vapor.y,vapor.nx,vapor.ny,vapor.w,vapor.h,vapor.alpha}
s.flow=s.flow+3; draw("actionbar")
for i,v in ipairs({vapor.x,vapor.y,vapor.nx,vapor.ny,vapor.w,vapor.h,vapor.alpha}) do
    assert(still[i]==v,"reduced-motion vapour must be static")
end
settings.reduced=false; c.footSteam=nil
c.packets[1]={p=.02,shape=281,serial=3,snow=0,water=.3,ice=0,steam=.62}
draw("actionbar")
local travelling=assert(shown(action,"passSteam",1))
local bead=assert(shown(action,"runnel",1))
local bx,by=root(bead)
overlapsSource(travelling,bx,by,bead.nx,bead.ny,bead.w,bead.h)
assert(count(action,"^HeatVapor")==1)
settings.reduced=true; draw("actionbar"); assert(not shown(action,"passSteam",1))
c.packets[1]=nil; c.footSteam=.92
local ax,ay=action.geom.anchor:GetCenter()
MainStatusTrackingBarContainer=C.native(UIParent,"Frame",ax+x,ay+y-5,28,13)
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
draw("actionbar")
assert(not shown(action,"footSteam",1),"a neighbouring HUD frame must occlude the emitting pocket")
MainStatusTrackingBarContainer.visible=false
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
c.footSteam=0; s.glow=0
for _,key in ipairs(C.nativeModuleKeys) do
    draw(key); assert(count(edges[key],"^Heat")==0,"residual heat sprites on "..key)
end

-- A turn between two material ticks can put a native rotating compass marker
-- over a dry, settled glow. The guard hides that previously safe quad now.
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
MinimapCompassTextureUnderlay.visible=true
C.facing=0; C.layout("EDIT_MODE_LAYOUTS_UPDATED")
s.glow=1; draw("minimap")
assert(map.geom.rotating)
local spoke
for _,r in pairs(map.pool.heatRim) do if r.shown then spoke=r; break end end
assert(spoke)
C.facing=math.atan2(spoke.y+.012*map.geom.height,spoke.x)
C.advance(.001)
assert(not spoke.t.shown and map.compassDirty,"a turning marker must hide stale outer heat between draws")
C.facing=0; C.run(.3)
assert(not map.compassDirty,"a settled heading should return the HUD to its normal idle schedule")
draw("minimap"); assert(spoke.shown)
for _,key in ipairs({"actionbar","player","target"}) do
    draw(key); assert(edges[key].contactFrame:IsVisible())
end
C.combat=true; C.event("PLAYER_REGEN_DISABLED")
for _,key in ipairs(C.nativeModuleKeys) do
    local e=edges[key]
    assert(e.active and e.frame:IsVisible())
end
print("Five native heated contours, source-local rising vapour, pocket clearance, effect levels and reduced motion verified")
