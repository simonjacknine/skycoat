local C=dofile("tests/client.lua")
local A=C.load()
local function target()
    return "measurement",MinimapBackdrop,MinimapCompassTexture,215,226
end
local base="Interface\\AddOns\\Skycoat_Benchmark\\Media\\"
A.registerWeatherTarget("minimap",target)
A.registerWeatherProfile("minimap","measurement",{width=215,height=226,layers={
    {class="snow",point="TOP",relativePoint="TOP",x=0,y=0,width=30,height=6,phases={base.."OverBank1.tga"}},
    {class="snowfall",point="TOP",relativePoint="TOP",x=0,y=6,width=30,height=12,
        phases={base.."Snowfall1.tga",base.."Snowfall2.tga"},frameSeconds=1/15},
}})
C.command("test night snow heavy")
C.run(2,60)
assert(A.profileRenderer:isBound("minimap"))
GetTimePreciseSec=GetTime
C.loadAddon("Skycoat_Benchmark")
local panel
for _,frame in ipairs(C.frames) do
    if frame.parent==MinimapBackdrop and #frame.textures==2 then panel=frame end
end
local textureAPI=getmetatable(assert(panel).textures[1])
local original=textureAPI.SetTexture
local writes=0
function textureAPI:SetTexture(path)
    if A.countBenchmark then writes=writes+1 end
    return original(self,path)
end
C.command("benchmark detail 5")
C.run(5.1,60)
local report=table.concat(C.messages,"\n")
assert(report:find("Visible effect regions · peak 2",1,true),"detail must count the visible bank and its flake strip")
assert(report:find("Profile playback",1,true) and report:find("Weather simulation",1,true))
assert(report:find("UI scale 1.0000",1,true))
assert(report:find("Profile resolutions · 0",1,true),"steady playback must leave geometry asleep during detail measurement")
local assignments=tonumber(report:match("Profile texture assignments · (%d+)"))
assert(assignments and assignments>50 and assignments<80)
assert(writes==assignments,"report must count the actual SetTexture calls in its measurement window")
print("Detail benchmark measures visible prepared regions, texture writes, model time and UI scale.")
