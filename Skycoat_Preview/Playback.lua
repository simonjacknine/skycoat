local addon, P = ...

P.scenarios={
    demo=P.demoScene, schmelze=P.thawScene, schmiede=P.forgeScene,
    klimawechsel=P.ambientScene, sandsturm=P.sandScene, material=P.materialScene,
    lang=P.longScene, kanten=P.contourScene, loop=P.loopScene,
}
local simulationSpeeds={demo=3,schmelze=3,lang=1.5}

function P.sceneAt(R,t)
    if R.mode=="test" then
        local src=R.manual
        return src.minute,src.kind,src.level,1,src.day,src.thermal,src.place,src.ambient,src.power
    end
    return P.scenarios[R.mode](t,R.sim.seed)
end

function P.presentationTime(R,now)
    if R.mode~="demo" then return R.modelPlay end
    if R.previewAsleep then return R.scenePlay end
    return R.scenePlay+math.max(0,now-R.playAt)
end

function P.loopPosition(clock)
    local cycle=math.floor((clock+.000001)/P.period.loop)
    return math.max(0,clock-cycle*P.period.loop),cycle
end

local function sampleLoop(state,t,dt,advanceWeather)
    local minute,kind,level,rain=P.loopScene(t)
    advanceWeather(state,minute,kind,level,rain,dt)
    state.rain,state.wind,state.mist,state.wet=P.loopRainPose(t,rain)
    -- This five-second recording has a fixed 62% peak and no warm-up.
    state.airWind=P.levelPower(1)*P.smooth((state.rain-.5)/(P.levelPower(2)-.5))
    state.windX=state.wind*state.windBearing
end

function P.start(R,advanceWeather)
    if R.mode=="loop" then
        sampleLoop(R.sim,0,0,advanceWeather)
    else
        local m,k,n,g,day,thermal,_,ambient,power=P.sceneAt(R,0)
        advanceWeather(R.sim,m,k,n,g,0,day,thermal,ambient,power)
    end
end

function P.manual(R,now,advanceWeather,m,k,n,thermal,place,base,humidity,power)
    if R.mode~="test" then
        R.ticks,R.play,R.modelPlay,R.scenePlay=0,0,0,0
        R.playAt=now
    end
    R.mode="test"
    local t=R.manual
    t.minute,t.kind,t.level,t.thermal,t.place,t.power=m,k,n,thermal,place,power
    t.zoneAmbient,t.humidityOverride=base,humidity
    t.ambient=humidity and {humidity=humidity,sand=base and base.sand or 0,fog=base and base.fog} or base
    if R.simulationRate>0 or not R.sim.kind then advanceWeather(R.sim,m,k,n,1,0,nil,thermal,t.ambient,power) end
end

function P.advance(R,now,advanceWeather)
    local elapsed=math.max(0,now-R.playAt)
    R.playAt=now
    local playElapsed=elapsed
    -- The analytic loop is seekable. Other demos resume at the suspended tick.
    if elapsed>2 and R.mode~="loop" then elapsed=0 end
    local previousModel=R.modelPlay
    R.scenePlay=R.scenePlay+(R.mode=="demo" and playElapsed or elapsed)
    R.play=R.play+playElapsed*R.effectRate
    local rate=R.simulationRate
    R.modelPlay=R.modelPlay+elapsed*rate
    local finish=math.floor(R.modelPlay*20+.000001)
    if R.mode=="loop" then
        if finish~=R.ticks then sampleLoop(R.sim,finish/20,(finish-R.ticks)/20,advanceWeather) end
        R.ticks=finish
        return R.sim
    end
    -- Sample scripted weather at a fixed 20 Hz in simulation time.
    local dt=(simulationSpeeds[R.mode] or 1)/20
    for i=R.ticks+1,finish do
        local sample=(i-.5)/20
        if R.mode=="demo" then sample=R.scenePlay-elapsed+(sample-previousModel)/rate end
        local minute,kind,level,gain,day,thermal,_,ambient,power=P.sceneAt(R,sample)
        advanceWeather(R.sim,minute,kind,level,gain,dt,day,thermal,ambient,power)
    end
    R.ticks=finish
    return R.sim
end

SkycoatWeatherProfiles.RegisterPreview(addon,1,P)
