local C=dofile("tests/client.lua")
local groups=dofile("tests/fixtures/native_flight_fixture.lua")()
SkycoatDB={effectSetupComplete=true}
local A=C.load()
local driver=A.profileRenderer
local host=C.native(UIParent,"Frame",0,0,198,71)
local layout="UI-HUD-UnitFrame-Player-PortraitOn"
SkycoatWeatherProfiles.RegisterTarget("player",function() return layout,host,host,198,71 end)
dofile("tests/addons/Skycoat_FractureTest/Palette.lua")
local _,_,profile=A.resolveWeatherProfile("player")
assert(driver:bind("player",true))
local canvas=groups[1].texture.owner
local stamp=1
local function draw(s)
    stamp=stamp+.25
    driver:update(s,stamp,stamp,true,1)
end
local function exercise(index,id,kind)
    local layer=profile.layers[index]
    local flight=groups[index]
    local s=A.newWeatherState(1729)
    s.episode,s.kind,s.cold,s.snow,s.frost=1,"snow",1,1,1
    A.advanceProfileEvents(s,.1)
    assert(s[layer.class.."Stage"]=="armed")
    draw(s)
    local attached
    for _,t in ipairs(canvas.textures) do
        if t.path==id.."Cracked" then attached=t end
    end
    assert(attached and attached.shown)
    s.kind=kind
    if kind=="clear" then s.surfaceC=4 else s.wind=.8 end
    -- A weather change and its first release can reach the same model sample.
    s.episode=2
    local restore={}
    for _,region in ipairs({host,canvas,attached,flight.texture}) do
        for _,name in ipairs({"GetRect","GetCenter","GetSize","GetPoint","GetEffectiveScale",
            "SetPoint","ClearAllPoints","SetSize","CreateTexture"}) do
            local method=region[name]
            region[name]=function() error("geometry or allocation during fracture: "..name) end
            restore[#restore+1]=function() region[name]=method end
        end
    end
    A.advanceProfileEvents(s,.1)
    draw(s)
    local count=flight.plays
    assert(count==1 and attached.path==id.."Rest" and attached.shown)
    assert(flight.texture.shown and flight.texture.path==id.."Fragment")
    assert(flight.texture.x==attached.x and flight.texture.y==attached.y)
    assert(flight.Translation.x==layer.fracture.x and flight.Translation.y==layer.fracture.y)
    assert(driver.nextDue==math.huge)
    for _=1,8 do A.advanceProfileEvents(s,.1); draw(s) end
    assert(flight.plays==count)
    s.frost,s.snow=.3,.3
    draw(s)
    assert(attached.path==id.."Rest")
    flight.scripts.OnFinished()
    assert(not flight.texture.shown and attached.path==id.."Small")
    for _,reset in ipairs(restore) do reset() end
    local restored=A.restoreWeatherState(A.saveWeatherState(s),173)
    driver:unbind("player")
    assert(driver:bind("player",true))
    draw(restored)
    assert(flight.plays==count and attached.path==id.."Small")
    restored.episode=3
    draw(restored)
    assert(flight.plays==count)
    restored.snow,restored.frost=0,0
    A.advanceProfileEvents(restored,.1)
    draw(restored)
    assert(not attached.shown)
    restored.kind,restored.surfaceC,restored.wind="snow",-8,0
    restored.snow,restored.frost=1,1
    A.advanceProfileEvents(restored,.1)
    draw(restored)
    assert(attached.path==id.."Cracked")
    restored.kind,restored.surfaceC,restored.wind=kind,4,.8
    A.advanceProfileEvents(restored,.1)
    draw(restored)
    assert(flight.plays==count+1)
    A.setProfileClassEnabled(layer.class,false)
    assert(not flight.texture.shown and not attached.shown)
    A.setProfileClassEnabled(layer.class,true)
    draw(restored)
    assert(flight.plays==count+1)
end
exercise(2,"I05","clear")
exercise(3,"S04","wind")

local split=profile.layers[2].fracture
local layer=profile.layers[2]
assert(A.profileFracture(layer)==split)
for _,field in ipairs({"intact","texture","rest","after","seconds","fadeSeconds"}) do
    local saved=split[field]
    split[field]=nil
    assert(not A.profileFracture(layer),field)
    split[field]=saved
end
C.command("fractures off")
assert(SkycoatDB.fractures==false)
local s=A.newWeatherState(17)
s.episode,s.kind,s.surfaceC,s.frost=4,"clear",-10,1
A.advanceProfileEvents(s,.1)
draw(s)
local flight=groups[2]
local count=flight.plays
s.surfaceC=8
A.advanceProfileEvents(s,.1)
draw(s)
assert(flight.plays==count and not flight.texture.shown)
C.command("fractures on")
draw(s)
assert(flight.plays==count)
print("Authored ice plates and snow lips split once, retain their edge, decay, restore and rebuild.")

-- Invalid split data keeps the ordinary palette; a forbidden XP trajectory
-- likewise disables only the flight when the underlying deposit fits.
local playback=A.newProfilePlayback()
local function fresh()
    return {class="iceplate",point="CENTER",relativePoint="CENTER",x=0,y=0,
        width=10,height=6,phases=layer.phases,fracture=split}
end
for _,reason in ipairs({"missing fragment","crosses seam"}) do
    local deposit=fresh()
    if reason=="missing fragment" then deposit.fracture={} end
    local before=#groups
    assert(playback:bind(host,host,{width=20,height=20,layers={deposit}},20,20,"LEFT"))
    playback:setClass("iceplate",1,0,false)
    playback:setClass("iceplate",.15,1,true,true)
    assert(#groups==before and playback.pool[1].path==deposit.phases[1])
end

-- The I04 declaration uses the same path as I05 and S04. An artist's
-- split is eligible only when its intact or cracked source was on screen.
local zap=profile.layers[1]
local p=A.newProfilePlayback()
assert(p:bind(host,host,{width=198,height=71,layers={zap}},148.5,53.25))
local g=groups[#groups]
p:setClass("icicle",.05,0,false)
p:setClass("icicle",.02,1,false,true,false,nil,true)
assert(g.plays==0)
p:setClass("icicle",1,2,false)
p:setClass("icicle",0,3,false,true,false,nil,true)
assert(g.plays==1 and p.pool[1].path==zap.fracture.rest and p.pool[1].shown)
assert(g.Translation.y==zap.fracture.y*.75)
g.scripts.OnFinished()
assert(not g.texture.shown and not p.pool[1].shown)

-- A paused shard has no completion callback. Retire its attached rest both
-- when the mass reaches zero during the pause and when pausing just after.
for _,pauseFirst in ipairs({true,false}) do
    p:setClass("icicle",1,4,false)
    if pauseFirst then
        p:setClass("icicle",.04,5,true,true,false,nil,true)
        A.setProfileFlightRate(0)
        assert(p.pool[1].shown and g.texture.shown)
        p:setClass("icicle",0,6,true)
    else
        p:setClass("icicle",0,5,true,true,false,nil,true)
        A.setProfileFlightRate(0)
    end
    assert(not p.pool[1].shown and not g.texture.shown and not p.pool[1].holding)
    A.setProfileFlightRate(1)
end

-- A client-rejected shard must not switch the surviving row to the broken palette.
local fallback=A.newProfilePlayback()
assert(fallback:bind(host,host,{width=198,height=71,layers={zap}},198,71))
local rejected=groups[#groups]
rejected.texture.SetTexture=function() return false end
fallback:setClass("icicle",1,4,false)
fallback:setClass("icicle",1,5,false,true,false,nil,true)
assert(not rejected.texture.shown and fallback.pool[1].path==zap.fracture.cracked)

-- Drive the installed palette through slash commands and the actual simulation.
C.command("test night snow heavy")
C.command("temperature cold")
C.run(120,30)
local world=A.runtime.sim
assert(world.snowlipStage=="armed" and world.iceplateStage=="armed")
local plateBefore,lipBefore=groups[2].plays,groups[3].plays
C.command("weather wind")
C.run(4,30)
assert(world.snowlipStage=="broken" and groups[3].plays==lipBefore+1)
C.command("weather clear")
C.command("temperature mild")
C.run(10,30)
assert(world.iceplateStage=="broken" and groups[2].plays==plateBefore+1)
