-- Use the shipped LoadWith and dependency declarations in both load orders.
-- Reuse account settings across UI reloads with and without the host addon.
local fixture=dofile("tests/fixtures/bbf_fixture.lua")
local packageName="Skycoat_BetterBlizzFrames"
local host="BetterBlizzFrames"
local classes={rain=false,unknownEffect=false}
local saved={effectSetupComplete=true,effekt=3,effectSpeed=150,simulationSpeed=25,
    minimap=false,player=false,target=true,fractures=false,profileClasses=classes,
    seed=6257,seedRandom=false,futureSetting="preserve"}
local external={classicFramesHDTextures=true,hideUnitFramePlayerMana=false,other="preserve"}
BetterBlizzFramesDB=external
local function settings(A)
    assert(SkycoatDB==saved and saved.effectSetupComplete and saved.effekt==3)
    assert(saved.effectSpeed==150 and saved.simulationSpeed==25)
    assert(A.runtime.effectRate==1.5 and A.runtime.simulationRate==.25)
    assert(saved.player==false and saved.minimap==false and saved.target==true)
    assert(saved.fractures==false and saved.profileClasses==classes and not A.profileClassEnabled("rain"))
    assert(classes.unknownEffect==false and saved.futureSetting=="preserve")
    assert(BetterBlizzFramesDB==external and external.classicFramesHDTextures==true)
    assert(external.hideUnitFramePlayerMana==false and external.other=="preserve")
    assert(not A.bbf and not A.profileArtwork.bbf,"optional state escaped the sibling namespace")
end
local function active(C,A)
    C.run(.6,60)
    local driver=A.profileRenderer
    local addon=assert(C.addons[packageName])
    assert(addon.unregister and not addon.failure and addon.unitShapes and addon.unitShapes.classic)
    assert(driver:boundIntegration("target")==host and not driver:isBound("player"))
    assert(driver:boundLayout("target")=="BetterBlizzFrames-Target-PlayerPortrait")
    assert(not C.addons.Skycoat_Palettes.unitShapes)
    assert(not A.hasWeatherProfile("minimap","BetterBlizzFrames-Minimap-Classic"))
    local shapes=addon.unitShapes
    -- The circular native controls and the fitted portrait share 32 stages.
    -- The glazed and wet rim remain private to the integration.
    local count=0
    for _,row in ipairs(shapes.portrait.arc) do
        local shared=row.class=="ice" or row.class=="sand" or row.class=="snow"
        local root=shared and "Skycoat_Palettes\\Media\\PortraitArc\\" or packageName.."\\Media\\BBFPortrait\\"
        for _,bank in ipairs({row.phases,row.thaw}) do
            for _,path in ipairs(bank) do
                assert(path:find("Interface\\AddOns\\"..root,1,true)==1,path)
                if shared then count=count+1 end
            end
        end
    end
    assert(count==32,"incomplete shared ice, sand or snow bank")
    C.event("ADDON_LOADED",host)
    C.run(.5,60)
    assert(addon==C.addons[packageName] and shapes==addon.unitShapes and C.addonQueries[host]==1)
    settings(A)
end

-- A host loaded first schedules the sibling only once Skycoat has published
-- its API. The palette provider can arrive independently after login.
local C,A,_,layout=fixture(true,{saved=saved,deferPalettes=true})
local info=C.manifests[packageName]
assert(info.Dependencies=="Skycoat" and info.LoadOnDemand=="1" and info.LoadWith==host)
assert(info.Version==C.manifests.Skycoat.Version and not info.SavedVariables and not info.SavedVariablesPerCharacter)
local addon=assert(C.addons[packageName])
assert(addon.bbf and not addon.unitShapes and not C.addons.Skycoat_Palettes)
C.command("bbf")
assert(C.messages[#C.messages]:find("waiting for shared palettes",1,true))
layout("sheet")
C.run(.5,60)
assert(not A.profileRenderer:isBound("target"),"a missing palette must leave the panel idle")
C.loadAddon("Skycoat_Palettes")
active(C,A)
addon.unregister()
layout("stock")
C.run(.5,60)
assert(A.profileRenderer:isBound("target") and not A.profileRenderer:boundIntegration("target"))
settings(A)

-- A disabled sibling must leave the HUD native, even with BBF installed.
C,A,_,layout=fixture(true,{saved=saved,disabled=true})
C.run(.5,60)
assert(not C.addons[packageName] and not C.addonQueries[host] and A.profileRenderer:isBound("target"))
layout("sheet")
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,60)
assert(not A.profileRenderer:isBound("target"),"an unverified replacement inherited native weather")
settings(A)

-- Native palettes are already installed. An addon notification during
-- lockdown may load files, but may not prepare profiles or measure frames.
local stats
C,A,_,layout,stats=fixture(false,{saved=saved})
layout("sheet")
C.event("PLAYER_TARGET_CHANGED")
C.run(.5,60)
assert(not C.addons[packageName] and not C.addonQueries[host])
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local reads=stats.reads
C.event("ADDON_LOADED",host)
C.run(.5,60)
assert(C.addons[packageName] and not C.addons[packageName].unitShapes)
assert(stats.reads==reads and not A.profileRenderer:isBound("target"))
C.command("status")
assert(table.concat(C.messages," "):find("waiting for combat to end",1,true))
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
active(C,A)
print("Optional package loading, combat deferral, native fallback and saved preferences passed.")
