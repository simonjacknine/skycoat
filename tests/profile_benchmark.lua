local C=dofile("tests/client.lua")
local A=C.load()
local function target()
    return "measurement",MinimapBackdrop,MinimapCompassTexture,215,226
end
A.registerWeatherTarget("minimap",target)
A.registerWeatherProfile("minimap","measurement",{width=215,height=226,layers={{
    class="snow",point="TOP",relativePoint="TOP",x=0,y=0,width=30,height=6,
    phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"},
}}})
for _,key in ipairs(A.moduleKeys) do
    if key~="minimap" then C.command("module "..key.." off") end
end
C.command("test night snow heavy")
C.run(2,60)
assert(A.profileRenderer:isBound("minimap"))
GetTimePreciseSec=GetTime
C.loadAddon("Skycoat_Benchmark")
C.command("benchmark detail 5")
C.run(5.1,60)
local report=table.concat(C.messages,"\n")
assert(report:find("Visible effect regions · peak 1",1,true),"detail must include the sole visible palette texture")
assert(report:find("Profile playback",1,true))
assert(report:find("Profile resolutions · 0",1,true),"sustained playback must not resolve frames in the benchmark")
print("Detail benchmark includes prepared regions and keeps profile geometry asleep.")
