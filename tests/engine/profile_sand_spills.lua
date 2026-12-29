-- Wind is continuous, but a whole surface must sometimes have no falling grains.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
dofile("tests/fixtures/tracker_fixture.lua")(C,8268353)

local function trace(key,seed,power)
    local host,anchor,profile,w,h=A.resolveWeatherProfile(key)
    local view=A.newProfilePlayback(key)
    assert(view:bind(host,anchor,profile,w,h,nil,2))
    local air,spill=unpack(view.classes.sandstorm)
    assert(spill and spill.loop.gust and spill.loop.support=="sand",key.." has no independent spill")
    assert(not air.motion.burst and air.repeatGroup~=spill.repeatGroup)
    local bank=view.classes.sand[1]
    local state={seed=seed,dust=1,snow=0}
    local function draw()
        assert(not view:setClass("sandstorm",power,0,false,false,true,nil,nil,nil,state))
    end
    state.dust=1/8
    draw()
    assert(air.shown and not spill.shown)
    state.dust=1
    view:setClass("sand",1,0,false,false,false,nil,nil,nil,state)
    draw()
    local clock=spill.repeatGroup
    local loop=clock.scripts.OnLoop
    local path,deposit=air.path,bank.path
    local seen,events,last,order={},{},nil,{}
    assert(clock.playing and spill.texture.alpha==0 and not clock.scripts.OnUpdate)
    for i=1,96 do
        -- Sampling the weather or wrapping the wind never advances the spill.
        local rate,gain,asset=clock.rate,spill.texture.alpha,spill.path
        air.repeatGroup.scripts.OnLoop()
        draw()
        assert(air.path==path and air.texture.alpha>0 and air.repeatGroup.plays==1)
        assert(bank.shown and bank.path==deposit and state.dust==1)
        assert(clock.rate==rate and spill.texture.alpha==gain and spill.path==asset)
        local seconds=clock.FlipBook.duration/rate
        if gain>0 then
            assert(last~=asset and not spill.motion.rest,"repeated release motif")
            local pick=spill.motion.index
            if last then assert((pick-seen[last])%3~=0,"same contact in different take") end
            order[#order+1]=asset
            for size=2,3 do
                local n=#order
                if n>=2*size then
                    assert(table.concat(order,",",n-size+1,n)~=table.concat(order,",",n-2*size+1,n-size),
                        key.." repeated a block of "..size.." releases")
                end
            end
            seen[asset],last=pick,asset
            loop()
            assert(spill.motion.rest and spill.texture.alpha==0,"no whole-surface rest")
        else
            assert(spill.motion.rest and seconds>=.4)
            if last then assert(seconds>=.85,"imperceptible pause") end
            loop()
            assert(spill.texture.alpha>0)
        end
        events[i]=table.concat({seconds,gain,asset},"/")
        assert(clock.plays==1)
    end
    for _,asset in ipairs(spill.phases) do assert(seen[asset]) end
    state.snow=1
    draw()
    assert(not spill.shown and not clock.playing and air.shown)
    state.sandOnTop=true
    draw()
    assert(spill.shown and spill.texture.alpha==0)
    view:clearClass("sandstorm")
    assert(not clock.playing and not air.shown and bank.shown)
    view:bind(nil)
    return table.concat(events,"|")
end
for _,key in ipairs({"player","target","minimap","minimapHeader","tracker"}) do
    for _,amount in ipairs({.53,1}) do
        local first=trace(key,6257,amount)
        assert(first==trace(key,6257,amount) and first~=trace(key,6258,amount))
    end
end
print("Seeded sand releases change motifs and rest while the wind keeps playing.")
