-- Load the private profile as a real add-on would, with no global registration.
local C=dofile("tests/client.lua")
dofile("tests/fixtures/native_flight_fixture.lua")()
local A=C.load()
local adapter={}
assert(loadfile(...))("ExampleUI",adapter)
local p=assert(adapter.minimapHeader)
local host=C.native(UIParent,"Frame",0,0,152,23)
local view=A.newProfilePlayback("minimapHeader")
assert(view:bind(host,host,p,152,23))
view:setClass("snowfall",1,0,false,false,true,.01,false,nil,{seed=3007})
assert(view.classes.snowfall[1].repeatGroup.playing)
local layer=p.layers[1]
assert(layer.phases[1]==[[Interface\AddOns\ExampleUI\Media\HeaderS01.tga]])
assert(layer.motionKey=="v1.Harmony.HeaderS01" and layer.loop.frames==32)
assert(layer.loop.fallHeight==12 and layer.x==0 and layer.y==10)

-- Exercise the exported profile through the documented public factory too.
local api=SkycoatWeatherProfiles
local invalid,reason=api.RegisterIntegration("Unkeyed",{
    apiVersion=1,palettes=function() return p end,
    resolveSurfaces=function()
        return {{id="proof",preset="minimapHeader",getFrame=function() return host end}}
    end,
})
assert(not invalid and reason:find("preset map",1,true))
local remove=assert(api.RegisterIntegration("ManifestProof",{
    apiVersion=1,kind="hero",package="ExampleUI",
    palettes=function() return {minimapHeader=adapter.minimapHeader} end,
    resolveSurfaces=function()
        return {{id="proof",preset="minimapHeader",getFrame=function() return host end}}
    end,
}))
C.command("test night snow heavy")
C.run(3,60)
assert(A.profileRenderer:boundIntegration("proof")=="ManifestProof")
assert(A.profileRenderer:visibleRegionCount("proof")>0)
if p.layers[2] then
    local deposit=assert(view.classes.snow[1])
    assert(#deposit.phases==2 and #deposit.thaw==2)
    assert(deposit.thaw[1]:find("Soft.tga",1,true))
    assert(deposit.thaw[2]==deposit.phases[2])
    view:setClass("snow",.3,1,true,false,false,.1,false,nil,{seed=3007})
    assert(deposit.shown)
end
remove()
C.run(.5,60)
assert(not A.profileRenderer:isBound("proof"))
