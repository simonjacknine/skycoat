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
