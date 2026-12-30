local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local M=A.profileMotion
local view={motionSalt=11,motionSeed=91}
local function lane(lo,hi)
    local layer={class="rainfilm",phases={"test"},loop={seconds=1.2},
        motion={mode="continuous",speedMin=.81,speedMax=1.19,opacityMin=lo,opacityMax=hi}}
    return {motion=M.bind(view,layer,{}),owner=view,loop=layer.loop}
end
local fast,full=lane(),lane(1,1)
assert(fast.motion.rateOnly and not full.motion.rateOnly)
for i=1,1000 do
    if i==500 then view.motionSeed=481 end
    for _,row in ipairs({fast,full}) do
        assert(M.sample(row,.7)==.7)
        M.advance(row)
    end
    for _,key in ipairs({"lastRate","draw","gain","rate","rest","leading","quiet"}) do
        assert(fast.motion[key]==full.motion[key],key)
    end
end
