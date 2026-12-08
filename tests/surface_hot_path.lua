local C=dofile("tests/client.lua")
local sin,cos,floor=math.sin,math.cos,math.floor
local sineCalls,cosineCalls=0,0
math.sin=function(x) sineCalls=sineCalls+1; return sin(x) end
math.cos=function(x) cosineCalls=cosineCalls+1; return cos(x) end
local A=C.load()
local failures={}
local function check(ok,message)
    if not ok then failures[#failures+1]=message end
end
local light,options={},{effekt=2,wischen=true}
A.mixLight(light,720,true)
local edges=A.runtime.edges
local function surface(key)
    local target=A.newSurface(key)
    local native=A.runtime.surfaces[key]
    assert(target:bind(native.frame:GetParent(),native.art,native.openArcs))
    return target
end
local tracker=surface("tracker")
local state=A.newState(1729)
state.rain,state.fall,state.blow,state.condensation=1,1,1,.9
for i,site in ipairs(state.sites.snow) do
    site.mass,site.shape=1,793+i
end
tracker:draw(state,light,options,0,true,true)
local edge=edges.tracker
do
    local clips,surfaceReads,edgeReads=0,0,0
    local clip,showSurface,showEdge=A.brushHit,tracker.sourceVisible,edge.sourceVisible
    A.brushHit=function(...) clips=clips+1; return clip(...) end
    tracker.sourceVisible=function(self) surfaceReads=surfaceReads+1; return showSurface(self) end
    edge.sourceVisible=function(self) edgeReads=edgeReads+1; return showEdge(self) end
    for i=1,8 do
        assert(not tracker:brush(state,edge,141,0,145,0,.5,false,0,100))
    end
    print(("surface misses (8 strokes): %d narrow clips, %d surface and %d edge source checks"):format(clips,surfaceReads,edgeReads))
    check(clips==0,"a stroke in the empty right end of the header entered the sprite clipper")
    check(surfaceReads==1 and edgeReads==1,"native source queries repeated within one driver tick")
    tracker.art.forbidden=true
    local snow=tracker.snow[1]
    assert(not tracker:brush(state,edge,snow.x-snow.size,snow.y,snow.x+snow.size,snow.y,1,false,0,101))
    assert(snow.alpha>0 and not state.brush,"next tick reused a forbidden source")
    tracker.art.forbidden=false
    local checkSource=A.sourceVisibleAt or function(layer) return layer:sourceVisible() end
    assert(checkSource(tracker,102))
    tracker.art.forbidden=true
    assert(not checkSource(tracker),"a direct event query reused a previous tick")
    tracker.art.forbidden=false
    assert(checkSource(tracker,103) and checkSource(edge,103))
    tracker.art.alpha=0
    assert(tracker:bind(tracker.frame:GetParent(),tracker.art,tracker.openArcs))
    edge:bind(edge.geom)
    check(not checkSource(tracker,103) and not checkSource(edge,103),"rebinding either layer must invalidate its source read")
    tracker.art.alpha=nil
    assert(checkSource(tracker,104) and checkSource(edge,104),"a hidden source was cached across ticks")
    A.brushHit,tracker.sourceVisible,edge.sourceVisible=clip,nil,showEdge
end

do
    local rain=A.newState(2077)
    rain.rain,rain.wind,rain.windX=.6,0,0
    tracker:draw(rain,light,options,0,false,true)
    local drop=tracker.drops[1]
    local speed=.7+drop.variation*.42
    local flow=(1.5-drop.phase)/speed
    rain.flow=flow
    tracker:draw(rain,light,options,0,false,true)
    local x0,w0=drop.x,drop.size
    local point,size=drop.texture.SetPoint,drop.texture.SetSize
    local points,sizes=0,0
    drop.texture.SetPoint=function(...) points=points+1; return point(...) end
    drop.texture.SetSize=function(...) sizes=sizes+1; return size(...) end
    for step=1,4 do
        -- At this speed and wind the drop advances .02 units and widens .015 units per sample.
        rain.flow=flow+step*.02/(tracker.w*.22*.1*speed)
        rain.rain=.6+step*.015/(tracker.w*.055)
        tracker:draw(rain,light,options,step,false,true)
        check(math.abs(drop.texture.x-x0-step*.02)<=.05000001
            and math.abs(drop.texture.w-w0-step*.015)<=.05000001,"subpixel steps accumulated beyond the widget tolerance")
        assert(drop.x==drop.texture.x and drop.size==drop.texture.w,"collision pose differs from displayed pose")
    end
    print(("four subpixel steps: %d SetPoint, %d SetSize"):format(points,sizes))
    check(points==1 and sizes==1,"subpixel movement or resizing kept calling the widget")
    drop.texture.SetPoint,drop.texture.SetSize=nil,nil
end

do
    local map=surface("minimap")
    local snow=A.newState(1729)
    local site=snow.sites.snow[1]
    site.mass,site.shape=.64,793
    map:draw(snow,light,options,0,false,true)
    local row=map.snow[1]
    local nx,ny=-sin(row.angle),cos(row.angle)
    local right=row.x+(math.abs(nx)+math.abs(ny))*row.size*.5
    local block={left=right-.002,right=right+3,bottom=row.y-100,top=row.y+100}
    local clip={open=15,blocks={block}}
    assert(not A.edgeClear(clip,row.x,row.y,nx,ny,row.size*.5,row.size*.5))
    assert(map:bind(map.frame:GetParent(),map.art,15,clip))
    -- A subpixel shrink just clears the pin. The displayed widget must also shrink.
    site.mass=.6395
    map:draw(snow,light,options,1,false,true)
    local t=row.texture
    check(row.alpha>0 and A.edgeClear(clip,t.x,t.y,nx,ny,t.w*.5,t.h*.5),
        "widget tolerance left a visible deposit inside a new obstacle")
    site.mass=.64
    map:draw(snow,light,options,2,false,true)
    assert(row.alpha==0,"a subpixel increase crossed the native obstacle")
end

do
    local map=surface("minimap")
    state.rain,state.fall,state.blow=1,1,1
    state.wind,state.windX=.6,-.35
    map:draw(state,light,options,0,true,true)
    sineCalls,cosineCalls=0,0
    local frames=20
    for i=1,frames do
        state.flow=i*.017
        map:draw(state,light,options,i,true,true)
        local drop=map.drops[1]
        local u=(state.flow*2+drop.phase)%1
        local alpha=math.min(1,A.effectGain[options.effekt]*sin(math.pi*u)^2*.83)
        if alpha>.005 then assert(math.abs(drop.alpha-alpha)<=1/4096,"rain envelope left its alpha quantization interval") end
        local sign=cos(drop.theta)>0 and -1 or 1
        local travel=(u-.5)*((.10+.15*state.wind)*sign-.073*state.windX*sin(drop.theta))
        if drop.alpha>0 then
            local angle=drop.theta+travel
            assert(math.abs(drop.texture.x-map.ringWidth*.452*cos(angle))<=.05000001)
            assert(math.abs(drop.texture.y-(map.ringY+map.ringWidth*.452*sin(angle)))<=.05000001)
        end
    end
    print(("minimap precipitation (%d redraws): %d sin, %d cos"):format(frames,sineCalls,cosineCalls))
    check(sineCalls+cosineCalls<=frames*2*(#map.drops+#map.flakes+#map.grains),
        "precipitation recalculated its envelope or original bearing for each particle")
    sineCalls,cosineCalls=0,0
    for i=1,frames do
        state.sites.snow[1].mass=.7+i*.01
        map:draw(state,light,options,i,true,true)
    end
    print(("fixed minimap bearings and glints (%d deposit changes): %d sin, %d cos"):format(frames,sineCalls,cosineCalls))
    check(sineCalls+cosineCalls==0,"changing deposited mass recomputed stationary bearings or light angles")
end

do
    -- Force the retained families to repaint and change lighting in each pass.
    local function redraw(i)
        options.effekt=i%2+1
        light.x=i%2*.25
        tracker:draw(state,light,options,i,true,true)
    end
    local function redrawBatch(count)
        for i=1,count do redraw(i) end
    end
    redrawBatch(30)
    collectgarbage("collect")
    collectgarbage("stop")
    -- Warm the same loop and renderer call depth after Lua 5.1 shrinks its
    -- stack during collection. The measurement covers steady-state redraws.
    redrawBatch(4)
    local before=collectgarbage("count")
    redrawBatch(200)
    local allocated=collectgarbage("count")-before
    collectgarbage("restart")
    print(("200 warm surface resets and light changes: %.2f KiB"):format(allocated))
    check(allocated<2,"changing retained lighting and effect inputs generated transient draw tables")
end

do
    -- Isolate the inner particle layer's retained swat from the layout scan and outer spray.
    local layer=surface("tracker")
    local weather=A.newState(1729)
    local reduced={effekt=2,wischen=true,reduced=true}
    weather.rain=.08
    local originalFind,burst,wake=A.findSurface,edge.brushBurst,edge.brushWake
    A.findSurface=function() return edge.geom.owner,layer.art,layer.openArcs end
    edge.brushBurst=function() end
    edge.brushWake=function() end
    local function swipe(clock)
        layer:draw(weather,light,reduced,clock,false,true)
        local row=layer.drops[1]
        assert(row.alpha>0 and layer:brush(weather,edge,row.x-row.size,row.y,row.x+row.size,row.y,1,true,clock))
        assert(row.alpha==0,"wiped airborne particle remained visible")
    end
    for i=1,10 do swipe(i) end
    collectgarbage("collect")
    collectgarbage("stop")
    swipe(11); swipe(12)
    local before=collectgarbage("count")
    for i=13,212 do swipe(i) end
    local allocated=collectgarbage("count")-before
    collectgarbage("restart")
    print(("200 warmed airborne surface hits (isolated layer): %.2f KiB"):format(allocated))
    check(allocated<2,"repeated airborne swats allocated a new record or active set")
    A.findSurface,edge.brushBurst,edge.brushWake=originalFind,burst,wake
end

do
    local realBit,realBit32=bit,bit32
    local function sweep(library)
        local calls=0
        local function band(bits,mask)
            calls=calls+1
            return floor(bits/mask)%2~=0 and mask or 0
        end
        bit=library=="bit" and {band=band} or nil
        bit32=library=="bit32" and {band=band} or nil
        assert(loadfile("Skycoat/Surface.lua"))("Skycoat",A)
        local layer=surface("tracker")
        local snow=A.newState(1729)
        snow.sites.snow[1].mass,snow.sites.snow[1].shape=1,793
        layer:draw(snow,light,options,0,true,true)
        local row=layer.snow[1]
        local hitX,hitY
        edge.brushBurst=function(_,material,x,y)
            assert(material=="snow")
            hitX,hitY=x,y
        end
        assert(layer:brush(snow,edge,row.x-row.size,row.y,row.x+row.size,row.y,1,false,0))
        assert(A.brushedSite(snow,"tracker","inner","snow",1)==0)
        return hitX,hitY,calls
    end
    local x,y=sweep(nil)
    for _,lib in ipairs({"bit","bit32"}) do
        local bx,by,count=sweep(lib)
        assert(bx==x and by==y,"native bit tests changed the first covered texel")
        check(count>0,"installed "..lib.." library was skipped during ink lookup")
    end
    bit,bit32=realBit,realBit32
end
math.sin,math.cos=sin,cos
assert(#failures==0,table.concat(failures,"\n"))
