local loadWinter=dofile("tests/player_winter_fixture.lua")
local C,A,groups=loadWinter(6257)
local parent,anchor,profile,w,h=A.resolveWeatherProfile("player")
assert(profile.width==198 and profile.height==71 and #profile.variants==3)
local checked={}
local function verify(path)
    if checked[path] then return end
    local f=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
    local header={f:read(18):byte(1,18)}
    local width,height=header[13]+256*header[14],header[15]+256*header[16]
    assert(header[3]==2 and header[17]==32 and header[18]==40 and f:seek("end")==18+4*width*height,path)
    f:close()
    checked[path]=true
end
local seen={}
for seed=1,100 do
    local variant=A.profileVariant(profile,"player",seed)
    assert(variant==A.profileVariant(profile,"player",seed))
    seen[variant]=true
end
for i,family in ipairs(profile.variants) do
    local tip=family[1]
    assert(seen[i] and #family==2 and tip.class=="icicle" and #tip.phases==10)
    assert(family[2].class=="ice" and family[2].glass)
    for _,path in ipairs(family[2].phases) do verify(path) end
    for _,path in ipairs(family[2].thaw) do verify(path) end
    local split=assert(A.profileFracture(tip))
    assert(split.flipbook.frames==16 and split.intact==tip.phases[10])
    verify(split.texture)
    verify(split.rest)
    for _,path in ipairs(tip.phases) do verify(path) end
    for _,path in ipairs(tip.thaw) do verify(path) end
end
-- Replacing winter sheets must preserve their stacking relative to other
-- materials, including during simultaneous snow, thaw and precipitation.
local film,gust
for i,row in ipairs(profile.layers) do
    if row.class=="rainfilm" and not row.loop then
        assert(not film and row.phases[1]:find("Rain\\PlayerR03",1,true))
        film=i
    elseif row.class=="snowdrift" then
        assert(not gust and #row.phases==3)
        for _,path in ipairs(row.phases) do assert(path:find("Gusts\\PlayerW02",1,true)) end
        gust=i
    end
end
assert(film and profile.layers[film-1].snowCover and profile.layers[film+1].class=="glaze")
assert(gust and profile.layers[gust-1].class=="snowfall" and profile.layers[gust+1].class=="meltwater")

local byClass={}
for _,layer in ipairs(profile.layers) do
    if not layer.snowCover then
        byClass[layer.class]=layer
        for _,path in ipairs(layer.phases) do verify(path) end
        for _,path in ipairs(layer.thaw or {}) do verify(path) end
    end
end
local count=0
for _ in pairs(checked) do count=count+1 end
local sand=8+8+4+6 -- Dry and damp banks, four wind sheets and six independent spills.
assert(count==82+3*23+14+11+11+8+sand+1,count) -- Winter, shared weather, rim flows, drip, guided tracks, H02.
assert(byClass.fog.loop.frames==128)
assert(byClass.rain.loop and byClass.storm.loop and byClass.runoff.loop)
local driver=A.profileRenderer
assert(driver:isBound("player") or driver:bind("player",true))
local canvas=groups[1].texture.owner
assert(not canvas.mouse and not canvas.wheel)
local function visible(key)
    local path=key=="PlayerW02" and "Gusts/"..key or "Winter/"..key
    for _,t in ipairs(canvas.textures) do
        if t.shown and t.path and t.path:find(path,1,true) then return t end
    end
end
local function animation(key)
    local tex=assert(visible(key),key)
    for _,g in ipairs(groups) do if g.texture==tex then return g end end
    error("No native animation for "..key)
end
local state=A.newWeatherState(6257)
local now=GetTime()+10
local function draw(rate)
    now=now+1.01
    driver:update(state,now,now,true,rate or 1)
    assert(driver.nextDue==math.huge,"native animation scheduled a Lua tick")
end
local function forbid() error("geometry was changed during playback") end
for _,t in ipairs(canvas.textures) do
    t.SetPoint,t.SetSize,t.ClearAllPoints=forbid,forbid,forbid
end
state.kind,state.surfaceC,state.frost="clear",-12,.08
draw()
assert(visible("I01Grow1") and not visible("I03") and not visible("PlayerW02"))
state.frost=1
draw()
assert(visible("I01Full") and visible("I03Full") and not visible("S02") and not visible("I02"))
state.kind,state.snow,state.fall,state.icicle="snow",1,1,.99
draw(0)
local snow=animation("S01")
assert(snow.looping=="REPEAT" and snow.FlipBook.frames==64 and not snow.playing)
assert(snow.FlipBook.columns==4 and snow.FlipBook.rows==16 and snow.FlipBook.duration==2.4)
assert(snow.texture.uv[2]==.25 and snow.texture.uv[4]==1/16,"paused startup must show only one cell")
assert(visible("I03Full") and visible("I03TipFull") and visible("S03Full"))
draw(2)
assert(snow.playing and snow.rate==2 and snow.texture.uv[2]==1)
draw(0)
assert(not snow.playing)
draw(.5)
assert(snow.playing and snow.rate==.5)
canvas:Hide()
assert(not snow.playing)
draw(2)
assert(not snow.playing,"hidden animation resumed on speed change")
canvas:Show()
canvas.scripts.OnShow()
assert(snow.playing and snow.rate==2)
A.setProfileClassEnabled("snowfall",false)
assert(not snow.playing and not snow.texture.shown)
A.setProfileClassEnabled("snowfall",true)
draw()
assert(snow.playing)
-- Fixed material and precipitation, independent of the motion clock.
local old,assignments,updates=A.countBenchmark,0,0
A.countBenchmark=function(name,n)
    if name=="Profile texture assignments" then assignments=assignments+n end
    if name=="Profile playback updates" then updates=updates+n end
end
local plays=snow.plays
for _,hz in ipairs({1,60}) do
    A.setProfileCadenceHz("fast",hz)
    for _=1,600 do draw() end
end
A.countBenchmark=old
assert(assignments==0 and updates==0 and plays==snow.plays)
state.icicle,state.icicleBreaks=.02,1
draw()
local release=animation("I04Fall")
local rest=assert(visible("I04Rest"))
assert(rest.x==release.texture.x and rest.y==release.texture.y and release.plays==1)
draw()
assert(release.plays==1)
release.scripts.OnFinished()
assert(visible("I04Rest") and not visible("I04Fall"))
state.icicle=.21
draw()
assert(visible("I03TipGrow3") and not visible("I04Rest"))
state.kind,state.wind,state.fall="wind",.9,0
draw()
local gust=animation("PlayerW02")
assert(gust.playing and not snow.playing and not visible("S01"))
state.kind,state.surfaceC,state.melt,state.snow,state.frost="indoors",12,.8,.42,.6
draw()
local drops=animation("R04")
assert(drops.playing and not gust.playing and visible("S03Thaw3") and visible("I03Thaw6"))
state=A.restoreWeatherState(A.saveWeatherState(state),state.seed)
draw()
assert(not visible("I04Fall") and visible("S03Thaw3"))
driver:clear()
assert(not drops.playing and not drops.texture.shown)
-- Geometry, repeat groups, speed and ownership on reuse at two scales.
local p=A.newProfilePlayback()
for _,scale in ipairs({1,.75}) do
    assert(p:bind(parent,anchor,profile,w*scale,h*scale,nil,3,3))
    local hanging=p.classes.icicle[1]
    assert(hanging.texture.x==179*scale and hanging.flight.texture.h==64*scale)
    local moving=p:setClass("snowfall",1,0,false,false,true,.1)
    local row=p.classes.snowfall[1]
    assert(not moving and row.texture.x==-13*scale and row.texture.w==224*scale)
    assert(row.texture.y==28*scale and row.texture.h==40*scale)
    assert(row.repeatGroup.playing and row.book.frames==64 and math.abs(row.book.duration-2.4*scale)<1e-8)
    assert(#p.classes.snowfall==2 and p.classes.snowfall[2].phases[1]:find("PlayerFlakes"),
        "one native animation outside and one inside")
end
assert(p:bind(parent,anchor,profile,w,h,nil,1,1))
assert(not p.classes.icicle and not p.classes.snowdrift)
local layer=byClass.snowfall
local simple={width=w,height=h,layers={layer}}
assert(p:bind(parent,anchor,simple,w,h))
p:setClass("snowfall",1,0,false,false,true,.1)
local group=p.pool[1].repeatGroup
assert(group.playing and p.pool[1].texture.r==1,"tint leaked from a pooled cover")
assert(p:bind(parent,anchor,{width=w,height=h,layers={byClass.ice}},w,h))
assert(not group.playing and p.pool[1].texture.uv[2]==1)
p:setClass("ice",1,0,false,false,false,.1)
assert(not group.playing,"a pooled normal texture started a stale atlas")
for _,bad in ipairs({{frames=9,rows=2,columns=4,seconds=1},{frames=4,rows=2,columns=2,seconds=0}}) do
    local invalid={}
    for k,v in pairs(layer) do invalid[k]=v end
    invalid.loop=bad
    assert(not p:bind(parent,anchor,{width=w,height=h,layers={invalid}},w,h))
end
print("Player winter: 1200 stable samples, zero playback updates, texture swaps or native restarts.")

-- Start the actual slash-command pipeline in a fresh client. Pause material
-- time independently of animation and reach I04 from cold precipitation.
C,A,groups=loadWinter(6257)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(3,60)
canvas=groups[1].texture.owner
snow=animation("S01")
C.command("simulation 0")
local s=A.runtime.sim
local mass,load=s.snow,s.icicle
C.run(3,60)
assert(s.snow==mass and s.icicle==load and snow.playing)
C.command("speed 0")
assert(not snow.playing and snow.texture.shown)
C.command("speed 200")
assert(snow.playing and snow.rate==2)
C.command("motion reduced")
assert(not snow.playing)
C.command("motion normal")
C.command("simulation 100")
for _=1,2400 do
    C.advance(1/60)
    if visible("I04Fall") then break end
end
assert(visible("I04Fall") and visible("I04Rest") and s.icicleBreaks==1)
assert(animation("PlayerW02").playing and visible("PlayerW02").alpha<.5,"cold heavy snowfall should lift loose powder")
C.command("off")
assert(not snow.playing and not snow.texture.shown and not visible("I04Fall"))
