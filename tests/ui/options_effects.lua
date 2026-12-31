-- A single editor follows the current surface, including changing integrations.
local C=dofile("tests/client.lua")
local gamepad=false
InputUtil={IsGamepadUIEnabled=function() return gamepad end}
SkycoatDB={effectSetupComplete=true}
local A=C.load()
C.loadAddon("Skycoat_Palettes")
local ui=C.settings
local function get(key) return assert(ui.variables["SKYCOAT_"..key],key) end
local function visible(key) return ui.visible[get(key)]==true end
local frames=get("player").category
-- Traverse each live declaration without creating any local preferences.
Settings.OpenToCategory(frames:GetID())
local menu,pad=get("surface"),get("surfacePad")
local list=menu.options()
for i,element in ipairs(A.surfaceEffectOptions()) do
    assert(list[i].value==element.key and list[i].name==element.label)
    ui.select("surface",element.key)
    A.refreshInputOptions()
    for _,class in ipairs(A.profileClasses) do
        assert(visible("surface_"..class.id)==(element.classes[class.id]==true),element.key.." "..class.id)
    end
end
assert(#list>20 and not SkycoatDB.surfaceEffects)
local remove=assert(SkycoatWeatherProfiles.RegisterIntegration("NewPanel",{
    apiVersion=1,kind="generic",resolveSurfaces=function()
        return {{id="extraPanel",preset="rect_3slice_rounded",capabilities={snowCap=false},
            getFrame=function() return nil end}}
    end,
}))
C.run(.5,30)
ui.select("surface","extraPanel")
C.run(.2,30)
assert(visible("surface_rain") and not visible("surface_snow"))
ui.select("surface_rain",false)
assert(not A.surfaceEffectEnabled("extraPanel","rain") and A.surfaceEffectEnabled("player","rain"))
remove()
C.run(.5,30)
assert(menu.displayed=="player" and #menu.options()==#list)
A.resetSurfaceEffects("extraPanel")

-- Exercise deterministic reordering and device changes with a small list.
local player={key="player",label="Player Frame",classes={snow=true,snowdrift=true,wind=true,iceplate=true}}
local target={key="target",label="Target Frame",classes={snow=true,rain=true}}
local options={player,target}
local requests=0
A.surfaceEffectOptions=function()
    requests=requests+1
    return options
end
local function reset()
    for _,row in ipairs(frames.frame.initializers) do
        if row.button=="Reset this frame" then return row.onClick() end
    end
    error("missing surface reset")
end

A.refreshSurfaceOptions()
C.run(.2,30)
assert(visible("surface") and not visible("surfacePad") and menu.displayed=="player")
assert(menu.options()[2].value=="target" and menu.options()[2].name=="Target Frame")
assert(visible("surface_wind") and not visible("surface_rain"))
local snow,drift=get("surface_snow"),get("surface_snowdrift")
assert(snow.displayed and drift.displayed and drift.enabled())
ui.select("surface_snow",false)
assert(not snow.displayed and not drift.enabled())
assert(A.profileClassEnabled("snow") and A.surfaceEffectEnabled("target","snow"))
-- Keep the selector and displayed classes aligned while protected layout
-- repairs are deferred. Editing a visible effect still takes effect now.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
ui.select("surface","target")
C.run(.2,30)
assert(menu.displayed=="player" and visible("surface_wind") and not visible("surface_rain"))
ui.select("surface_wind",false)
assert(not A.surfaceEffectEnabled("player","wind") and A.surfaceEffectEnabled("target","wind"))
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.2,30)
assert(menu.displayed=="target")
assert(snow.displayed and visible("surface_rain") and not visible("surface_wind"))
ui.select("surface_rain",false)
ui.select("surface","player")
C.run(.2,30)
assert(not snow.displayed and not drift.enabled())
A.setProfileClassEnabled("snow",false)
assert(not snow.enabled() and not drift.enabled())
A.setProfileClassEnabled("snow",true)
assert(snow.enabled() and not snow.displayed)
C.command("fractures off")
assert(not get("surface_iceplate").enabled())
C.command("fractures on")
assert(get("surface_iceplate").enabled())
ui.select("player",false)
reset()
assert(not SkycoatDB.player and snow.displayed and drift.enabled())
assert(not A.surfaceEffectEnabled("target","rain"))

-- Keep the key stable across reordering. Changed counts need a new slider range.
gamepad=true
C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
C.run(.2,30)
assert(not visible("surface") and visible("surfacePad"))
assert(pad.displayed==1 and pad.options.high==2 and pad.options.right(1)==player.label)
ui.select("surfacePad",2)
C.run(.2,30)
assert(not get("surface_rain").displayed)
local extra={key="extra",label="Extra frame",classes={pollen=true}}
options={target,player,extra}
A.registerProfileClass({id="pollen",label="Pollen",category="gentle",sample=function() return 0,false end})
A.refreshSurfaceOptions()
C.run(.2,30)
assert(pad.displayed==1 and pad.options.high==3 and pad.options.right(1)==target.label)
ui.select("surfacePad",3)
C.run(.2,30)
assert(visible("surface_pollen") and not visible("surface_snow") and not visible("surface_rain"))
ui.select("surface_pollen",false)
assert(not A.surfaceEffectEnabled("extra","pollen") and A.profileClassEnabled("pollen"))
options={player,target}
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
A.refreshSurfaceOptions()
C.run(.2,30)
assert(pad.displayed==3)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.2,30)
assert(pad.displayed==1 and pad.options.high==2 and snow.displayed)
assert(not visible("surface_pollen") and ui.variables.SKYCOAT_surface_snow==snow)

-- A single frame keeps a readable, inactive selector. No stale controls
-- remain if the final integration disappears while the panel is open.
options={target}
A.refreshSurfaceOptions()
C.run(.2,30)
assert(pad.displayed==1 and not pad.enabled() and pad.options.right(1)==target.label)
options={}
A.refreshSurfaceOptions()
C.run(.2,30)
assert(not visible("surfacePad") and not visible("surface") and not visible("surface_rain"))
assert(not visible("surfaceProfile") and visible("actionBarProfile"))
options={player,target}
A.refreshSurfaceOptions()
C.run(.2,30)
assert(visible("surfacePad") and pad.enabled() and snow.displayed)

-- A confirmed page reset reaches both the current surface and absent ones.
local confirm
function StaticPopup_Show(dialog,_,_,data)
    confirm=function() StaticPopupDialogs[dialog].OnAccept({},data) end
end
for _,setting in pairs(ui.variables) do
    if setting.category==frames and setting.default==nil then
        setting.SetValueToDefault=function() error("transient frame proxy passed to default handler") end
    end
end
frames.frame.Header.DefaultsButton.scripts.OnClick()
assert(confirm and not A.surfaceEffectEnabled("target","rain"))
confirm()
assert(SkycoatDB.player and A.surfaceEffectEnabled("target","rain") and A.surfaceEffectEnabled("extra","pollen"))
Settings.OpenToCategory(ui.categories[1]:GetID())
local before=requests
A.refreshSurfaceOptions()
C.run(.3,30)
assert(requests==before,"hidden Frames must not poll capabilities")
print("Frame controls follow capabilities, preserve local choices and reset independently.")
