local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local state,light=A.newState(97),{}
A.mixLight(light,720,true)
local settings={effekt=3,reduced=false,blitz=true,wischen=true}
local surface=A.runtime.surfaces.tracker
local edge=A.runtime.edges.tracker
local testEdge=A.newOverhang("tracker")
testEdge.frame=edge.frame
testEdge.geom={blocks={},scale=1}
testEdge.drawnState=state

local seen,bankCount,total={},{},0
local function observe(r)
    if not (r and r.paletteGroup) then return end
    local g=r.paletteGroup
    local path=(r.t or r.texture).path
    assert(path:match("^Palettes/"..g.bank.."/"..g.name.."%d+$"))
    if seen[path] then return end
    local file=assert(io.open("Skycoat/Media/"..path..".tga","rb"))
    assert(file:read(3)=="\0\0\2")
    file:close()
    seen[path]=true
    total=total+1
    bankCount[g.bank]=(bankCount[g.bank] or 0)+1
end
-- Exercise real paint()/SetTexture calls for every lookup, with distinct interior
-- deposits and flights. Fixed edge quads isolate artwork from target/obstacle layout.
local edgeRoles={
    {"bank","OverBank2"},{"snowFront","SnowLip2"},{"ice","OverRime1"},{"icicle","Icicle1"},{"fallingIce","Icicle1"},
    {"sandRibbon","SandRibbon2"},{"sandCurl","SandCurl1"},{"flash","OverGlint"},
    {"silt","OverGrain"},{"sandStrike","SandStrike1"},{"headSteam","HeatVapor2"},{"heatRim","HeatRim"},
}
local actualGroups={"flakes","snow","crust","frost","dust","glints"}
state.glow,state.fall,state.blow,state.flow=1,1,1,.37
local s1=state.sites.snow[1]
s1.mass=1
state.sites.frost[1].mass,state.sites.dust[1].mass=1,1
for seed=1,2200 do
    state.seed,s1.shape,state.sites.frost[1].shape,state.sites.dust[1].shape=seed,seed,seed,seed
    -- Different material sites can use the same recycled widget over the session.
    surface.drawnState=nil
    surface:draw(state,light,settings,0,false,true)
    for _,family in ipairs(actualGroups) do
        for _,r in ipairs(surface[family]) do if r.alpha>0 then observe(r) end end
    end
    observe(surface.heatPatina)
    for _,role in ipairs(edgeRoles) do
        local r=testEdge:effectQuad(role[1],1,1,role[2],20,20,0,1,12,8,1,1,1,1,nil,nil,nil,nil,seed)
        assert(r.asset==role[2],"semantic material identifier changed")
        observe(r)
    end
    assert(testEdge.pool.icicle[1].paletteIndex==testEdge.pool.fallingIce[1].paletteIndex)
    -- Crust and bridges share the exact seeded shape of the deposited base.
    assert(surface.snow[1].paletteIndex==surface.crust[1].paletteIndex)
    local r=testEdge:effectQuad("bridges",1,1,"OverBridge2",20,20,0,1,12,8,1,1,1,1,nil,nil,nil,nil,seed)
    assert(r.paletteIndex==testEdge.pool.bank[1].paletteIndex)
    assert(r.paletteIndex==testEdge.pool.snowFront[1].paletteIndex and testEdge.pool.snowFront[1].paletteMask)
    observe(r)
    if total==900 then break end
end
for _,bank in ipairs({"Snow","Ice","Icicles","BrokenIce","Wind","Storm","Sand","Heat","Sun"}) do
    assert(bankCount[bank]==100,bank.." reached "..tostring(bankCount[bank]))
end

-- Repeated real renderer calls with a parked seed must neither rehash nor
-- obtain a texture, rebuild a path, allocate work tables or touch the widget.
local region=testEdge.pool.icicle[1]
local texture=region.t
local writes,hashes=0,0
local setTexture,unit=texture.SetTexture,A.unit
texture.SetTexture=function(...) writes=writes+1; return setTexture(...) end
A.unit=function(...) hashes=hashes+1; return unit(...) end
local stableSeed=region.paletteSeed
collectgarbage("collect"); collectgarbage("stop")
local before=collectgarbage("count")
for i=1,1000 do
    testEdge:effectQuad("icicle",1,1,"Icicle1",20,20,0,1,12,8,1,1,1,1,nil,nil,nil,nil,stableSeed)
end
local delta=collectgarbage("count")-before
collectgarbage("restart")
assert(writes==0 and hashes==0 and delta<1,("retained palette path: %d writes, %d hashes, %.2f KiB"):format(writes,hashes,delta))
texture.SetTexture,A.unit=setTexture,unit

-- An oriented, mirrored and cropped artwork sample must swat exactly the
-- same true source pixel the game paints. This goes through the normal brush.
local x,y=A.edgePoint(edge.geom,"top",.42,12)
edge.drawnState,edge.brushClock=state,0
edge.frame:Show()
edge.brushBurst=function() end
local function probe(nx,ny,flip,u0,u1)
    edge.pass=edge.pass+1
    local r=edge:effectQuad("sandStrike",1,1,"SandStrike1",x,y+8,nx,ny,12,7,1,1,1,1,
        false,flip,nil,0,349,u0,u1)
    assert(r and r.paletteMask)
    local file=assert(io.open("Skycoat/Media/"..r.t.path..".tga","rb"))
    local data=file:read("*a"); file:close()
    local w,h=data:byte(13),data:byte(15)
    local found,miss=false,false
    for row=1,30 do for col=1,30 do
        local u,v=(col+.5)/32,(row+.5)/32
        local rel=(u-r.uvLeft)/(r.uvRight-r.uvLeft)
        if rel>.02 and rel<.98 then
            local bits=r.paletteMask[row-r.paletteMask[1]+2]
            local painted=row>=r.paletteMask[1] and bits and math.floor(bits/2^col)%2==1
            local pixel=data:byte(22+4*((h-1-math.floor(h*v))*w+math.floor(w*u)))
            if (painted and not found) or (pixel==0 and not miss) then
                local across,up=(rel-.5)*r.w,(.5-v)*r.h
                local px,py=r.x+ny*across+nx*up,r.y-nx*across+ny*up
                local hit=edge:brush(state,nil,px-.001,py,px+.001,py,1,true,0)
                assert((hit and pixel>=32) or (not hit and pixel==0),"brush disagreed with the sampled TGA")
                if hit then
                    found=true
                    edge:clearBrush()
                    r.t:Show(); r.shown=true
                else miss=true end
            end
        end
    end end
    assert(found and miss)
end
probe(0,-1,true,.12,.87)
probe(.6,.8,false,.18,.81)
print(("900 real texture paths reached; retained selections used %.2f KiB, 0 reassignments; crop and mirror checked."):format(delta))
