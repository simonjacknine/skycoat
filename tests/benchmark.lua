local C=dofile("tests/client.lua")
local A=C.load()
C_AddOns={GetAddOnMetadata=function(name,field)
    assert(name=="Skycoat" and field=="Version")
    return "test-build"
end}
C.loadAddon("Skycoat_Benchmark")
local function printed(text)
    for _,message in ipairs(C.messages) do
        if message:find(text,1,true) then return true end
    end
    return false
end

C.command("benchmark")
assert(printed("profiling clock unavailable"))
local cpuMs=0
GetTimePreciseSec=function() return cpuMs/1000 end
local counters={10,20}
Enum.AddOnProfilerMetric={RecentAverageTime=1,SessionAverageTime=0,PeakTime=4,CountTimeOver1Ms=5,CountTimeOver5Ms=6}
C_AddOnProfiler={GetAddOnMetric=function(name,metric)
    assert(name=="Skycoat")
    if metric>=5 then return counters[metric-4] end
    return metric+.25
end}

C.command("test 19:30 snow heavy")
local advance=A.advance
local edge=A.runtime.edges.minimap
local draw=edge.draw
C.command("benchmark 4")
assert(printed("Usage: /skycoat benchmark"))
C.command("benchmark 5")
assert(A.advance==advance and edge.draw==draw and not A.countBenchmark)
C.command("benchmark detail 6")
assert(printed("Benchmark already running"))
local function nested()
    cpuMs=cpuMs+2
    return nil,"return value"
end
local _,value=A.measureBenchmarkRoot("Test timer",A.measureBenchmarkRoot,"Test nested callback",nested)
assert(value=="return value")
local ok=pcall(A.measureBenchmarkRoot,"Test timer",error,"test callback error")
assert(not ok)
A.measureBenchmarkRoot("Test timer",nested)
C.event("PLAYER_REGEN_ENABLED")
counters={14,2}
C.run(5,20)
assert(not A.measureBenchmarkRoot and A.advance==advance and edge.draw==draw)
assert(printed("Benchmark finished") and printed("lightweight") and printed("OnEvent · 1 calls"))
assert(printed("Test timer · 3 calls · 0.800 ms/s") and not printed("Test nested callback"))
assert(printed("p95 50.00 ms") and printed("recent 1.250 ms") and printed("session peak 4.250 ms"))
assert(printed(">1 ms 4 · >5 ms unavailable"))
assert(not printed("Material simulation"))
C.messages={}
C.command("benchmark report")
assert(printed("Benchmark finished") and printed(">1 ms 4 · >5 ms unavailable"))
assert(printed("build test-build"),"the saved report must identify the tested core build")

C.messages={}
C.command("benchmark detail 5")
assert(A.advance~=advance and edge.draw~=draw and A.countBenchmark)
A.countBenchmark("Example starts",2)
A.sampleBenchmarkPeak("Example regions",3)
A.sampleBenchmarkPeak("Example regions",1)
local textureAPI=getmetatable(edge.pool.flakes[1].t)
local setTexture,setOffset=textureAPI.SetTexture,textureAPI.SetVertexOffset
local swaps,offsets=0,0
textureAPI.SetTexture=function(...) swaps=swaps+1; return setTexture(...) end
textureAPI.SetVertexOffset=function(...) offsets=offsets+1; return setOffset(...) end
C.run(5,20)
textureAPI.SetTexture,textureAPI.SetVertexOffset=setTexture,setOffset
assert(A.advance==advance and edge.draw==draw and rawget(edge,"draw")==nil)
assert(not A.countBenchmark and not A.sampleBenchmarkPeak)
assert(printed("Material simulation") and printed("Edge minimap"))
assert(printed("Inspect UI / DaylightUI · 0 · 0.00/s"))
assert(printed("Visible effect regions · peak") and not printed("Visible effect regions · peak 0"))
assert(printed("Example starts · 2 · 0.40/s") and printed("Example regions · peak 3"))
assert(offsets>0 and printed("Edge vertex offsets · "..offsets.." ·"),"the report must count actual vertex writes")
assert(swaps>0 and printed("Effect texture assignments · "..swaps.." ·"),"the report must count actual artwork assignments")

C.command("benchmark")
assert(printed("started for 30 s"))
C.command("off")
C.run(1,20)
C.command("benchmark stop")
assert(printed("stopped early") and A.advance==advance)
C.messages={}
C.command("benchmark 5")
C.advance(1)
C.run(.95,20)
C.advance(.5)
C.command("benchmark stop")
assert(printed("Benchmark stopped early") and printed("No measured Skycoat calls."))
assert(printed("samples 20") and printed("p95 50.00 ms") and printed("longest sampled frame 500.00 ms"))
assert(printed("long frames (>33.33 ms) 20 · overflow 1"))
C.messages={}
C.command("benchmark 5")
C.advance(.1)
C.advance(.5)
C.event("PLAYER_LEAVING_WORLD")
assert(printed("interrupted by loading screen") and A.advance==advance)
assert(printed("p95 >250.00 ms"))

local wake
C=dofile("tests/client.lua")
C_AddOns=nil
SkycoatDB={effectSetupComplete=true}
SkycoatSurface={}
A=C.load()
C.loadAddon("Skycoat_Benchmark")
C_Timer={NewTimer=function(_,callback)
    wake=callback
    return {Cancel=function() wake=nil end}
end}
C.messages={}
C.command("benchmark 5")
C.advance(.25)
assert(wake,"clear live driver should sleep on a timer")
wake()
C.command("benchmark stop")
assert(printed("Driver timer · 1 calls") and not A.measureBenchmarkRoot)
print("Benchmark timing, frame percentiles, native deltas, disabled baseline and callback restoration passed.")
