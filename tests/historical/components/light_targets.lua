local A={}
for _,name in ipairs({"Scene","Light"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end
local original=A.light
local reads=0
A.light=function(...) reads=reads+1; return original(...) end
local light={}
A.mixLight(light,720,true,0)
local noon=light.power
for i=1,100 do A.mixLight(light,720,true,.05) end
assert(reads==1 and light.power==noon)
A.mixLight(light,1200,false,0)
assert(light.power==noon,"changing the target jumped at zero elapsed time")
A.mixLight(light,1200,false,.3)
local partial=light.power
assert(reads==2 and partial~=noon)
A.mixLight(light,720,true,0)
assert(light.power==partial,"an interrupted transition restarted from its endpoint")
for i=1,400 do A.mixLight(light,720,true,.1) end
assert(reads==3 and light.settled and light.power==noon)
print("Light targets are shared through settling and interrupted transitions.")
