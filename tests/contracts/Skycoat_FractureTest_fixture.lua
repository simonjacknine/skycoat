-- This add-on uses the public palette API on a native surface. Keep its
-- real registration path instead of giving it a synthetic v1 adapter.
local spec={profileOnly=true,key="player",package="Skycoat_FractureTest"}
local layout="UI-HUD-UnitFrame-Player-PortraitOn"
local original

function spec.open(order,options)
    if order=="early" then
        options.beforeLogin=function(C)
            C.loadAddon("Skycoat_Palettes")
            spec.load(C)
        end
    end
    return dofile("tests/fixtures/player_winter_fixture.lua")(options.saved.seed,false,false,options)
end

function spec.load(C)
    C.loadAddon(spec.package)
end

function spec.absent(C,driver)
    assert(driver:boundLayout(spec.key)==layout and not driver:boundIntegration(spec.key))
end

function spec.active(C,driver,alternate,warm)
    spec.absent(C,driver)
    local profile=assert(C.addons.Skycoat.profileForLayout(spec.key,layout))
    assert(#profile.layers==(alternate and 1 or 3))
    assert(profile.layers[1].phases[1]:find(spec.package,1,true))
    original=original or profile
    if not warm then return end
    for _,frame in ipairs(C.frames) do
        for _,texture in ipairs(frame.textures) do
            if texture.shown and texture.sourcePath and texture.sourcePath:find(spec.package,1,true) then
                return
            end
        end
    end
    error("fracture artwork was registered but never displayed")
end

function spec.switch(C,guard,context,alternate)
    local smaller={width=original.width,height=original.height,layers={original.layers[3]}}
    SkycoatWeatherProfiles.RegisterProfile(spec.key,layout,alternate and smaller or original)
end

function spec.remove()
    SkycoatWeatherProfiles.RegisterProfile(spec.key,layout,nil)
end

return spec
