local _, B = ...
local warmup=CreateFrame("Frame")
local sceneName,restoreScene,seconds,detail
local removeSnowProfile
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
    B.core.interruptBenchmarkPreview=nil
    if removeSnowProfile then removeSnowProfile(); removeSnowProfile=nil end
    if restoreScene then restoreScene(); restoreScene=nil end
end

local function stop(reason)
    if B.profiler:stop(reason) then return end
    cleanup()
    sceneName=nil
    B.running=false
    status("Warm-up "..reason..".")
end

local function measure(checkStrip)
    clearWarmup()
    local ok=B.profiler:command(detail and "detail" or seconds,detail and seconds or nil,true,checkStrip)
    if not ok then
        cleanup()
        sceneName=nil
        B.running=false
        status("Could not start the measurement.")
    end
end

local function warmUpSnow()
    local finishWarmup
    local overrides={enabled=true, reduced=false, effekt=3,
        effectSpeed=100, simulationSpeed=100, seed=1729, seedRandom=false,
        profileClasses={snow=true, snowfall=true}, profileRates={material=10, fast=15}}
    for key in pairs(B.core.weatherTargets) do overrides[B.core.moduleSettingKey(key)]=false end
    removeSnowProfile=B.mountSnowProfile()
    restoreScene,finishWarmup=B.beginPreview(overrides,{minute=1170,kind="snow",level=3,thermal="cold",simulationRate=1})
    B.core.interruptBenchmarkPreview=function() stop("interrupted by settings change") end
    status(("Warming up test snow · %d s"):format(warmupSeconds))
    local started=GetTime()
    warmup:RegisterEvent("PLAYER_LEAVING_WORLD")
    warmup:SetScript("OnUpdate",function()
        if GetTime()-started+.000001>=warmupSeconds then
            if finishWarmup then finishWarmup() end
            if B.snowVisible() then measure(B.snowVisible)
            else
                cleanup()
                sceneName=nil
                B.running=false
                status("Snow test strip is unavailable. Check the benchmark media and combat state.")
            end
        end
    end)
end

function B.start(scene,duration,detailed)
    if B.running or not B.enabled() or (scene~="snow" and scene~="current") then return end
    duration=tonumber(duration)
    if not duration or duration%1~=0 or duration<5 or duration>120 then
        status("Enter a whole number of seconds from 5 to 120.")
        return
    end
    if not B.clockAvailable() then status("Client profiling clock unavailable."); return end
    sceneName,seconds,detail=scene=="snow" and "Test snow strip" or "Current scene",duration,detailed
    B.running=true
    if scene=="snow" then warmUpSnow() else measure() end
end

function B.started(message)
    B.running=true
    if sceneName then
        status(("Measuring %s · %d s"):format(sceneName,seconds))
    else status(message) end
end

function B.completed(result,lines)
    local name=sceneName or "Current scene"
    local history=B.history
    history[#history+1]={
        title=("%s · %s · %.1f s · %s"):format(name,result.mode,result.seconds,result.reason),
        lines=lines,
    }
    if #history>12 then table.remove(history,1) end
    B.selected=#history
    cleanup()
    sceneName=nil
    B.running=false
    status("Benchmark "..result.reason..".")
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
    if sceneName then
        if arg=="stop" and not duration then B.stop()
        else B.say("Benchmark already running. Use /skycoat benchmark stop.") end
        return
    end
    return B.profiler:command(arg,duration)
end
