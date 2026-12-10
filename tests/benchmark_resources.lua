local C=dofile("tests/client.lua")
C.load()
GetTimePreciseSec=GetTime
C.loadAddon("Skycoat_Benchmark")
local cpu,memory=100,2400
local cpuUpdates,memoryUpdates=0,0
local profiling=true
C_CVar={GetCVarBool=function(key) assert(key=="scriptProfile"); return profiling end}
UpdateAddOnCPUUsage=function() cpuUpdates=cpuUpdates+1; C.clock=C.clock+.125 end
UpdateAddOnMemoryUsage=function() memoryUpdates=memoryUpdates+1; C.clock=C.clock+.25 end
GetAddOnCPUUsage=function(name) assert(name=="Skycoat"); return cpu end
GetAddOnMemoryUsage=function(name) assert(name=="Skycoat"); return memory end
local function report()
    return table.concat(C.messages,"\n")
end
local function has(text)
    assert(report():find(text,1,true),text.." missing from report")
end
local function start()
    C.messages={}
    C.command("benchmark 5")
end
start()
C.run(1,20)
assert(cpuUpdates==1 and memoryUpdates==1,"resource collection must occur once before the timed interval")
cpu,memory=106,2384
C.command("benchmark stop")
assert(cpuUpdates==2 and memoryUpdates==2)
has("Benchmark stopped early · 1.0 s")
has("6.000 ms · 0.300 ms/frame (20 observed frames) · 0.600% of elapsed wall time")
has("net retained change -16.00 KiB · -16.00 KiB/s")
C.command("benchmark report")
assert(cpuUpdates==2 and memoryUpdates==2,"reprinting a report must reuse the original snapshots")

start()
cpu,memory=1,2392
C.advance(1)
C.command("benchmark stop")
has("WoW Skycoat CPU in window · unavailable")
has("net retained change +8.00 KiB · +8.00 KiB/s")

local secret={}
issecretvalue=function(v) return rawequal(v,secret) end
profiling=false
local calls=cpuUpdates
start()
memory=secret
C.advance(.25)
C.command("benchmark stop")
assert(cpuUpdates==calls,"a disabled script profiler must never report a cached zero as measured CPU")
has("WoW Skycoat CPU in window · unavailable")
has("WoW Skycoat memory · unavailable")

profiling=secret
UpdateAddOnMemoryUsage=function() error("memory restrictions") end
GetAddOnMemoryUsage=function() error("a failed update must not read old data") end
start()
C.advance(.25)
C.command("benchmark stop")
has("WoW Skycoat CPU in window · unavailable")
has("WoW Skycoat memory · unavailable")

profiling=true
GetAddOnCPUUsage=function() return secret end
UpdateAddOnMemoryUsage=nil
start()
C.advance(.1)
C.command("benchmark stop")
has("WoW Skycoat CPU in window · unavailable")
has("WoW Skycoat memory · unavailable")
GetAddOnCPUUsage=function() return cpu end
cpu=10
start()
cpu=13
C.command("benchmark stop")
has("3.000 ms · ms/frame unavailable")
print("Native CPU and signed net memory windows, rate denominators and unavailable counters passed")
