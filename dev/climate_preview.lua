-- A fixed HUD and three mock locations in the native client API. All temperatures,
-- material and texture draws are computed by the installable addon's live driver.
local zones = {
    [1426] = {mapID=1426, name="Dun Morogh", mapType=3, parentMapID=1415},
    [1455] = {mapID=1455, name="Eisenschmiede", mapType=3, parentMapID=1415},
    [1452] = {mapID=1452, name="Winterquell", mapType=3, parentMapID=1414},
    [1415] = {mapID=1415, name="Östliche Königreiche", mapType=2, parentMapID=947},
    [1414] = {mapID=1414, name="Kalimdor", mapType=2, parentMapID=947},
    [947] = {mapID=947, name="Azeroth", mapType=1, parentMapID=0},
}
local current = 1426
C_Map = {
    GetBestMapForUnit = function(unit) assert(unit=="player"); return current end,
    GetMapInfo = function(id) return zones[id] end,
}
function GetRealZoneText() return zones[current].name end
GetZoneText = GetRealZoneText
function GetSubZoneText() return "" end
function IsInInstance() return false,"none" end
function GetInstanceInfo()
    return current==1452 and "Kalimdor" or "Östliche Königreiche","none",0,"",0,0,false,current==1452 and 1 or 0
end

local P = dofile("dev/preview_scene.lua")
local C, R = P.C, P.A.runtime
local world = R.real
Enum.UIMapType = {Cosmic=0, World=1, Continent=2, Zone=3, Dungeon=4, Micro=5, Orphan=6}
C.hour, C.minute, C.day = 12, 0, true
C.event("PLAYER_ENTERING_WORLD")
-- The geometry exposes the metal below the first action button. Use only its
-- layout, never the /skycoat kanten scenario or a manual input override.
P.layout(0,"contour")
C.command("effekt stark")

local initialBasin
local function measuredEpisode(weather,kind,seconds)
    -- Both episodes use independently measured client strengths. No deposit is
    -- written directly into the world model or attached to the preview art.
    for level,word in ipairs({"leicht","mittel","stark"}) do
        C.weather = {type=weather, intensity=20*level}
        C.event("WEATHER_CHANGED")
        C.command("messen "..word)
    end
    assert(R.mode=="live" and R.live.kind==kind and R.live.level==3 and R.live.thermal<0)
    C.run(seconds,20)
end

function P.prepare(snowSeconds,rainSeconds,clearSeconds)
    measuredEpisode(Enum.WeatherType.Snow,"snow",snowSeconds)
    measuredEpisode(Enum.WeatherType.Rain,"rain",rainSeconds)
    C.weather = {type=Enum.WeatherType.Clear, intensity=0}
    C.event("WEATHER_CHANGED")
    C.run(clearSeconds,20)
    assert(R.real==world and world.fall==0 and world.rain==0 and R.live.kind=="clear")
    local c = world.runoff.actionbar[1]
    assert(c.footSnow>.05 and c.glaze>.05,"The filmed outlet must carry both snow and glazed rain")
    initialBasin = c.footSnow+c.glaze+c.pool
end

function P.travel(id)
    local corner = R.real.runoff.actionbar[1]
    local pool, glaze, toe = corner.pool, corner.glaze, corner.footSnow
    local metal, glow, steam = world.surfaceC, world.glow, world.steam
    current = id
    C.event(id==1455 and "ZONE_CHANGED_INDOORS" or "ZONE_CHANGED_NEW_AREA")
    assert(R.mode=="live" and R.live.place==zones[current].name and R.live.kind=="clear")
    assert(R.real==world and R.real.runoff.actionbar[1]==corner)
    assert(corner.pool==pool and corner.glaze==glaze and corner.footSnow==toe,
        "The existing deposit must survive the map event")
    assert(world.surfaceC==metal and world.glow==glow and world.steam==steam,
        "Heat and vapor already in the frame persist across the map event")
end

function P.readout()
    local l, s = R.live, R.real
    local c = s.runoff.actionbar[1]
    assert(R.mode=="live" and s==world and l.place==zones[current].name)
    assert(l.kind=="clear" and l.minute==720 and l.day)
    assert(type(l.thermal)=="number" and type(s.surfaceC)=="number")
    return {map=current, place=l.place, air=l.thermal, metal=s.surfaceC,
        weather=P.A.weatherNames[l.kind], minute=l.minute,
        crust=c.footSnow, glaze=c.glaze, pool=c.pool, rim=c.bank, rimIce=c.headIce,
        retained=(c.footSnow+c.glaze+c.pool)/initialBasin,
        glow=s.glow or 0, steam=s.steam or 0, headSteam=c.headSteam or 0, footSteam=c.footSteam or 0,
        frost=s.frost, snow=s.snow, ice=s.ice, wet=s.wet}
end

return P
