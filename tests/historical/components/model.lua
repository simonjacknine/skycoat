local A = {}
local function loadAddon(file) assert(loadfile("Skycoat/"..file))("Skycoat", A) end
loadAddon("Scene.lua")
loadAddon("Model.lua")
loadAddon("ContourModel.lua")
local function run(s, seconds, minute, kind, level)
    for i=1,seconds*10 do A.advance(s, minute, kind, level, 1, .1) end
end
local s=A.newState(181)
run(s,26,1380,"snow",3)
assert(s.snow>.4 and s.frost>.08 and s.fall>.8)
local oldSnow,form=s.snow,s.sites.snow[1].shape
run(s,1,780,"clear")
assert(s.snow>oldSnow*.8 and s.snow<oldSnow and s.wet>0 and s.sites.snow[1].shape==form)
assert(s.sites.wet[1].zone=="top" and s.sites.wet[1].shape==form)
local partiallyMelted=s.snow
run(s,6,1380,"snow",3)
assert(s.snow>partiallyMelted and s.sites.snow[1].shape==form)
run(s,150,780,"clear")
assert(s.snow==0 and s.frost==0 and s.wet<.01)
run(s,20,1380,"snow",3)
assert(s.sites.snow[1].shape~=form)
local again=A.newState(181)
run(again,26,1380,"snow",3)
assert(again.sites.snow[1].shape==form and again.snow==oldSnow)
local light=A.newState(181)
run(light,26,1380,"snow",1)
assert(light.snow<oldSnow*.7 and light.wind<again.wind and light.fall<again.fall)
local sand=A.newState(12)
run(sand,25,780,"sand",3)
local dirty=sand.dust
assert(dirty>.3 and sand.mist>.2)
run(sand,5,780,"clear")
assert(sand.dust>sand.mist)
run(sand,14,1170,"rain",3)
assert(sand.dust<dirty*.25 and sand.wet>.35)
local wet=sand.wet
run(sand,1,1380,"unknown")
assert(sand.wet>wet*.9)
local neutral=A.newState(21)
run(neutral,20,390,"misc",3)
assert(neutral.wet==0 and neutral.snow==0 and neutral.dust==0 and neutral.mist==0)
assert(A.loopScene(0)==A.loopScene(5))
print("Materialaufbau, stabile Episoden, Wetterstärken, Schmelze, Trocknung und Staubwäsche geprüft.")
