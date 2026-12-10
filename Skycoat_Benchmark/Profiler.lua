local _, B = ...
local A,wrapDriver,context,say,beginPreview=Skycoat_RegisterBenchmark(B)
B.beginPreview=beginPreview
B.say=say
local R=A.runtime

local frameBucketMs,frameBucketCount,longFrameMs=.25,1000,1000/30
local nativeCounters={"CountTimeOver1Ms","CountTimeOver5Ms"}
local nativeMetrics={"RecentAverageTime","SessionAverageTime","PeakTime",nativeCounters[1],nativeCounters[2]}
local detailCounters={"New textures","SetPoint","SetSize","Edge vertex offsets","Effect texture assignments","Changed layouts","Tracker snowfall updates",
    "Snowfall starts","Snowfall skipped starts","Profile resolutions","Profile model samples",
    "Profile playback updates","Profile texture assignments"}

local function clock()
    if type(GetTimePreciseSec)=="function" then return function() return GetTimePreciseSec()*1000 end end
    if type(debugprofilestop)=="function" then return debugprofilestop end
end

local function addonCounter(name,update,read)
    if type(update)~="function" or type(read)~="function" or not pcall(update) then return end
    local ok,value=pcall(read,name)
    if ok and A.finite(value) and value>=0 then return value end
end

local function scriptProfiling()
    local query=C_CVar and C_CVar.GetCVarBool or GetCVarBool
    if type(query)~="function" then return false end
    local ok,enabled=pcall(query,"scriptProfile")
    return ok and (not issecretvalue or not issecretvalue(enabled)) and enabled==true
end

local function nativeSnapshot(addonName)
    local profiler=C_AddOnProfiler
    local metrics=Enum and Enum.AddOnProfilerMetric
    local values={}
    if scriptProfiling() then
        values.cpuMs=addonCounter(addonName,UpdateAddOnCPUUsage,GetAddOnCPUUsage)
    end
    values.memoryKiB=addonCounter(addonName,UpdateAddOnMemoryUsage,GetAddOnMemoryUsage)
    if not (profiler and profiler.GetAddOnMetric and metrics) then return values end
    for _,key in ipairs(nativeMetrics) do
        if metrics[key]~=nil then
            local ok,value=pcall(profiler.GetAddOnMetric,addonName,metrics[key])
            if ok and A.finite(value) and value>=0 then values[key]=value end
        end
    end
    return values
end

local function reportResources(result,say)
    local start,finish=result.nativeStart,result.native
    if start.cpuMs and finish.cpuMs and finish.cpuMs>=start.cpuMs then
        local delta=finish.cpuMs-start.cpuMs
        local rate=result.renderedFrames>0 and ("%.3f ms/frame (%d observed frames)"):format(delta/result.renderedFrames,result.renderedFrames)
            or "ms/frame unavailable"
        say(("WoW Skycoat CPU in window · %.3f ms · %s"):format(delta,rate))
    else
        say("WoW Skycoat CPU in window · unavailable")
    end
    if start.memoryKiB and finish.memoryKiB then
        local delta=finish.memoryKiB-start.memoryKiB
        local rate=result.seconds>0 and ("%+.2f KiB/s"):format(delta/result.seconds) or "KiB/s unavailable"
        say(("WoW Skycoat memory · net retained change %+.2f KiB · %s (includes garbage collection)"):format(delta,rate))
    else
        say("WoW Skycoat memory · unavailable")
    end
end

local function statsFor(stats,name)
    local entry=stats[name]
    if not entry then
        entry={count=0,total=0,peak=0}
        stats[name]=entry
    end
    return entry
end

local function record(stats,elapsed,...)
    if elapsed>=0 then
        stats.total=stats.total+elapsed
        stats.count=stats.count+1
        stats.peak=math.max(stats.peak,elapsed)
    end
    return ...
end

local function measured(stats,now,start,...)
    return record(stats,now()-start,...)
end

