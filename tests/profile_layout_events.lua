local C=dofile("tests/client.lua")
local A=C.load()
-- Two prepared targets share the normal driver while the tracker has no palette.
local probes={player=0,minimap=0}
for _,id in ipairs({"player","minimap"}) do
    A.registerWeatherTarget(id,function()
        probes[id]=probes[id]+1
        return "fixture",MinimapBackdrop,MinimapCompassTexture,215,226
    end)
    A.registerWeatherProfile(id,"fixture",{width=215,height=226,layers={{
        class="snow",point="TOP",relativePoint="TOP",x=0,y=0,width=20,height=4,
        phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"},
    }}})
end
C.command("test night snow heavy")
C.run(1,60)
assert(A.runtime.edges==nil and A.profileRenderer:isBound("player") and A.profileRenderer:isBound("minimap"))
C.command("status")
assert(table.concat(C.messages,"\n"):find("Minimap active (fixture)",1,true),
    "in-game status should identify the exact active artwork profile")
local unit,map=probes.player,probes.minimap
for i=1,25 do
    C.event("UNIT_AURA","player")
    C.event("UNIT_PORTRAIT_UPDATE","player")
    C.advance(.05)
end
assert(probes.player==unit and probes.minimap==map,"health/portrait content must never invalidate a prepared frame")
-- One Blizzard layout operation can call SetAtlas, SetSize and Show in
-- succession. All three signals need one driver wake and one resolution.
local driver
for _, frame in ipairs(C.frames) do
    if frame.events.WEATHER_CHANGED then driver=frame; break end
end
local installs=0
local set=driver.SetScript
driver.SetScript=function(self,script,fn)
    if script=="OnUpdate" then installs=installs+1 end
    return set(self,script,fn)
end
for i=1,20 do A.weatherProfileChanged("minimap") end
assert(installs<=1,"a batch of texture changes should schedule at most one wake")
driver.SetScript=set
C.run(.2,60)
assert(probes.minimap==map+1 and probes.player==unit)
map=probes.minimap
C.event("CVAR_UPDATE","rotateMinimap")
C.run(.2,60)
assert(probes.minimap==map+1 and probes.player==unit,"changing map rotation invalidates only the minimap")
A.weatherProfileChanged("player")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
A.deferLayoutRefresh()
C.event("UPDATE_SHAPESHIFT_FORM")
C.run(.3,60)
assert(A.profileRenderer:isBound("player") and A.profileRenderer:isBound("minimap"))
assert(probes.player==unit and probes.minimap==map+1,"rechecks stay queued during combat")
C.event("CVAR_UPDATE","rotateMinimap")
assert(not A.profileRenderer:isBound("minimap") and A.profileRenderer:isBound("player"),
    "a layout switch during lockdown must retire just its affected artwork")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(1,60)
assert(A.profileRenderer:isBound("minimap") and probes.player==unit+1 and probes.minimap==map+2)
print("Player content leaves bindings asleep and map rotation retires stale art during lockdown.")

-- Combat can end during a loading screen, when layout events are suspended.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.event("PLAYER_LEAVING_WORLD")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.event("PLAYER_ENTERING_WORLD")
C.run(.3,60)
assert(A.profileRenderer:isBound("player") and A.profileRenderer:isBound("minimap"),
    "entering a peaceful instance after combat must restore artwork without another combat cycle")

-- Blizzard can load the unit frames and action bars independently. Keep each
-- notification scoped to its own family, including both caps and utility bars.
local function checkLoad(addon,keys)
    local expected={}
    for _,key in ipairs(keys) do
        expected[key]=true
        A.registerWeatherProfile(key,"layout-test",{})
    end
    local changed=A.weatherProfileChanged
    A.weatherProfileChanged=function(key)
        assert(expected[key],addon.." unexpectedly refreshed "..key)
        expected[key]=nil
    end
    C.event("ADDON_LOADED",addon)
    A.weatherProfileChanged=changed
    assert(not next(expected),addon.." missed "..tostring(next(expected)))
end
checkLoad("Blizzard_UnitFrame",{"player","target"})
checkLoad("Blizzard_ActionBar",{"xp","actionbar","actionbar2","actionbar3","actionbar4",
    "actionbar5","actionbar6","actionbar7","actionbar8","actioncapleft","actioncapright","actionmenu","actionbags"})
checkLoad("Blizzard_StatusTrackingBar",{"xp"})
checkLoad("Unrelated",{})
