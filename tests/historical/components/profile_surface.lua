local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local s=A.newState(1701)
for i=1,350 do A.advance(s,1380,"snow",3,1,.1,false) end
local chosen=1
for i,site in ipairs(s.sites.snow) do
    if site.mass>s.sites.snow[chosen].mass then chosen=i end
end
local before=s.sites.snow[chosen].mass
assert(before>.1)
local tracker=A.runtime.surfaces.tracker
local function widths(level)
    tracker:draw(s,A.runtime.light,{effekt=level,reduced=true},0,false,true)
    assert(s.sites.snow[chosen].mass==before)
    return tracker.snow[chosen].size
end
local a=widths(1)
local b=widths(2)
local c=widths(3)
assert(a<b*.85 and c>b*1.25,
    "profiles should change the footprint of snow on the tracker surface")
assert(widths(2)==b,"reselecting Balanced must restore the exact same painted deposit")
-- Count the actual drawn regions on an unobstructed tracker at identical
-- weather, phase, and brightness. An intensity change must also retire and reuse extra slots.
local scene=A.newState(1701)
scene.fall,scene.rain,scene.blow=1,1,1
local families={"flakes","drops","grains"}
local counts={{7,8,5},{8,10,6},{12,15,9}}
local opacity,peakRows,peakTextureCount={}
for _,tier in ipairs({1,2,3,1,3}) do
    tracker:draw(scene,A.runtime.light,{effekt=tier,reduced=true},0,false,true)
    for k,family in ipairs(families) do
        local rows=tracker[family]
        local count=0
        for _,r in ipairs(rows) do
            if r.alpha>0 then
                count=count+1
                assert(r.u>=.078 and r.u<=.75,"particle escaped its tracker ledge")
            end
        end
        assert(count==counts[tier][k],family.." count for tier "..tier)
        assert(not opacity[k] or opacity[k]==rows[1].alpha,family.." changed brightness")
        opacity[k]=rows[1].alpha
    end
    if tier==3 then
        local last=tracker.drops[15]
        assert(not peakRows or peakRows==last and #tracker.textures==peakTextureCount)
        peakRows,peakTextureCount=last,#tracker.textures
    end
end
print("Visual snow coverage changes across all three profiles at identical weather and material mass.")
