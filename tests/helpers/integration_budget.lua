-- Run after the subject has settled. Charge work deterministically instead
-- of comparing the host machine's Lua execution time against a WoW frame.
return function(C,A,key)
    local api,driver=SkycoatWeatherProfiles,A.profileRenderer
    assert(not C.combat and driver:isBound(key),"expected an active surface before budget checks")
    local profiler,cpu=debugprofilestop,0
    debugprofilestop=function() return cpu end

    -- Queue more work than a single frame can admit, even on a fixture
    -- with just one real surface. Idle probes need no artwork or textures.
    local probes={}
    for i=1,4 do
        probes[i]={id="budgetProbe"..i,preset="idle",getFrame=function() return nil end}
    end
    local remove=assert(api.RegisterIntegration("BudgetProbes",{
        apiVersion=1,resolveSurfaces=function() return probes end,
    }))
    C.run(.5,60)
    local bind=driver.bind
    local function layout(cost,limit)
        local calls,seen={},{}
        function driver:bind(id,...)
            local now=GetTime()
            calls[now]=(calls[now] or 0)+1
            assert(calls[now]<=limit,"layout exceeded the per-frame bind budget")
            seen[id]=(seen[id] or 0)+1
            cpu=cpu+cost
            return bind(self,id,...)
        end
        for i=1,8 do api.Invalidate(key) end
        for _,probe in ipairs(probes) do api.Invalidate(probe.id) end
        assert(not next(calls),"invalidation resolved a layout synchronously")
        C.advance(1/60)
        C.advance(0) -- The second update must share the same deadline and bind count.
        assert(calls[GetTime()]==limit,"layout did not consume the available budget")
        C.run(.5,60)
        assert(seen[key]==1 and driver:isBound(key),"subject invalidations were dropped or repeated")
        for _,probe in ipairs(probes) do assert(seen[probe.id]==1,"deferred layout lost or repeated") end
        driver.bind=bind
    end
    layout(0,3)
    layout(.75,2)
    remove()

    local weather,advance=C.weather,A.advanceWeather
    C.weather={type=2,intensity=1}
    C.command("live")
    C.run(1,60)
    local steps,price=0,0
    A.advanceWeather=function(state,minute,kind,level,gain,dt,...)
        if state==A.runtime.real and dt>0 then
            cpu=cpu+price
            steps=steps+1
        end
        return advance(state,minute,kind,level,gain,dt,...)
    end
    local function backlog(cost,limit)
        steps,price=0,cost
        C.clock=C.clock+24
        C.event("WEATHER_CHANGED")
        assert(steps==limit and A.liveWorkPending(),"expected "..limit.." live weather steps, got "..steps)
        C.advance(0)
        assert(steps==limit,"the event and tick spent separate budgets at one timestamp")
        steps=0
        C.advance(1/60)
        assert(steps==limit and A.liveWorkPending(),"expected "..limit.." deferred weather steps, got "..steps)
        price=.04
        for i=1,25 do
            C.advance(1/60)
            if not A.liveWorkPending() then return end
        end
        error("deferred weather did not drain")
    end
    -- Match frame_deadline.lua's 0.4 ms steps and also hit each limit exactly.
    backlog(.4,4)
    backlog(.1,15) -- 1.5 ms
    C.combat=true
    C.event("PLAYER_REGEN_DISABLED")
    backlog(.4,2)
    backlog(.1,8) -- 0.8 ms in combat
    C.combat=false
    C.event("PLAYER_REGEN_ENABLED")
    A.advanceWeather,C.weather,debugprofilestop=advance,weather,profiler
    C.advance(1/60)
    C.command("test night snow heavy")
    C.run(.5,60)
    assert(driver:isBound(key),"budget checks lost the active surface")
end
