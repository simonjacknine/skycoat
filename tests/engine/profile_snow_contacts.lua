local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)

local function draw(v,s,amount,thaw)
    local moving,lo,hi=v:setClass("snow",amount,0,thaw,false,false,.1,false,nil,s)
    assert(not moving and (amount==0 or lo<amount and amount<=hi))
    return lo,hi
end

local function deposit(seed)
    local state=A.newWeatherState(seed)
    A.advanceWeather(state,0,"snow",3,1,.1,false,-12)
    return state
end

for _,key in ipairs({"player","target"}) do
    local host,anchor,profile,w,h=A.resolveWeatherProfile(key)
    local v,s=A.newProfilePlayback(),deposit(6257)
    local function bind(tier)
        assert(v:bind(host,anchor,profile,w,h,nil,tier))
    end
    bind(3)
    local player=key=="player"
    local lo,hi=draw(v,s,.46,false)
    local cover=v.activeCover
    local pocket,lip=v.staticSnow[1],v.staticSnow[2]
    assert(cover==v.snowCovers[1] and #v.staticSnow==2)
    assert(lo==(player and 3/7 or 4/9) and hi==.5)
    local function noWrite() error("geometry or texture changed on a pure direction reversal") end
    local originals={}
    for _,row in ipairs({cover,pocket,lip}) do
        local t=row.texture
        originals[t]={t.SetPoint,t.SetTexture,t.ClearAllPoints,t.SetSize}
        t.SetPoint,t.SetTexture,t.ClearAllPoints,t.SetSize=noWrite,noWrite,noWrite,noWrite
    end
    for i=1,20 do
        local l,u=draw(v,s,.46,i%2==1)
        assert(l==lo and u==hi)
    end
    for t,old in pairs(originals) do t.SetPoint,t.SetTexture,t.ClearAllPoints,t.SetSize=unpack(old) end
    draw(v,s,.43,true)
    assert(cover.path==(player and cover.phases[6] or cover.thaw[4]))
    assert(pocket.path==pocket.phases[player and 4 or 3] and lip.path==lip.phases[3])
    draw(v,s,.38,true)
    assert(cover.path==cover.thaw[player and 5 or 4] and pocket.path==pocket.thaw[player and 3 or 2])
    assert(lip.path==lip.phases[3],"an unrelated stage change must not release the inner lip")
    local paths={cover.path,pocket.path,lip.path}
    draw(v,s,.38,false)
    v:bind(nil)
    bind(2)
    draw(v,s,.38,false)
    bind(3)
    draw(v,s,.38,false)
    assert(v.activeCover.path==paths[1] and v.staticSnow[1].path==paths[2] and v.staticSnow[2].path==paths[3])
    draw(v,s,.24,true)
    assert(v.staticSnow[2].path==v.staticSnow[2].thaw[2])
    draw(v,s,.24,false)
    assert(v.staticSnow[2].path==v.staticSnow[2].thaw[2])
    draw(v,s,0,false)
    draw(v,s,.24,false)
    assert(v.staticSnow[2].path==v.staticSnow[2].phases[2])

    -- S04 is cut from a mature growth stage. A refrozen R05 pose lacks
    -- a matching fragment. A later rebind must not invent that release.
    local oldMode=A.runtime.mode
    A.runtime.mode="test"
    draw(v,s,.79,true)
    local wet=v.activeCover.path
    draw(v,s,.79,false)
    assert(v.activeCover.path==wet)
    local function gust(start)
        v:setClass("snow",.79,0,false,start,false,.1,true,.79,s)
        assert(v.activeCover.path==wet and not v.activeCover.flight.shown)
    end
    gust(true)
    v:bind(nil)
    bind(3)
    gust(false)
    A.runtime.mode=oldMode
    v:bind(nil)
end

-- Exercise the real lower/upper interval cache on a shared class with
-- different cover and pocket counts. Motion can be paused independently.
C.command("effect immersive")
C.command("test night snow heavy")
C.run(.5,60)
local driver=A.profileRenderer
assert(driver:isBound("player") and driver:isBound("target"))
local panels={}
for _,g in ipairs(groups) do
    local panel=g.texture.owner
    if panel.parent==PlayerFrame.PlayerFrameContainer then panels.player=panel end
    if panel.parent==TargetFrame.TargetFrameContainer then panels.target=panel end
end
local function shown(key,name)
    for _,tex in ipairs(panels[key].textures) do
        if tex.shown and tex.path:find(name,1,true) then return true end
    end
end
local now=GetTime()+10
local function sample(s,mass,warm)
    -- This synthetic sample bypasses advanceWeather. Do not retain the
    -- growth flag from deposit() when simulating a warm, receding bank.
    s.snowGrowing=nil
    s.snow,s.melt,s.surfaceC=mass,warm and .7 or 0,warm and 12 or -12
    now=now+.25
    driver:update(s,now,now,true,0)
end
local world=deposit(6257)
sample(world,.46,false)
sample(world,.46,true)
assert(shown("player","S03Grow4") and shown("target","S03Grow3"))
sample(world,.43,true)
assert(shown("player","S02V01Grow06") and shown("target","R05Thaw4"))
sample(world,.38,true)
sample(world,.38,false)
assert(shown("player","S02V01R05Thaw05") and shown("target","R05Thaw4"))
assert(shown("player","S03Thaw3") and shown("target","S03Thaw2"))
assert(shown("player","PlayerLipGrow3") and shown("target","TargetLipGrow3"))
world.coverSeed=deposit(6258).coverSeed
sample(world,.38,false)
assert(shown("target","TargetLipGrow3V02"))

-- A paused gust still samples the held R05 contour, without substituting a
-- growth-stage fragment. The same choice must survive the next layout bind.
local refrozen=deposit(6257)
sample(refrozen,.94,false)
sample(refrozen,.79,true)
sample(refrozen,.79,false)
refrozen.snowlipStage,refrozen.kind,refrozen.wind="armed","wind",.8
A.advanceProfileEvents(refrozen,0)
assert(refrozen.snowlipStage=="broken")
sample(refrozen,.79,false)
assert(shown("player","S02V01R05Thaw10") and shown("target","R05Thaw8"))
sample(world,.38,false)
sample(world,.26,true)
sample(world,.26,false)
assert(shown("target","TargetLipThaw2V02"))
-- The same seed in another live/preview state owns a separate deposit.
sample(deposit(6258),.26,false)
assert(shown("target","TargetLipGrow2V02"))

-- A sparse override selects art, never a new texture, clock, or random draw.
local host,anchor,profile,w,h=A.resolveWeatherProfile("target")
local v,s1,s2=A.newProfilePlayback(),deposit(6257),deposit(6258)
local function series(id)
    local paths={}
    for i=1,6 do paths[i]="Media\\"..id..i..".tga" end
    return paths
end
local layer
for _,entry in ipairs(profile.immersive) do if entry.class=="snow" then layer=entry end end
local bank={phases=series("Contact"),thaw=series("ContactWet")}
layer.byCover={[1]={phases=bank.phases,thaw={bank.thaw[1]}},[2]=bank}
assert(v:bind(host,anchor,profile,w,h,nil,3))
local lip=v.staticSnow[2]
draw(v,s1,.46,false)
assert(lip.path==layer.phases[3],"invalid override must fall back to the complete base pair")
draw(v,s2,.46,true)
assert(v.activeCover==v.snowCovers[2] and lip.path==bank.thaw[3])
draw(v,s2,.46,false)
assert(lip.path==bank.thaw[3])
draw(v,s1,.46,true)
assert(lip.path==layer.thaw[3] and layer.phases~=bank.phases)
print("Snow rows retain their own contact stage on thaw and refreeze, including sparse motif overrides.")
