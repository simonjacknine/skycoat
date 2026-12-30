local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local parent,anchor,profile,w,h=A.resolveWeatherProfile("player")
local function run(seed,key)
    local p=A.newProfilePlayback(key)
    assert(p:bind(parent,anchor,profile,w,h,nil,2))
    local state={seed=seed}
    local function draw(amount)
        assert(not p:setClass("snowdrift",amount,0,false,false,true,nil,nil,nil,state))
    end
    draw(.36)
    local row=assert(p.classes.snowdrift[1])
    local g=row.repeatGroup
    assert(row.loop.gust and #row.phases==3 and g.scripts.OnLoop,"missing native storm selector")
    local loop=g.scripts.OnLoop
    if row.motion.leading then
        local initial=row.path
        assert(row.texture.alpha==0)
        loop(g)
        assert(row.path==initial and row.texture.alpha>0)
    end
    local path=row.path
    local observed=C.observeProfiles(A)
    for i=1,1200 do draw(i%2==0 and 1 or .36) end
    assert(observed.assignments==0 and row.path==path and g.plays==1,"weather opacity restarted a gust")
    local rate=g.rate
    A.setProfileFlightRate(0)
    loop(g)
    assert(row.path==path and observed.assignments==0,"paused gust advanced")
    A.setProfileFlightRate(2)
    assert(g.rate==rate*2 and g.plays==2,"resume should play the current loop")
    local seq={path}
    local seen={}
    for i=1,48 do
        local before=observed.assignments
        loop(g)
        assert(g.plays==2 and g.rate==row.motion.rate*2)
        if row.motion.rest then
            assert(row.texture.alpha==0 and row.path==seq[i] and observed.assignments==before)
        else
            assert(row.path~=seq[i] and observed.assignments==before+1,"gust repeated or failed to advance")
        end
        seq[i+1]=row.path
        seen[row.path]=true
    end
    for _,file in ipairs(row.phases) do assert(seen[file]) end
    assert(observed.assignments>0 and observed.assignments<48)
    local total=observed.assignments
    rate=g.rate/2
    p.frame:Hide()
    path=row.path
    loop(g)
    A.setProfileFlightRate(1)
    assert(row.path==path and observed.assignments==total and not g.playing,"hidden gust still active")
    p.frame:Show()
    p.frame.scripts.OnShow()
    assert(g.playing and g.rate==rate and row.path==path and observed.assignments==total)
    draw(0)
    loop(g)
    assert(not row.shown and not g.playing and observed.assignments==total)
    draw(.4)
    assert(row.shown and g.playing)
    p:bind(nil)
    path=row.path
    loop(g)
    assert(not row.shown and row.path==path and not g.scripts.OnLoop)
    assert(p:bind(parent,anchor,profile,w,h,nil,1))
    assert(not p.classes.snowdrift and p.classes.snowfall)
    p:bind(nil)
    observed.stop()
    A.setProfileFlightRate(1)
    return table.concat(seq,"|")
end
local seq=run(2026,"player")
assert(seq==run(2026,"player") and seq~=run(2027,"player") and seq~=run(2026,"other"))

local loop={columns=4,rows=8,frames=32,seconds=2,gust=true}
local layer={class="snowdrift",point="TOPLEFT",relativePoint="TOPLEFT",x=0,y=0,
    width=12,height=12,loop=loop,phases={"A","B","C"}}
assert(A.validWeatherLayer(layer))
loop.byAmount=true
assert(not A.validWeatherLayer(layer))
loop.byAmount,loop.once=nil,true
assert(not A.validWeatherLayer(layer))
loop.once,layer.class=nil,"snowfall"
assert(not A.validWeatherLayer(layer))
layer.class,layer.phases="snowdrift",{"A","B"}
assert(not A.validWeatherLayer(layer))

local files={}
local function strip(row)
    if not row then return end
    assert(row.loop.gust and not row.loop.once and not row.loop.byAmount and row.loop.frames==32)
    assert(#row.phases==3)
    for _,path in ipairs(row.phases) do
        assert(path:match("\\Gusts\\%w+W02[ABC]%.tga$"),path)
        if not files[path] then
            local file=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
            file:close()
            files[path]=true
        end
    end
end
local function check(key,id,layers)
    if key=="actionmenu" or key=="actionbags" then return assert(#layers==0) end
    local count=0
    for _,row in ipairs(layers) do
        if row.class=="snowdrift" then
            count=count+1
            assert(row.minEffect==2)
            strip(row.top or row)
            strip(row.left)
            strip(row.right)
        end
    end
    assert(count==(id:find("Typing") and 0 or 1),key.." "..id.." W02")
end
SkycoatWeatherProfiles={
    RegisterPaletteProvider=function(version,factory) assert(version==1 and type(factory)=="function") end,
    RegisterParticleClass=function() end,
    RegisterProfile=function(key,id,p) check(key,id,p.layers) end,
    RegisterActionBarPalette=function(id,rows) check("bar",id,rows) end,
}
local palette={}
for line in io.lines("Skycoat_Palettes/Skycoat_Palettes.toc") do
    local path=line:gsub("\\","/"):match("^%s*([%w_/%-]+%.lua)%s*$")
    if path then assert(loadfile("Skycoat_Palettes/"..path))("Skycoat_Palettes",palette) end
end
local count=0
for _ in pairs(files) do count=count+1 end
assert(count==51,count)
print("17 storm contours, 51 sheets, seeded native loops, no per-frame texture writes.")
