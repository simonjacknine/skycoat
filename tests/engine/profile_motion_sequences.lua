-- Compare native loop boundaries, independently of model samples and frame rate.
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
C.verticalBars(true)
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
local function forbidden() error("geometry, allocation, timer or deposit write during motion") end
C_Timer={After=forbidden}
local function complete(group)
    if group and group.playing then
        group.playing=false
        group.scripts.OnFinished(group)
    end
end
local function settle(row)
    complete(row.mix and row.mix.group)
    complete(row.envelope)
end

-- A package move or rename may change the variant bank, but the same lane
-- must keep both its rate stream and its position in the motif sequence.
local M=A.profileMotion
local original="Interface\\AddOns\\Example\\Media\\Drops"
local moved="Interface\\AddOns\\Example_Extra\\Media\\Drops"
local renamed="Interface\\AddOns\\Example_Extra\\Media\\Rivulets"
local function runoffTrace(key,stem,replacement)
    local view={motionSalt=6257,motionSeed=3007}
    local function bind(prefix)
        local bank={}
        for i=1,6 do bank[i]=prefix..i..".blp" end
        local layer={class="runoff",motionKey=key,phases={bank[1]},motionVariants={[bank[1]]=bank},
            loop={columns=4,rows=4,frames=16,seconds=2},
            motion={mode="continuous",speedMin=.78,speedMax=1.15,avoidRepeats=3}}
        return {owner=view,loop=layer.loop,motion=M.bind(view,layer,{})},bank
    end
    local row,bank=bind(stem)
    local events={}
    for pass=1,32 do
        if pass==17 and replacement then
            M.retire(view,row)
            row,bank=bind(replacement)
        end
        local m=row.motion
        if m.active then M.advance(row) else M.sample(row,1) end
        assert(M.asset(m,bank[1])==bank[m.index or 1],"rebound lane used a stale variant bank")
        M.present(m,M.nextVariant(m))
        events[pass]=table.concat({m.rate,m.index},"/")
    end
    return table.concat(events,"|")
end
local key="example.runoff.left"
local baseline=runoffTrace(key,original)
assert(baseline==runoffTrace(key,moved),"addon relocation changed the motion stream")
assert(baseline==runoffTrace(key,renamed),"texture rename changed the motion stream")
assert(baseline==runoffTrace(key,original,renamed),"rebind lost the motion history")
assert(baseline~=runoffTrace("example.runoff.right",original),"shared artwork synchronized distinct keys")

