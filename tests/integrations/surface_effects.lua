-- Real palettes and host adapters with the same weather clock on every surface.
local matrix=dofile("tests/helpers/weather_visibility.lua")
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(3,true,true)
local driver=A.profileRenderer
local function on(key,id)
    assert(matrix.visible(A,key,id),key.." lost "..id)
end
local function off(key,id)
    local view=assert(driver:boundPlayback(key),key.." lost the entire binding")
    for _,row in ipairs(assert(view.classes[id],key.." lost its "..id.." layer")) do
        assert(not row.shown and not row.texture.shown,key.." retained "..id)
        local group=row.repeatGroup
        assert(not group or not (group.playing or group.paused),key.." retained a disabled FlipBook")
    end
end

-- Seed 3 opens the winter chapter. The player can suppress falling flakes
-- without changing the existing deposit, the shared model or the target.
C.command("demo")
C.run(12,30)
assert(A.runtime.mode=="demo" and A.runtime.sim.kind=="snow")
on("player","snowfall")
on("target","snowfall")
local player=driver:boundPlayback("player")
local target=driver:boundPlayback("target")
local loop=assert(target.classes.snowfall[1].repeatGroup)
local wind=assert(player.classes.wind[1].repeatGroup)
local starts,windStarts,mass=loop.starts,wind.starts,A.runtime.sim.snow
assert(not player.frame.mouse and not player.frame.wheel)
local calls=C.observeProfiles(A)
A.setSurfaceEffectEnabled("player","snowfall",false)
off("player","snowfall")
assert(A.runtime.sim.snow==mass)
C.run(.2,30)
on("player","snow")
on("target","snowfall")
assert(loop.playing and loop.starts==starts,"restarted the other surface")
assert(wind.playing and wind.starts==windStarts,"restarted an unrelated class on the player")
assert(driver:boundPlayback("player")==player and calls.resolutions==0)
calls.stop()

-- Global and local switches compose, including while both clocks are paused.
C.command("simulation 0")
C.command("speed 0")
C.run(.5,30)
local frozen=A.runtime.sim.snow
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
calls=C.observeProfiles(A)
A.setSurfaceEffectEnabled("target","ice",false)
off("target","ice")
on("target","snow")
on("player","ice")
A.setProfileClassEnabled("ice",false)
off("player","ice")
A.setProfileClassEnabled("ice",true)
C.advance(1/60)
on("player","ice")
off("target","ice")
A.resetSurfaceEffects("target")
C.advance(1/60)
on("target","ice")
assert(A.runtime.sim.snow==frozen and calls.resolutions==0)
calls.stop()
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.command("simulation 100")
C.command("speed 100")
C.run(.5,30)
off("player","snowfall")
on("target","snowfall")

-- Live precipitation, two surfaces under one master and a hidden target.
function GetZoneText() return "Elwynn Forest" end
C.weather={type=Enum.WeatherType.Rain,intensity=1}
C.command("live")
C.event("ZONE_CHANGED_NEW_AREA")
C.run(10,30)
on("minimap","rain")
on("minimapHeader","rain")
A.setSurfaceEffectEnabled("minimapHeader","rain",false)
off("minimapHeader","rain")
on("minimap","rain")
on("minimapHeader","rainfilm")
C.command("module minimap off")
C.run(.3,30)
assert(not driver:isBound("minimap") and not driver:isBound("minimapHeader"))
C.command("module minimap on")
C.run(.5,30)
off("minimapHeader","rain")
on("minimap","rain")
TargetFrame:SetShown(false)
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,30)
assert(not driver:isBound("target"))
A.setSurfaceEffectEnabled("target","rain",false)
TargetFrame:SetShown(true)
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,30)
off("target","rain")
on("target","rainfilm")
on("player","rain")

-- Reload with BBF now providing the same target ID on a mirrored frame.
C.event("PLAYER_LOGOUT")
local saved=SkycoatDB
assert(saved.surfaceEffects.target.rain==false and saved.surfaceEffects.player.snowfall==false)
C,A=dofile("tests/fixtures/bbf_fixture.lua")(true,{saved=saved,reload=true,
    beforeLoad=function(_,layout) layout("sheet") end})
driver=A.profileRenderer
C.command("test day rain heavy")
C.run(10,30)
assert(driver:boundIntegration("target")=="BetterBlizzFrames")
off("target","rain")
on("target","rainfilm")
on("player","rain")
A.resetSurfaceEffects("target")
C.advance(1/60)
on("target","rain")
assert(not A.surfaceEffectEnabled("player","snowfall"))

-- A new integration ID shares a preset but never another ID's preferences.
local left=C.native(UIParent,"Frame",220,200,240,40)
local right=C.native(UIParent,"Frame",520,200,240,40)
local function register()
    return assert(SkycoatWeatherProfiles.RegisterIntegration("TwinPanels",{
        apiVersion=1,kind="generic",resolveSurfaces=function()
            return {
                {id="leftPanel",preset="rect_3slice_rounded",getFrame=function() return left end},
                {id="rightPanel",preset="rect_3slice_rounded",getFrame=function() return right end},
            }
        end,
    }))
end
local remove=register()
C.run(.5,30)
on("leftPanel","rain")
on("rightPanel","rain")
A.setSurfaceEffectEnabled("leftPanel","rain",false)
off("leftPanel","rain")
on("rightPanel","rain")
remove()
C.run(.5,30)
assert(not driver:isBound("leftPanel") and not driver:isBound("rightPanel"))
remove=register()
C.run(.5,30)
off("leftPanel","rain")
on("rightPanel","rain")
A.setSurfaceEffectEnabled("leftPanel","rain",true)
C.advance(1/60)
on("leftPanel","rain")
assert(not SkycoatDB.surfaceEffects.leftPanel,"enabling the last effect left an empty override")
remove()
print("Per-surface effects survive paused clocks, combat, reload and changes of frame owner.")
