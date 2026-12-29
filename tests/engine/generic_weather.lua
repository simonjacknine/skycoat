-- Exercise the public API through the actual provider, driver and motion policy.
local C=dofile("tests/client.lua")
dofile("tests/fixtures/native_flight_fixture.lua")()
SkycoatDB={effectSetupComplete=true,effekt=3,seed=3007,seedRandom=false,
    player=true,target=false,minimap=false,tracker=false,xp=false,chat=false,actionbar=false}
local A=C.load()
local driver,api=A.profileRenderer,SkycoatWeatherProfiles
C.loadAddon("Skycoat_Palettes")
local host=C.native(UIParent,"Frame",275,716,120,40)
local view
local newView=A.newProfilePlayback
A.newProfilePlayback=function(key)
    local result=newView(key)
    if key=="player" then view=result end
    return result
end
local expected={
    snow={"snowfall","snow"},sandstorm={"sandstorm","sand"},
    rain={"rain","rainfilm","runoff"},storm={"storm"},wind={"wind"},fog={"fog"},
}
local function exercise(preset,width,height)
    host.w,host.h=width,height
    local remove=assert(api.RegisterIntegration("Shared",{
        apiVersion=1,kind="generic",resolveSurfaces=function()
            return {{id="player",preset=preset,getFrame=function() return host end}}
        end,
    }))
    for _,weather in ipairs({"snow","sandstorm","rain","storm","wind","fog"}) do
        C.command("test day "..weather.." heavy")
        local seen={}
        for i=1,200 do
            C.advance(.05)
            for _,id in ipairs(expected[weather]) do
                for _,row in ipairs(view.classes[id] or {}) do
                    if row.shown then seen[id]=true end
                end
            end
        end
        for _,id in ipairs(expected[weather]) do
            assert(seen[id],preset.." missing "..id.." at "..width)
        end
        assert(driver:boundLayout("player")==preset)
    end
    local sand=view.classes.sand[1]
    assert(sand.wash and sand.thaw and #sand.thaw==#sand.phases)
    if preset=="rect_3slice_pixelborder" then
        local mask=view.clip.mask
        assert(sand.texture.masks[1]==mask and sand.wash.texture.masks[1]==mask)
        if sand.dune then assert(sand.dune.texture.masks[1]==mask and sand.dune.wash.texture.masks[1]==mask) end
    end
    remove()
    C.run(.5,60)
    assert(not driver:boundIntegration("player"))
end
for _,width in ipairs({120,240,420,560,900}) do exercise("rect_3slice_pixelborder",width,40) end
for _,size in ipairs({32,36,40,45}) do exercise("grid_slot_square",size,size) end
for _,size in ipairs({36,48,96,120,192}) do exercise("circle_ring_standard",size,size) end
