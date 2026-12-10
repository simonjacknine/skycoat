local C=dofile("tests/client.lua")
local A=dofile("tests/historical/contour_fixture.lua")(C)
local s=A.newState(1729)
A.advance(s,720,"rain",3,1,0,true,12)
s.rain,s.fall,s.runoffActive=1,0,1
local function advance(n)
    for i=1,n do A.advanceRunoff(s,.125,.3,0,0) end
end
advance(1200)
collectgarbage("collect")
collectgarbage("stop")
advance(3)
local before=collectgarbage("count")
advance(512)
local delta=collectgarbage("count")-before
collectgarbage("restart")
assert(s.runoff.tracker[1].serial>20,"test did not generate and land real packets")
assert(delta<1,("512 warmed runoff ticks allocated %.2f KiB"):format(delta))
for i=1,500 do
    A.advanceRunoff(s,.2,.3,0,0)
    local b=s.runoff.tracker[1].packets[1]
    if b then A.displace(s,"tracker","outer","packetWater",1,1,b.serial) end
end
local saved=A.saveState(s)
assert(not saved.runoffStep and not saved.runoff.tracker[1].packetPool)
print(("512 active runoff ticks, packet reuse and independent saves: %.2f KiB."):format(delta))
