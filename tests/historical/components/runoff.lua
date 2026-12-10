local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
assert(type(A.advanceRunoff)=="function","the contour has no material transport")
local function air(k,wind)
    local s=A.newState(1729)
    A.advance(s,1170,k,3,1,0)
    s.fall=k=="snow" and 1 or 0
    s.rain=k=="rain" and 1 or 0
    s.cold=k=="snow" and 1 or 0
    s.wind,s.windX=.9,wind or .8
    return s
end
local function run(s,seconds,sun)
    for i=1,math.floor(seconds*20+.5) do A.advanceRunoff(s,.05,sun or 0) end
end

local snow=air("snow")
run(snow,1)
local left,right=unpack(snow.runoff.actionbar)
assert(left.bank>0 and right.bank>left.bank*1.35,"wind must pack the sheltered corner first")
assert(#right.packets==0 and right.footSnow==0,"snow must collect before shedding")
local reversed=air("snow",-.8)
run(reversed,1)
assert(reversed.runoff.actionbar[1].bank>reversed.runoff.actionbar[2].bank*1.35)
local round=snow.runoff.minimap[2]
local released,moving,overlap=false,false,false
local positions={}
for i=1,700 do
    local previous=round.bank
    A.advanceRunoff(snow,.05,0)
    local inFlight=0
    for _,packet in ipairs(round.packets) do
        if packet.snow>.015 then
            local p=positions[packet.serial]
            if p then
                assert(packet.p>=p and packet.p-p<.09)
                if packet.p>.23 and packet.p<.85 and packet.p>p then moving=true end
            end
            positions[packet.serial]=packet.p; inFlight=inFlight+1
        end
    end
    if inFlight>=2 then overlap=true end
    if round.bank<previous-.04 and inFlight>0 then released=true end
end
assert(released and moving and overlap and round.footSnow>0,"rounded rim must carry successive pieces downhill")

local wet=air("rain")
run(wet,.65)
local corner=wet.runoff.actionbar[1]
assert(corner.pool==0,"rain must travel from the collecting lip to the basin")
run(wet,18)
assert(corner.pool>.18 and #corner.packets>0)
local wetShape=corner.poolSeed
wet.rain=0; wet.cold=1
run(wet,18)
assert(corner.glaze>.12 and corner.pool<corner.glaze*.18 and corner.poolSeed==wetShape)
local recovered=A.restoreState(A.saveState(wet),99)
local copy=recovered.runoff.actionbar[1]
assert(copy.poolSeed==wetShape and copy.glaze==corner.glaze and copy.pool==corner.pool)
recovered.cold=0; run(recovered,5,1)
assert(copy.glaze<corner.glaze*.78 and copy.pool>corner.pool+.035 and copy.poolSeed==wetShape)
assert(corner.glaze>.12,"saved material must not share live buffers")
print("Leeward catch, mass-triggered release, continuous downhill travel, basin freeze and thaw passed")
