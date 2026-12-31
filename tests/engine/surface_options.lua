-- Frame options use the same canonical IDs and capabilities as playback.
-- Opening settings must not resolve an adapter or create a missing panel.
local C=dofile("tests/client.lua")
dofile("tests/fixtures/native_flight_fixture.lua")()
dofile("tests/fixtures/action_fixture.lua")(C)
function MainActionBar.BorderArt:GetTexCoord() return 0,0,0,1,1,0,1,1 end
SkycoatDB={effectSetupComplete=true,effekt=1,player=false}
local A=C.load()
local api=SkycoatWeatherProfiles
local probes=0
local function options()
    local before=probes
    local list=A.surfaceEffectOptions()
    local classes,labels={},{}
    for _,surface in ipairs(list) do
        assert(not classes[surface.key] and next(surface.classes),surface.key)
        assert(surface.label~="" and not labels[surface.label],surface.key)
        classes[surface.key],labels[surface.label]=surface.classes,true
    end
    assert(probes==before,"opening settings called a frame resolver")
    return classes,list
end
local initial=options()
assert(not next(initial),"missing palettes should not offer empty controls")
C.loadAddon("Skycoat_Palettes")
local native,list=options()
assert(#list==36 and list[1].key=="player" and list[2].key=="target")
assert(native.player.snow and native.player.iceplate and native.player.snowlip and native.player.icechips)
assert(native.minimap.sand and native.minimapHeader.sand and not native.minimapTracking.sand)
assert(native.actionmenu.meltwater and not native.actionmenu.ice)
assert(native.actionbar.wind and native.actionbar2.wind and not native.actioncapleft.wind)
assert(native.actionbar8.meltwater,"missing Immersive button faces on an unbound bar")
assert(native.chat.snow and native.chat10.snow and native.gamepadstance.rain)

local function row(id,glass)
    return {class=id,glass=glass,point="TOPLEFT",relativePoint="TOPLEFT",x=0,y=-4,
        width=10,height=5,phases={"Interface\\AddOns\\Skycoat\\Media\\"..id..".tga"}}
end
local shared={width=100,height=40,layers={row("snow"),row("ice",true),row("runoff"),row("snowfall")},
    variants={{row("icicle")},{row("snowslide")}},immersive={row("meltwater"),row("icechips")}}
local function absent() probes=probes+1 end
local remove=assert(api.RegisterIntegration("Shared",{
    apiVersion=1,priority=10,
    palettes=function() return {shared=shared} end,
    resolveSurfaces=function()
        return {
            {id="player",preset="shared",getFrame=absent,capabilities={snowCap=false,
                icicles=false,portraitFrost=false,rainDrips=false,densityScale=0}},
            {id="extension",preset="shared",getFrame=absent},
            {id="missing",preset="unknown",getFrame=absent},
        }
    end,
}))
local rig=C.native(UIParent,"Frame",275,716,240,40)
local generic=assert(api.RegisterIntegration("Generic",{
    apiVersion=1,kind="generic",resolveSurfaces=function()
        return {{id="another",preset="rect_3slice_pixelborder",capabilities={snowCap=false},
            getFrame=function() probes=probes+1; return rig end}}
    end,
}))
local custom,order=options()
assert(order[#order-1].key=="another" and order[#order].key=="extension" and not custom.missing)
assert(custom.another.rain and not custom.another.snow)
assert(custom.player.meltwater)
for class in pairs(custom.player) do assert(class=="meltwater",class) end
local all=custom.extension
assert(all.snow and all.snowfall and all.icicle and all.snowslide and all.icechips)
assert(all.ice and all.runoff and all.meltwater and not all.sand)
api.RegisterTarget("player",absent)
assert(options().player.sand,"explicit target must bypass automatic routes")
api.RegisterTarget("player",nil)

-- A higher-priority declaration can delegate to an owner with different art.
-- Take the prepared panel's actual profile as soon as the layout queue runs.
local host=C.native(UIParent,"Frame",200,300,120,54)
local lower=assert(api.RegisterIntegration("Lower",{
    apiVersion=1,palettes=function() return {rain={width=100,height=40,layers={row("rainfilm")}}} end,
    resolveSurfaces=function()
        return {{id="extension",preset="rain",getFrame=function() probes=probes+1; return host end}}
    end,
}))
C.run(1,60)
assert(A.profileRenderer:boundIntegration("extension")=="Lower")
assert(A.profileRenderer:boundIntegration("another")=="Generic")
local bound=options()
assert(A.profileRenderer:isBound("actionbar") and bound.actionbar.meltwater)
assert(bound.extension.rainfilm and not bound.extension.snow)
assert(bound.another.rain and not bound.another.snow)
lower()
remove()
generic()
local restored=options()
assert(restored.player.sand and not restored.extension and not restored.another)

-- A late class or profile can make a previously empty declaration usable.
api.RegisterTarget("extra",absent)
api.RegisterProfile("extra","custom",{width=100,height=40,layers={row("pollen")}})
assert(not options().extra)
api.RegisterClass({id="pollen",label="Pollen",category="gentle",sample=function() return 0,false end})
assert(options().extra.pollen)
api.RegisterProfile("extra","custom",nil)
assert(not options().extra)
api.RegisterTarget("extra",nil)
print("Surface options follow registered, filtered and prepared profiles without probing hosts.")