local function stripTrace(stem)
    local view={motionSalt=6257,motionSeed=3007}
    local layer={class="strip",frameSeconds=.125,motionKey="example.strip",phases={}}
    for i=1,8 do layer.phases[i]=stem..i..".tga" end
    local row={owner=view,frameSeconds=layer.frameSeconds,motion=M.bind(view,layer,{})}
    local steps={}
    for i=1,480 do steps[i]=M.step(row,i/60,#layer.phases) end
    return table.concat(steps,",")
end
assert(stripTrace(original)==stripTrace(renamed),"file strip timing depended on its path")

local function trace(id,power,seed,interrupt)
    local s=A.newWeatherState(seed)
    local sand=id=="sandstorm"
    local material=sand and "sand" or "snow"
    s.kind=sand and "sand" or "wind"
    s.snow,s.dust,s.coverSeed,s.surfaceC=sand and 0 or 1,sand and 1 or 0,seed,sand and 30 or -10
    s.airWind,s.wind,s.blow=power,power,sand and power or 0
    local lanes,views,deposits={},{},{}
    local function draw(view)
        assert(not view:setClass(id,power,0,false,false,true,.05,false,nil,s))
    end
    for i=2,5 do
        local key="actionbar"..i
        local parent,anchor,profile,w,h=A.resolveWeatherProfile(key)
        local view=A.newProfilePlayback(key)
        views[#views+1]=view
        assert(view:bind(parent,anchor,profile,w,h,nil,2))
        view:setClass(material,1,0,false,false,false,.1,false,nil,s)
        local before=#deposits
        for _,bank in ipairs(view.classes[material]) do
            settle(bank)
            if bank.shown then deposits[#deposits+1]={bank,bank.path,bank.texture.alpha} end
            bank.texture.SetTexture=forbidden
            if bank.mix then bank.mix.texture.SetTexture=forbidden end
            if bank.dune then bank.dune.texture.SetTexture=forbidden end
        end
        assert(#deposits>before,key.." missing "..material)
        draw(view)
        view.frame.CreateTexture,view.frame.CreateAnimationGroup=forbidden,forbidden
        for _,texture in ipairs(view.frame.textures) do
            texture.GetRect,texture.GetSize,texture.SetPoint,texture.SetSize=forbidden,forbidden,forbidden,forbidden
        end
        for index,row in ipairs(view.classes[id]) do
            settle(row)
            -- The first D01 strip contains the steady airborne stream above the bar.
            if not sand or index>1 then
                local label=key.." "..id.." "..index
                local g=row.repeatGroup
                assert(g.playing and g.scripts.OnLoop and not g.scripts.OnUpdate,label.." lacks native cadence")
                lanes[#lanes+1]={label=label,row=row,view=view,clock=0,events={},starts={},durations={},rests=0}
            end
        end
    end
    local flank=id=="snowslide" or sand
    if flank then assert(#lanes==8) end
    for pass=1,96 do
        for i=1,#lanes do
            -- Reversing dispatch order must not affect any local sequence.
            local lane=lanes[interrupt and #lanes-i+1 or i]
            local row=lane.row
            local motion,g=row.motion,row.repeatGroup
            local rate,gain,path=motion.rate,motion.gain,row.path
            assert(rate==g.rate and rate>0 and gain>=0,lane.label)
            assert(rate~=lane.lastRate,lane.label.." repeated its exact tempo")
            lane.lastRate=rate
            local start=math.floor(lane.clock*60+.5)
            local duration=g.FlipBook.duration/rate
            lane.events[pass]=table.concat({start,rate,gain,path},"/")
            assert((row.opacity or 1)==row.texture.alpha,lane.label.." stale opacity after fade")
            if pass==1 and flank then
                assert(gain==0,lane.label.." moved before settling")
            end
            if gain==0 then
                lane.rests=lane.rests+1
                assert(row.texture.alpha==0,lane.label.." skipped a visible pass")
            else
                assert(row.shown and row.texture.shown and row.texture.alpha>0,lane.label.." never left rest")
                if id=="snowdrift" or power==1 and #row.phases>1 then
                    assert(lane.lastPath~=path,lane.label.." repeated its last visible variant")
                    lane.lastPath=path
                end
                lane.starts[#lane.starts+1]=start
                lane.durations[math.floor(duration*60+.5)]=true
                lane.strength=(lane.strength or 0)+row.texture.alpha
                lane.firstGain=lane.firstGain or gain
                lane.variedGain=lane.variedGain or lane.firstGain~=gain
            end
            if interrupt and pass==17 then
                A.setProfileFlightRate(0)
                g.scripts.OnLoop(g)
                assert(not g.playing)
                A.setProfileFlightRate(2)
                assert(g.playing and g.rate==rate*2)
                A.setProfileFlightRate(1)
            end
            if interrupt then
                draw(lane.view)
                assert(motion.rate==rate and motion.gain==gain and row.path==path)
                if gain==0 then assert(row.texture.alpha==0,lane.label.." sample re-lit a skipped pass") end
            end
            lane.clock=lane.clock+duration
            local plays=g.plays
            g.scripts.OnLoop(g)
            settle(row)
            assert(g.plays==plays and g.playing,lane.label.." restarted")
        end
    end
    local seen,events,rests,strength={},{},0,0
    local earliest,latest=math.huge,0
    for _,lane in ipairs(lanes) do
        -- Float jitter alone must not qualify as a perceptible cadence change.
        local count=0
        for _ in pairs(lane.durations) do count=count+1 end
        assert(count>=8 and lane.variedGain,lane.label.." repeated an invariant motion")
        assert(lane.rests>(flank and 1 or 0),lane.label.." never took a break")
        earliest=math.min(earliest,lane.starts[1])
        latest=math.max(latest,lane.starts[1])
        local starts=table.concat(lane.starts,",")
        assert(not seen[starts],lane.label.." in lockstep with "..tostring(seen[starts]))
        seen[starts]=lane.label
        events[#events+1]=table.concat(lane.events,"|")
        rests=rests+lane.rests
        strength=strength+lane.strength
    end
    if flank then assert(latest-earliest>=15,id.." started all flanks within a quarter second") end
    if not flank and seed==6257 and power==.25 then
        assert(earliest==0 and latest>=15,id.." failed to stagger the initial gust")
    end
    for _,saved in ipairs(deposits) do
        local bank,path,alpha=unpack(saved)
        assert(bank.shown and bank.texture.shown and bank.path==path and bank.texture.alpha==alpha)
    end
    for _,view in ipairs(views) do view:bind(nil) end
    assert(s[sand and "dust" or "snow"]==1 and s.coverSeed==seed)
    return table.concat(events,"\n"),rests,strength
end

for _,class in ipairs({"snowslide","sandstorm","wind","snowdrift"}) do
    local light,quiet,weak=trace(class,.25,6257)
    assert(light==trace(class,.25,6257,true),class.." changed after pauses or repeated weather samples")
    assert(light~=trace(class,.25,6258),class.." ignored the seed")
    local _,skips,strong=trace(class,1,6257)
    assert(quiet>skips and strong>weak,class.." did not respond to weather intensity")
end
print("96 native wraps per lane: independent gusts and flanks, deterministic seeds, controls and stable deposits.")
