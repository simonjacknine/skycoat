local C,A,groups=dofile("tests/player_winter_fixture.lua")(6257,true)
local parent,compass,profile,w,h=A.resolveWeatherProfile("minimap")
assert(parent==MinimapBackdrop and compass==MinimapCompassTexture and w==253 and h==253)
assert(profile.layers[1].phases[1]:find("Rain\\RingR03",1,true))
for i,layer in ipairs(profile.layers) do
    if layer.class=="snowdrift" then
        assert(layer.phases[1]:find("Gusts\\RingW02",1,true))
        assert(profile.layers[i+1].class=="meltwater","powder must stay behind meltwater")
    end
end
local driver=A.profileRenderer
assert(driver:isBound("minimap") or driver:bind("minimap",true))
local layers,files={},{}
local function check(path)
    if files[path] then return end
    local f=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
    local b={f:read(18):byte(1,18)}
    local width,height=b[13]+256*b[14],b[15]+256*b[16]
    assert(b[3]==2 and b[17]==32 and b[18]==40 and f:seek("end")==18+4*width*height,path)
    f:close()
    files[path]=true
end
for _,row in ipairs(profile.layers) do
    assert(row.point=="TOPLEFT" and row.relativePoint=="TOPLEFT")
    layers[row.class]=(layers[row.class] or 0)+1
    for _,path in ipairs(row.phases) do check(path) end
    if row.thaw then
        -- Rain can wet a full dune before any of its sand has washed away.
        if row.class=="sand" then assert(row.thaw[8]~=row.phases[8])
        elseif row.class=="sandstorm" then assert(row.thaw[3]~=row.phases[3])
        else assert(row.thaw[#row.thaw]==row.phases[#row.phases]) end
        for _,path in ipairs(row.thaw) do check(path) end
    end
    if row.fracture then
        local split=assert(A.profileFracture(row))
        for _,part in ipairs(split.stages or {split}) do
            check(part.texture)
            check(part.rest)
            if part.cracked then check(part.cracked) end
            for _,path in ipairs(part.after) do check(path) end
        end
        for _,path in ipairs(split.rebuild or {}) do check(path) end
    end
end
assert(layers.snow==5 and layers.snowfall and layers.snowslide==2,"missing snow layers")
assert(layers.rainfilm and layers.meltwater and layers.ice and layers.glaze==2 and layers.icefringe and layers.icicle)
local _,_,header=A.resolveWeatherProfile("minimapHeader")
assert(header.layers[1].phases[1]:find("Rain\\HeaderR03",1,true))
for _,row in ipairs(header.layers) do
    for _,path in ipairs(row.phases) do check(path) end
    for _,path in ipairs(row.thaw or {}) do check(path) end
end
local ring
for _,group in ipairs(groups) do
    if group.texture.owner.parent==parent then ring=group.texture.owner end
end
assert(ring and not ring.mouse and not ring.wheel)
local function visible(id)
    for _,tex in ipairs(ring.textures) do
        if tex.shown and tex.path and tex.path:find("/"..id,1,true) then return tex end
    end
end
local function animation(key)
    local t=assert(visible(key),key)
    for _,g in ipairs(groups) do if g.texture==t then return g end end
    error(key)
end
local s=A.newWeatherState(6257)
local now=GetTime()+10
local function draw(rate)
    now=now+.25
    driver:update(s,now,now,true,rate or 1)
    assert(driver.nextDue==math.huge,"native ring effects scheduled a Lua tick")
end
local function advance(mass,temp)
    s.surfaceC,s.snow,s.frost=temp,mass,mass
    s.melt=temp>0 and mass or 0
    A.advanceProfileEvents(s,0)
    draw()
end
s.kind,s.frost,s.surfaceC="clear",1,-12
draw()
assert(visible("I01Full") and not visible("I02") and not visible("S02") and visible("I03Full"))
s.kind,s.fall,s.icicle="snow",1,.99
advance(.44,-12)
assert(visible("S02Grow4") and visible("S03Grow3"))
advance(1,-12)
local snow=animation("S01")
assert(snow.playing and visible("RingLeft") and visible("RingRight"))
assert(visible("S02Full") and visible("S03Full") and visible("I03TipFull"))
assert(visible("I02Full") and visible("I05V01Intact"))
s.wind=.6
draw()
local drift=animation("RingW02")
local powder,starts=drift.texture.alpha,drift.plays
assert(drift.playing and powder>0 and powder<.5)
assert(drift.scripts.OnLoop and not drift.scripts.OnUpdate)
s.kind,s.wind="wind",1
draw()
-- The same gust retains its gain. The light shower samples 12/32, a full
-- wind samples 32/32, so their ratio is independent of the random draw.
local gain=drift.texture.alpha
assert(visible("RingW02") and gain<=1 and drift.plays==starts)
assert(math.abs(powder-gain*12/32)<.000001)
A.setProfileClassEnabled("snowdrift",false)
assert(not visible("RingW02") and visible("S02Full"))
A.setProfileClassEnabled("snowdrift",true)
draw()
A.setProfileClassEnabled("snow",false)
assert(not visible("RingW02") and not visible("S02Full"))
A.setProfileClassEnabled("snow",true)
draw()
assert(visible("RingW02") and visible("S02Full"))
s.kind,s.surfaceC="storm",9
draw()
assert(not visible("RingW02"),"warm storm lifted frozen powder")
s.kind,s.surfaceC="wind",-12
draw()
local snowRate,driftRate=snow.rate,drift.rate
assert(snowRate>0 and driftRate>0)
draw(0)
assert(not snow.playing and snow.texture.shown and not drift.playing)
draw(2)
assert(snow.playing and snow.rate==2*snowRate and drift.playing and drift.rate==2*driftRate)
s.icicle,s.icicleBreaks=.02,1
draw()
local tip=animation("I04Fall")
assert(tip.plays==1 and visible("I04Rest"))
tip.scripts.OnFinished()
s.kind,s.fall="clear",0
advance(1,-12)
assert(not visible("S01") and not visible("RingRight") and visible("S02Full"))
assert(not visible("RingW02") and not drift.playing)
local updates,writes=0,0
local old=A.countBenchmark
A.countBenchmark=function(name,n)
    if name=="Profile playback updates" then updates=updates+n end
    if name=="Profile texture assignments" then writes=writes+n end
end
for _=1,1200 do draw() end
A.countBenchmark=old
assert(writes==0 and updates==0 and tip.plays==1)
s.kind,s.thawFilm="indoors",.4
advance(.89,12)
local plate=animation("I05V01Motion")
assert(plate.plays==1 and visible("I05V01RestFull") and visible("RingR03") and visible("R04"))
assert(not visible("RingW02"))
plate.scripts.OnFinished()
advance(.38,12)
assert(visible("R05Thaw4") and visible("I05V01Rest2"))
s=A.restoreWeatherState(A.saveWeatherState(s),6257)
draw()
assert(visible("I05V01Rest2") and not visible("I05V01Motion"))
advance(.38,-12)
assert(visible("I05V01Rest2") and not visible("R04"))
advance(.86,-12)
assert(visible("I05V01Repair2"))
advance(1,-12)
assert(visible("I05V01Intact"))
advance(.72,12)
assert(plate.plays==1)
s.icicle=0
advance(0,12)
assert(visible("RingR03") and animation("RingR03").playing and not visible("S02") and not visible("I03"))
s.thawFilm=0
draw()
assert(driver:visibleRegionCount("minimap")==0)
driver:clear()
local p=A.newProfilePlayback()
for _,scale in ipairs({1,.75}) do
    assert(p:bind(parent,compass,profile,w*scale,h*scale,nil,3))
    local lip=p.classes.glaze[2]
    local spike=p.classes.icicle[1]
    assert(lip.texture.x==205*scale and lip.texture.y==-128*scale)
    assert(spike.texture.x==84*scale and spike.texture.y==-221.9*scale)
    for _,r in ipairs({lip,spike}) do
        assert(r.flight.texture.x==r.texture.x and r.flight.texture.y==r.texture.y)
    end
    local methods={}
    for _,t in ipairs(p.frame.textures) do
        for _,key in ipairs({"SetPoint","SetSize","GetRect","GetCenter","GetPoint","ClearAllPoints"}) do
            methods[#methods+1]={t,key,t[key]}
            t[key]=function() error("geometry during ring playback") end
        end
    end
    for _,id in ipairs({"glaze","icicle","snow","rainfilm","meltwater"}) do
        p:setClass(id,1,0,false)
        p:setClass(id,.45,1,true,true,false,.1,true)
    end
    assert(spike.flight.shown and lip.flight.shown)
    p:hide()
    for _,item in ipairs(methods) do item[1][item[2]]=item[3] end
end
assert(p:bind(parent,compass,profile,w,h,nil,1))
assert(not p.classes.snowdrift and p.classes.snowfall and p.classes.snow)
print("Minimap winter: fixed compass, two scales, native I04/I05, rebuild and dry, 1200 stable samples.")

-- Both profiles share one simulation. Exercise the slash-command path with
-- the Minimap bound next to the PlayerFrame and the two clocks paused separately.
C,A,groups=dofile("tests/player_winter_fixture.lua")(6257,true)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(90,30)
driver=A.profileRenderer
assert(driver:isBound("minimap") and driver:isBound("player"))
ring=nil
for _,g in ipairs(groups) do if g.texture.owner.parent==MinimapBackdrop then ring=g.texture.owner end end
assert(ring and visible("S02Full") and visible("I05V01Intact"))
snow=animation("S01")
C.command("speed 0")
assert(not snow.playing)
C.command("speed 100")
assert(snow.playing)
C.command("simulation 0")
C.command("weather clear")
C.command("temperature mild")
C.run(3,30)
assert(visible("S02Full") and visible("I05V01Intact") and not visible("I05V01Motion"))
C.command("simulation 100")
for _=1,600 do
    C.advance(1/30)
    if visible("I05V01Motion") then break end
end
assert(visible("I05V01Motion") and visible("I05V01RestFull"))
A.setProfileClassEnabled("iceplate",false)
C.run(.5,30)
assert(visible("I02") and not visible("I05V01Motion"))
C.run(25,30)
assert(visible("RingR03") and not visible("I05V01Motion"))
C.command("off")
assert(not driver:isBound("minimap") and not snow.playing)
