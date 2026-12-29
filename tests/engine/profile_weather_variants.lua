local C=dofile("tests/client.lua")
local A={}
for _,name in ipairs({"Core/Constants","Core/Math","Climate/Daylight","Core/Live","Core/Model","Engine/ProfileGeometry","Engine/ProfileBindings","Profiles/Blizzard/ProfileClasses","Engine/ProfileTextures","Engine/ProfileMotion","Engine/ProfilePlayback","Engine/ProfileDriver"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end
local base="Interface\\AddOns\\Skycoat\\Media\\"
local function layer(name)
    return {class="snow", phases={base..name..".tga"}, point="TOP", relativePoint="TOP",x=0,y=0,width=5,height=5}
end
local profile={width=20,height=20,layers={layer("Common")},variants={
    {layer("LeftA"),layer("RightA")},{layer("LeftB"),layer("RightB")}}}
local host=C.native(UIParent,"Frame",0,0,20,20)
local driver=A.profileRenderer
A.resolveWeatherProfile=function(key) return host,host,profile,20,20,"one" end
A.runtime={mode="live",real={seed=42,snow=.5}}
local function bind(key)
    assert(driver:bind(key,true))
    driver:update(A.runtime.real,0,0,true,1)
    local f=C.frames[#C.frames]
    assert(#f.textures==3 and f.textures[1].path=="Common","a profile must draw one entire variant with its common layers")
    local left,right=f.textures[2].path,f.textures[3].path
    assert(left=="LeftA" and right=="RightA" or left=="LeftB" and right=="RightB")
    driver:unbind(key)
    return left
end
local first=bind("x")
assert(bind("x")==first,"rebinding a saved seed must preserve the matched variant")
local found=false
for seed=43,100 do
    A.runtime.real.seed=seed
    if bind("x")~=first then found=true; break end
end
assert(found,"a different seed must be able to select a different authored family")
profile={width=20,height=20,variants={{layer("Solo")}}}
assert(driver:bind("x",true),"variant-only profiles must be playable")
driver:unbind("x")
profile={width=20,height=20,layers={layer("Common")},variants={bad=true}}
assert(not driver:bind("x",true),"malformed variants must not display unrelated common layers")
print("Coordinated authored variants are stable across rebinds and can be selected by a new seed.")
