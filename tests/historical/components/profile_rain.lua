local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=dofile("tests/historical/contour_fixture.lua")(C)
local circle=dofile("tests/historical/minimap_fixture.lua")(A)
local edges=bar.contours(A)
local wet=A.newState(1729)
for i=1,300 do A.advance(wet,720,"rain",3,1,.1,true,"mild") end
local light={}
A.mixLight(light,720,true)
local opts={effekt=3,reduced=false,blitz=false}
local function draw(edge,state,time,loop) edge:draw(state,light,opts,time,loop) end
local function visible(edge,family)
    local result={}
    for id,r in pairs(edge.pool[family] or {}) do
        if r.shown then result[id]=r end
    end
    return result
end
local function inBand(edge,r)
    local station=assert(r.rainOutlet)
    for _,dx in ipairs({-.5,.5}) do
        for _,dy in ipairs({-.5,.5}) do
            local x,y=r.x+dx*r.w,r.y+dy*r.h
            local normal=(x-station.x)*station.nx+(y-station.y)*station.ny
            local tangent=(x-station.x)*station.ny-(y-station.y)*station.nx
            assert(normal>=-.00001 and normal<=edge.profile.reach+.00001)
            assert(math.abs(tangent)<=station.room+.00001)
            if edge.key=="minimap" then
                local radius=edge.geom.width*.456
                local radial=math.sqrt(x*x+(y+.012*edge.geom.height)^2)
                assert(radial>=radius and radial<=radius+edge.profile.reach+.00001)
            end
        end
    end
    assert(A.edgeClear(edge.geom,r.x,r.y,r.nx,r.ny,r.w/2,r.h/2))
    assert(r.nx==0 and r.ny==-1 and r.owner==edge.frame and r.owner.mouse==false and r.owner.wheel==false)
end
local function signature(edge)
    local rows={}
    for id,r in pairs(visible(edge,"rainOutlets")) do
        rows[#rows+1]=("%d %.8f %.8f %.8f %.8f %.8f"):format(id,r.x,r.y,r.w,r.h,r.alpha)
    end
    table.sort(rows)
    return table.concat(rows,"/")
end

for _,key in ipairs({"minimap","tracker","target","actionbar"}) do
    local edge=key=="minimap" and circle or edges[key]
    local previous,sites,side,falling=0,{},false,false
    for tier=1,3 do
        opts.effekt=tier
        local total,lastY=0,{}
        for tick=0,36 do
            wet.flow=tick/18
            draw(edge,wet,0,false)
            for _,family in ipairs({"incoming","drips","overflow","rainOutlets"}) do
                for id,r in pairs(visible(edge,family)) do
                    total=total+1
                    if family=="rainOutlets" then
                        inBand(edge,r)
                        sites[id]=true
                        side=side or r.rainOutlet.ny==0
                        if lastY[id] and r.y<lastY[id]-.35 then falling=true end
                        lastY[id]=r.y
                    end
                end
            end
        end
        assert(total>previous,key.." rain density for tier "..tier)
        previous=total
    end
    local count=0
    for _ in pairs(sites) do count=count+1 end
    assert(count>=4 and falling,key.." needs separate flowing rain outlets")
    if key=="actionbar" then assert(side and count>=12) end
    opts.reduced=true
    draw(edge,wet,2,false)
    local still=signature(edge)
    wet.flow=17
    draw(edge,wet,19,false)
    assert(#still>0 and signature(edge)==still,key.." reduced rain must hold still")
    opts.reduced=false
end

local action=edges.actionbar
local dry=A.newState(1729)
draw(action,dry,0,false)
assert(not next(visible(action,"rainOutlets")))
dry.melt=1
draw(action,dry,0,false)
assert(not next(visible(action,"rainOutlets")),"melting requires actual liquid")
dry.melt=0
for _,site in ipairs(dry.sites.wet) do site.mass=1 end
draw(action,dry,0,false)
assert(not next(visible(action,"rainOutlets")),"an old wet sheen alone cannot rain")
local loop=A.primeLoop(1729)
local seam
for _,t in ipairs({0,.001,4.999,5,10}) do
    A.sampleLoop(loop,t)
    draw(action,loop,t,true)
    if t==0 then seam=signature(action)
    elseif t%5==0 then assert(signature(action)==seam and #seam>0) end
end

wet.flow=.52
draw(action,wet,20,false)
local id,r=next(visible(action,"rainOutlets"))
local x,y=r.x,r.y
assert(action:brush(wet,nil,x-r.w*.4,y,x+r.w*.4,y,1,false,20))
draw(action,wet,20.05,false)
assert(not visible(action,"rainOutlets")[id] and next(visible(action,"brushSpray")))
draw(action,wet,21,false)
assert(visible(action,"rainOutlets")[id],"swat must expire")

local old=action.rainStations
bar.layout{x=540,y=200,horizontal=false,count=6,rows=1,endcaps=false,paging=false}
bar.contour(A,action)
draw(action,wet,22,false)
local wall=0
for _,drop in pairs(visible(action,"rainOutlets")) do
    inBand(action,drop)
    if drop.rainOutlet.ny==0 then wall=wall+1 end
end
assert(action.rainStations~=old and wall>=4,"resized vertical rails need newly measured rain sites")
local one,first=next(visible(action,"rainOutlets"))
local ax,ay=action.geom.anchor:GetCenter()
local control=C.native(UIParent,"Frame",ax+first.x,ay+first.y,12,22)
MainStatusTrackingBarContainer=control
bar.contour(A,action)
draw(action,wet,22,false)
assert(not visible(action,"rainOutlets")[one],"a newly overlapping native control must occlude the drop")
control.visible=false
print("Three rain tiers, wet supply, circular and native rims, vertical gravity, protected controls, reduced motion, swats and loop seam passed")