local function sortedKeys(entries)
    local keys={}
    for key in pairs(entries) do keys[#keys+1]=key end
    table.sort(keys)
    return keys
end

local function frameP95(result)
    if result.frames==0 then return "unavailable" end
    local rank=math.ceil(result.frames*.95)
    local observed=0
    for i=1,frameBucketCount do
        observed=observed+result.histogram[i]
        if observed>=rank then return ("%.2f ms"):format(i*frameBucketMs) end
    end
    return (">%.2f ms"):format(frameBucketCount*frameBucketMs)
end

local function trackerAtStart()
    local edge=R.edges.tracker
    if not edge.active or not edge.frame:IsVisible() then return "not visible" end
    local instance=edge.snowfallInstance
    if not instance then return "no pilot instance (legacy path or no active snowfall)" end
    if instance.mode=="native" then
        for _,sprite in pairs(edge.pool.flakes or {}) do
            if sprite.snowLease then return "native animation active" end
        end
        return "native selected, no active native flight at this sample"
    end
    return "Lua pilot active"
end

local function newBenchmark(addonName)
    local benchmark={}
    local frame=CreateFrame("Frame")
    local run,last
    local build=C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName,"Version")

    function benchmark:wrap(name,fn)
        local stats=statsFor(run.stats,name)
        local now=run.clock
        return function(...)
            return measured(stats,now,now(),fn(...))
        end
    end

    function benchmark:watch(name,owner,key)
        local inherited=rawget(owner,key)
        local wrapper=self:wrap(name,owner[key])
        owner[key]=wrapper
        run.restore[#run.restore+1]=function()
            if owner[key]==wrapper then owner[key]=inherited end
        end
    end

    local function finishRoot(active,name,start,ok,...)
        local elapsed=active.clock()-start
        active.insideRoot=false
        record(active.rootTotal,elapsed)
        record(statsFor(active.roots,name),elapsed)
        if not ok then error((...),0) end
        return ...
    end

    local function measureRoot(name,fn,...)
        local active=run
        if not active or active.insideRoot then return fn(...) end
        active.insideRoot=true
        return finishRoot(active,name,active.clock(),pcall(fn,...))
    end

    local function count(name,amount)
        run.counters[name]=(run.counters[name] or 0)+(amount or 1)
    end

    local function samplePeak(name,value)
        run.peaks[name]=math.max(run.peaks[name] or 0,value)
    end

    local function report(result,say)
        local seconds=result.seconds
        say(("Benchmark %s · %.1f s · %s · %s"):format(result.reason,seconds,result.mode,result.context))
        say("Quest tracker at start · "..result.tracker)
        reportResources(result,say)
        if seconds<=0 then say("No elapsed measurement time."); return end
        local fps=result.sampledMs>0 and result.frames*1000/result.sampledMs or 0
        say(("Rendered-frame samples %d · %.1f FPS · p95 %s · longest sampled frame %.2f ms · long frames (>%.2f ms) %d · overflow %d")
            :format(result.frames,fps,frameP95(result),result.framePeak,longFrameMs,result.longFrames,result.overflow))
        local function reportTime(name,stats)
            say(("%s · %d calls · %.3f ms/s · %.3f ms/call · max %.3f ms")
                :format(name,stats.count,stats.total/seconds,stats.count>0 and stats.total/stats.count or 0,stats.peak))
        end
        reportTime("Skycoat total (outermost callbacks)",result.rootTotal)
        if result.rootTotal.count==0 then say("No measured Skycoat calls.") end
        for _,name in ipairs(sortedKeys(result.roots)) do reportTime(name,result.roots[name]) end
        if result.mode=="detail" then
            say("Detail timings are inclusive.")
            for _,name in ipairs(sortedKeys(result.stats)) do
                local stats=result.stats[name]
                if stats.count>0 then reportTime(name,stats) end
            end
            for _,name in ipairs(sortedKeys(result.counters)) do
                local value=result.counters[name]
                say(("%s · %d · %.2f/s"):format(name,value,value/seconds))
            end
            for _,name in ipairs(sortedKeys(result.peaks)) do
                say(("%s · peak %d"):format(name,result.peaks[name]))
            end
        end
        local update=result.roots.OnUpdate
        if update and result.frames>0 then
            say(("Skycoat OnUpdate · %.3f ms per sampled frame (including idle frames)")
                :format(update.total/result.frames))
        end
        local native=result.native
        local function ms(key)
            return native[key] and ("%.3f ms"):format(native[key]) or "unavailable"
        end
        say(("WoW at end · recent %s · session average %s · session peak %s")
            :format(ms("RecentAverageTime"),ms("SessionAverageTime"),ms("PeakTime")))
        local function delta(key)
            local start,finish=result.nativeStart[key],native[key]
            if not start or not finish or finish<start then return "unavailable" end
            return tostring(finish-start)
        end
        say(("WoW ticks in window · >1 ms %s · >5 ms %s")
            :format(delta(nativeCounters[1]),delta(nativeCounters[2])))
    end

    function benchmark:stop(reason)
        if not run then return false end
        local finished=run
        finished.seconds=GetTime()-finished.started
        finished.reason=reason
        run=nil
        A.measureBenchmarkRoot=nil
        A.countBenchmark=nil
        A.sampleBenchmarkPeak=nil
        frame:SetScript("OnUpdate",nil)
        frame:UnregisterEvent("PLAYER_LEAVING_WORLD")
        finished.native=nativeSnapshot(addonName)
        for i=#finished.restore,1,-1 do finished.restore[i]() end
        finished.restore=nil
        last=finished
        local lines={}
        report(finished,function(line) lines[#lines+1]=line end)
        if not finished.fromMenu then
            for _,line in ipairs(lines) do say(line) end
        end
        B.completed(finished,lines)
        return true
    end

    frame:SetScript("OnEvent",function() benchmark:stop("interrupted by loading screen") end)

    function benchmark:command(arg,duration,fromMenu)
        if arg=="report" and not duration then
            if last then report(last,say) else say("No completed benchmark in this session.") end
            return
        elseif arg=="stop" and not duration then
            if not self:stop("stopped early") then say("No benchmark running.") end
            return
        end
        local detail=arg=="detail"
        local number=detail and duration or (not detail and arg or nil)
        local seconds=number==nil and 30 or tonumber(number)
        if (duration and not detail) or not A.finite(seconds) or seconds%1~=0 or seconds<5 or seconds>120 then
            say("Usage: /skycoat benchmark [5–120|detail [5–120]|stop|report]")
            return
        end
        if run then say("Benchmark already running. Use /skycoat benchmark stop."); return end
        local now=clock()
        if not now then say("Client profiling clock unavailable."); return end
        local histogram={}
        for i=1,frameBucketCount do histogram[i]=0 end
        run={clock=now,stats={},restore={},roots={},rootTotal={count=0,total=0,peak=0},counters={},peaks={},
            frames=0,renderedFrames=0,sampledMs=0,framePeak=0,longFrames=0,overflow=0,histogram=histogram,
            context=context(),tracker=trackerAtStart(),fromMenu=fromMenu,mode=detail and "detail" or "lightweight"}
        if build then run.context=run.context.." · build "..build end
        A.measureBenchmarkRoot=measureRoot
        if detail then
            for _,name in ipairs(detailCounters) do run.counters[name]=0 end
            run.peaks["Visible tracker flakes"]=0
            A.countBenchmark=count
            A.sampleBenchmarkPeak=samplePeak
        end
        local restore,sample=B.install(self,detail)
        run.restore[#run.restore+1]=restore
        run.nativeStart=nativeSnapshot(addonName)
        run.started=GetTime()
        frame:RegisterEvent("PLAYER_LEAVING_WORLD")
        frame:SetScript("OnUpdate",function(_,elapsed)
            if sample then sample() end
            if run.renderedFrames>0 and A.finite(elapsed) and elapsed>0 then
                local ms=elapsed*1000
                local bucket=math.ceil(ms/frameBucketMs)
                if bucket<=frameBucketCount then run.histogram[bucket]=run.histogram[bucket]+1
                else run.overflow=run.overflow+1 end
                run.frames=run.frames+1
                run.sampledMs=run.sampledMs+ms
                run.framePeak=math.max(run.framePeak,ms)
                if ms>longFrameMs then run.longFrames=run.longFrames+1 end
            end
            run.renderedFrames=run.renderedFrames+1
            if GetTime()-run.started+.000001>=seconds then self:stop("finished") end
        end)
        local message=("Benchmark started for %d s · %s · %s"):format(seconds,run.mode,run.context)
        if not fromMenu then say(message) end
        B.started(message)
        return true
    end

    return benchmark
end

local function sampleVisibleRegions()
    local visible=A.profileRenderer:visibleRegionCount()
    for _,surface in pairs(R.surfaces) do
        if surface.active and surface.frame:IsVisible() then
            for _,layer in pairs(surface.layers) do
                for i=1,layer.allocated do
                    if layer[i].alpha>0 then visible=visible+1 end
                end
            end
        end
    end
    for _,edge in pairs(R.edges) do
        if edge.active and edge.frame:IsVisible() then
            local contactVisible=edge.contactFrame and edge.contactFrame:IsVisible()
            for _,group in pairs(edge.pool) do
                for _,sprite in pairs(group) do
                    if sprite.shown and (sprite.owner~=edge.contactFrame or contactVisible) then visible=visible+1 end
                end
            end
        end
    end
    A.sampleBenchmarkPeak("Visible effect regions",visible)
end
function B.install(profiler,detail)
    local restore=wrapDriver(profiler,detail)
    if detail then
        A.seedAdapterBenchmarkCounters(A.countBenchmark)
        profiler:watch("Brush input",A,"pollBrush")
        profiler:watch("Profile playback",A.profileRenderer,"update")
        profiler:watch("Profile bindings",A,"resolveWeatherProfile")
        profiler:watch("Inspect UI",A,"inspectUI")
        profiler:watch("Resolve edges",A,"resolveEdges")
        profiler:watch("Material simulation",A,"advance")
        profiler:watch("Runoff simulation",A,"advanceRunoff")
        profiler:watch("Edge snowfall",A,"drawEdgeSnowfall")
        for id,definition in pairs(A.effects or {}) do profiler:watch("Effect "..id,definition,"update") end
        for key,surface in pairs(R.surfaces) do profiler:watch("Surface "..key,surface,"draw") end
        for key,edge in pairs(R.edges) do profiler:watch("Edge "..key,edge,"draw") end
    end
    return restore,detail and sampleVisibleRegions or nil
end

B.profiler=newBenchmark("Skycoat")
B.clockAvailable=function() return clock()~=nil end
