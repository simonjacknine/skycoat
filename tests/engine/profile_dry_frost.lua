-- The live client reports clear weather even on a sub-zero Dun Morogh map.
local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local place={name="Dun Morogh",mapID=1426,mapType=3,parentMapID=1415}
Enum.UIMapType={Zone=3}
C_Map={
    GetBestMapForUnit=function() return place.mapID end,
    GetMapInfo=function(id) if id==place.mapID then return place end end,
}
function GetRealZoneText() return place.name end
GetZoneText=GetRealZoneText
function GetSubZoneText() return "Coldridge Valley" end
C.hour,C.minute,C.day=3,20,false
C.event("ZONE_CHANGED_NEW_AREA")
C.command("simulation 200")
local s=A.runtime.real
local function countVisible(suffix)
    local n=0
    for _,panel in ipairs(C.frames) do
        for _,t in ipairs(panel.textures or {}) do
            if t.shown and t.path and t.path:sub(-#suffix)==suffix then n=n+1 end
        end
    end
    return n
end
local function waitFor(test,seconds)
    for i=1,20*seconds do
        C.advance(.05)
        if test() then return i/20 end
    end
    error("timed out waiting for the dry frost cycle")
end
local function dry()
    assert(s.kind=="clear" and s.surfaceC<0 and s.snow==0 and s.fall==0 and s.rain==0)
    assert(s.wet==0 and s.ice==0 and s.melt==0 and s.thawFilm==0 and not s.iceplateStage)
end
-- The first three budgeted layout resolutions may all be hidden bars.
-- Bind the reference before advancing the weather clock.
A.profileRenderer:bind("player",true)
assert(A.profileRenderer:isBound("player") and A.profileRenderer:hasSubscribers() and A.profileRenderer:visibleRegionCount()==0,
    "Dun Morogh should start with bare frames")
C.run(10)
dry()
assert((s.iceWindSerial or 0)>0 and countVisible("IceWind/Ring")==1,"missing live dry-cold breeze")
for _,g in ipairs(groups) do
    if g.texture.path=="IceWind/Ring" then
        assert(g.looping=="NONE" and g.rate==1,"simulation speed changed the wind animation")
        g.scripts.OnFinished()
    end
end
assert(countVisible("IceWind/Ring")==0)
assert(s.frost>0 and s.icicle>0 and s.icicle<1,"clear Dun Morogh never grew a pendant from rime")
assert(countVisible("/I03TipGrow"..math.ceil(s.icicle*10))==3,"missing player, target or ring tip")
local full=10+waitFor(function() return s.icicle==1 end,35)
dry()
assert(s.icicleBreaks==0 and countVisible("/I03TipFull")==3)
local saved=A.saveWeatherState(s)
local hold=assert(s.icicleHold)
C.command("simulation 0")
local auras=TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras
auras:SetSize(87,18)
C.run(.25,30)
assert(countVisible("/I03CompactFull")==1 and countVisible("/I03Full")==2)
assert(countVisible("/I03TipFull")==2,"only the occupied target must drop its long tip")
assert(A.profileRenderer.nextDue==math.huge,"the compact pose requested continuous updates")
auras:SetSize(1,1)
C.run(.25,30)
assert(countVisible("/I03CompactFull")==0 and countVisible("/I03Full")==3)
assert(countVisible("/I03TipFull")==3,"clearing the aura row should resume the held pose")
C.run(12)
assert(s.icicle==1 and s.icicleHold==hold and s.icicleBreaks==0)
C.command("simulation 200")
local delay=waitFor(function() return s.icicleBreaks==1 end,12)
assert(delay>=2 and delay<=10,"the pendant must visibly hang at full length before falling")
dry()
assert(countVisible("/I03Full")==3 and countVisible("/HeaderI03Full")==1)
assert(countVisible("/I04Rest")==3 and countVisible("/I04Fall")==3)
assert(A.profileRenderer.nextDue==math.huge,"native falls started a Lua animation loop")
for _,g in ipairs(groups) do
    if g.texture.shown and g.texture.path:find("/I04Fall",1,true) then
        assert(g.playing and g.plays==1 and g.rate==1,"simulation speed changed the flight")
        g.scripts.OnFinished()
    end
end
assert(countVisible("/I04Fall")==0)
waitFor(function() return s.icicle==1 end,25)
assert(countVisible("/I03TipFull")==3 and s.icicleBreaks==1)
assert(math.abs(s.icicleHold-hold)>.2,"successive holds were identical")
C.command("fractures off")
C.run(18)
assert(s.icicle==1 and s.icicleBreaks==1 and countVisible("/I03TipFull")==3)
C.command("fractures on")
waitFor(function() return s.icicleBreaks==2 end,12)
dry()

-- An in-session model copy and a change to another cold sky preserve the pending release.
local restored=A.restoreWeatherState(saved,1)
assert(restored.icicleHold==hold)
A.advanceWeather(restored,200,"fog",1,1,hold-.1,false,-12)
assert(restored.icicle==1 and restored.icicleBreaks==0)
A.advanceWeather(restored,200,"clear",nil,1,.2,false,-12)
assert(restored.icicle<.15 and restored.icicleBreaks==1 and not restored.icicleHold)
local warm=A.restoreWeatherState(saved,1)
warm.surfaceC=20
A.advanceWeather(warm,200,"indoors",nil,1,1,false,20)
assert(warm.icicle<1 and warm.melt>0 and not warm.icicleHold and warm.icicleBreaks==0)
saved.icicleHold=math.huge
assert(not A.restoreWeatherState(saved,1).icicleHold)

-- Manual weather uses the same material clock. Replay a fixed seed without
-- requiring the separate frost weather code or any precipitation.
local function preview(seed)
    C.command("live")
    C.command("seed "..seed)
    C.command("test night clear")
    C.command("climate Dun Morogh")
    s=A.runtime.sim
    waitFor(function() return s.icicle==1 end,45)
    dry()
    assert(countVisible("/I03TipFull")==3 and countVisible("/I04Fall")==0)
    return s.icicleHold
end
local first=preview(6257)
assert(first==preview(6257) and first~=preview(123))

-- A manual cold cue has no Celsius reading. It must not thaw and freeze
-- the same tip while the weather estimate passes through the frost point.
local cue=A.newWeatherState(6257)
for _=1,1300 do
    A.advanceWeather(cue,200,"clear",nil,1,.05,false,"cold")
    assert(cue.melt==0 and cue.thawFilm==0 and cue.ice==0,"dry cold produced artificial runoff")
end
assert(cue.icicleBreaks>0)
print(("Clear Dun Morogh at 200%%: full after %.2fs, held %.2fs, three native flights and regrowth."):format(full,delay))
