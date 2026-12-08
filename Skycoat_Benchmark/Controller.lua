local _, B = ...
local warmup=CreateFrame("Frame")
local sequence,restoreScene,index,seconds,detail
local warmupSeconds=10
B.history={}
B.status="Ready"
B.running=false

function B.enabled()
    return type(SkycoatBenchmarkDB)~="table" or SkycoatBenchmarkDB.enabled~=false
end

local function status(message)
    B.status=message
    if B.refresh then B.refresh() end
end

local function clearWarmup()
    warmup:SetScript("OnUpdate",nil)
    warmup:UnregisterEvent("PLAYER_LEAVING_WORLD")
end

local function cleanup()
    clearWarmup()
    if restoreScene then restoreScene(); restoreScene=nil end
end

local function measure()
    clearWarmup()
    local ok
    if detail then ok=B.profiler:command("detail",seconds,true)
    else ok=B.profiler:command(seconds,nil,true) end
    if not ok then
        cleanup()
        sequence=nil
        B.running=false
        status("Could not start the measurement.")
    end
end

local function nextRun()
    local renderer=sequence[index]
    if renderer=="current" then measure(); return end
    restoreScene=B.beginPreview({
        enabled=true,tracker=true,player=true,reduced=false,wischen=false,
        snowfallBackend=renderer,seed=1729,seedRandom=false,
    },{minute=1170,kind="snow",level=3,thermal="cold"})
    status(("Warming up %s snow · %d s · %d/%d"):format(renderer,warmupSeconds,index,#sequence))
    local started=GetTime()
    warmup:RegisterEvent("PLAYER_LEAVING_WORLD")
    warmup:SetScript("OnUpdate",function()
        if GetTime()-started+.000001>=warmupSeconds then measure() end
    end)
end

function B.start(renderer,duration,detailed)
    if B.running or not B.enabled() then return end
    duration=tonumber(duration)
    if not duration or duration%1~=0 or duration<5 or duration>120 then
        status("Enter a whole number of seconds from 5 to 120.")
        return
    end
    if not B.clockAvailable() then status("Client profiling clock unavailable."); return end
    sequence=renderer=="all" and {"legacy","lua","native"} or {renderer}
    index,seconds,detail=1,duration,detailed
    B.running=true
    nextRun()
end

function B.started(message)
    B.running=true
    if sequence then
        status(("Measuring %s · %d s · %d/%d"):format(sequence[index],seconds,index,#sequence))
    else status(message) end
end

function B.completed(result,lines)
    local name=sequence and sequence[index] or "current"
    local history=B.history
    history[#history+1]={
        title=("%s · %s · %.1f s · %s"):format(name,result.mode,result.seconds,result.reason),
        lines=lines,
    }
    if #history>12 then table.remove(history,1) end
    B.selected=#history
    cleanup()
    if sequence and index<#sequence and result.reason=="finished" then
        index=index+1
        nextRun()
    else
        sequence=nil
        B.running=false
        status("Benchmark "..result.reason..".")
    end
end

local function stop(reason)
    if B.profiler:stop(reason) then return end
    cleanup()
    sequence=nil
    B.running=false
    status("Warm-up "..reason..".")
end

function B.stop()
    if B.running then stop("stopped early") end
end

warmup:SetScript("OnEvent",function() stop("interrupted by loading screen") end)

function B.toggleEnabled()
    local enabled=not B.enabled()
    if type(SkycoatBenchmarkDB)~="table" then SkycoatBenchmarkDB={} end
    SkycoatBenchmarkDB.enabled=enabled
    if not enabled and B.running then B.stop() end
    status(enabled and "Ready" or "Benchmark disabled.")
end

function B.command(arg,duration)
    if arg=="menu" and not duration then B.open(); return end
    if arg=="report" and not duration then return B.profiler:command(arg) end
    if not B.enabled() then B.say("Benchmark disabled. Open /skybench to enable it."); return end
    if sequence then
        if arg=="stop" and not duration then B.stop()
        else B.say("Benchmark already running. Use /skycoat benchmark stop.") end
        return
    end
    return B.profiler:command(arg,duration)
end
