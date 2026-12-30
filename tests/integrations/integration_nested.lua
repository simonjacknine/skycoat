-- Starting an adapter may register another one, resizing the Lua 5.1 registry.
-- Test the two independent startup paths with a fresh registry each time.
local function exercise(waitForPalettes)
    local C=dofile("tests/client.lua")
    SkycoatDB={effectSetupComplete=true}
    C.loadAddon("Skycoat")
    local register=SkycoatWeatherProfiles.RegisterIntegration
    local ready,nested=false,false
    local calls={}
    local function surfaces(ctx)
        calls[ctx.id]=(calls[ctx.id] or 0)+1
        return {{id=ctx.id,preset="rim",getFrame=function() end}}
    end
    local function registerNested()
        if nested then return end
        nested=true
        assert(register("nested1",{apiVersion=1,resolveSurfaces=surfaces}))
    end
    for _,id in ipairs({"waiting1","waiting2"}) do
        assert(register(id,{
            apiVersion=1,requiresPalettes=waitForPalettes,
            detect=function() return ready end,
            palettes=function() registerNested(); return {} end,
            resolveSurfaces=surfaces,
        }))
    end
    assert(not next(calls))
    ready=true
    if waitForPalettes then C.loadAddon("Skycoat_Palettes") else C.event("PLAYER_LOGIN") end
    return calls
end
local palettes,login=exercise(true),exercise(false)
for _,id in ipairs({"waiting1","waiting2","nested1"}) do
    assert(palettes[id]==1 and login[id]==1,
        id.." must start exactly once per path, got palettes="..(palettes[id] or 0)..", login="..(login[id] or 0))
end
print("Nested registrations preserve every waiting adapter at palette load and login.")
