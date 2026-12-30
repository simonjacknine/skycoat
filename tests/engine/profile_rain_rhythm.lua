-- Advance native FlipBook boundaries, independently of the model sample rate.
local _,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local parent,anchor,profile,w,h=A.resolveWeatherProfile("player")
local function run(seed,key,scale)
    local p=A.newProfilePlayback(key)
    assert(p:bind(parent,anchor,profile,w*scale,h*scale,nil,3))
    local function draw(amount)
        assert(not p:setClass("runoff",amount,0,false,false,true,nil,nil,nil,{seed=seed}))
    end
    draw(1)
    local tracks,ends,seen={},{},{}
    for _,row in ipairs(p.classes.runoff) do
        if row.path:find("PlayerR04",1,true) then
            local g=row.repeatGroup
            assert(g.playing and g.looping=="REPEAT" and g.scripts.OnLoop and not g.scripts.OnUpdate)
            assert(not seen[g.rate],"outlets started in lockstep")
            seen[g.rate]=true
            ends[row]=g.FlipBook.duration/g.rate
            tracks[#tracks+1]=row
        end
    end
    assert(#tracks==11)
    local history,quiet,release={},0,0
    local function noGeometry() error("running rain rewrote geometry, texture or UVs") end
    for _,row in ipairs(tracks) do
        local t=row.texture
        t.SetTexture,t.SetPoint,t.SetSize,t.ClearAllPoints=noGeometry,noGeometry,noGeometry,noGeometry
    end
    -- At the former 2.5 s boundary the whole frame used to be identical.
    for sample=1,120 do
        local now=sample*2.5
        local cells={}
        for i,row in ipairs(tracks) do
            local g=row.repeatGroup
            local book=g.FlipBook
            local uv=row.texture.SetTexCoord
            row.texture.SetTexCoord=noGeometry
            while ends[row]<=now do
                local previous=g.rate
                local resting=row.motion.rest
                g.scripts.OnLoop(g)
                assert(g.rate>0 and g.rate~=previous and g.plays==1)
                if row.motion.rest then
                    assert(row.loop.pulse and not resting and row.texture.alpha==0)
                    quiet=quiet+1
                    -- A weather tick must not re-light a resting lane.
                    draw(.375)
                    assert(row.texture.alpha==0)
                    draw(1)
                elseif resting then
                    assert(row.texture.alpha==1)
                    release=release+1
                end
                ends[row]=ends[row]+book.duration/g.rate
            end
            row.texture.SetTexCoord=uv
            cells[i]=row.motion.rest and "-" or math.floor((1-(ends[row]-now)*g.rate/book.duration)*book.frames)
        end
        local picture=table.concat(cells,",")
        assert(picture~=history[sample-1],"whole drip pattern repeated")
        history[sample]=picture
    end
    assert(quiet>0 and release>0)
    local row=tracks[2]
    local g=row.repeatGroup
    local callback,drawIndex,rate=g.scripts.OnLoop,row.motion.draw,g.rate
    A.setProfileFlightRate(0)
    callback(g)
    assert(not g.playing and row.motion.draw==drawIndex)
    A.setProfileFlightRate(2)
    assert(g.playing and g.rate==2*rate and row.motion.draw==drawIndex)
    A.setProfileFlightRate(1)
    draw(0)
    callback(g)
    assert(not g.playing and not row.shown and not row.motion.active and row.motion.draw==drawIndex)
    p:bind(nil)
    assert(not g.scripts.OnLoop and not row.motion)
    return table.concat(history,"|")
end
local same=run(6257,"player",1)
assert(same==run(6257,"player",.75))
assert(same~=run(6258,"player",1))
assert(same~=run(6257,"target",1))
print("Independent runoff clocks, rest boundaries, stable scaling, pause and cleanup verified.")
