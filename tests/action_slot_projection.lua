local C=dofile("tests/client.lua")
local A=C.load()

-- These maps show native button numbers as seen on screen, top row first.
-- Scan the map from each side independently of the adapter's placement math.
local function check(horizontal,count,map,padding,framed)
    local columns,rows=#map[1],#map
    local grid=assert(A.compileSlotGrid({},horizontal,count,columns,rows,padding,framed))
    local edges={top={},left={},right={}}
    local function expect(bits,side,index,want)
        local got=edges[side][index]
        if got~=want then
            error(("%dx%d, %d buttons, mask %03x: %s[%d] expected %s, got %s"):format(
                columns,rows,count,bits,side,index,tostring(want),tostring(got)))
        end
    end
    -- Reuse the output through the final all-hidden pattern to catch stale edges.
    for bits=4095,0,-1 do
        A.projectSlotGrid(grid,bits,edges)
        local function occupied(x,y)
            local slot=map[y][x]
            return slot<=count and math.floor(bits/2^(slot-1))%2==1
        end
        for x=1,columns do
            local top=false
            for y=1,rows do
                if occupied(x,y) then top=y-1; break end
            end
            expect(bits,"top",x,top)
        end
        for y=1,rows do
            local left,right=false,false
            for x=1,columns do
                if occupied(x,y) then left=x-1; break end
            end
            for x=columns,1,-1 do
                if occupied(x,y) then right=x-1; break end
            end
            expect(bits,"left",y,left)
            expect(bits,"right",y,right)
        end
    end
end

check(true,12,{{1,2,3,4,5,6,7,8,9,10,11,12}},2,false)
check(false,12,{{1},{2},{3},{4},{5},{6},{7},{8},{9},{10},{11},{12}},2,false)
-- The same square bounds can have two different native index orders.
check(true,9,{{7,8,9},{4,5,6},{1,2,3}},10,false)
check(false,9,{{1,4,7},{2,5,8},{3,6,9}},10,false)
-- Removing 11 or 12 shortens the upper row or the rightmost column.
-- Even masks with high bits set must leave those unconfigured cells empty.
local horizontal={{9,10,11,12},{5,6,7,8},{1,2,3,4}}
local vertical={{1,5,9},{2,6,10},{3,7,11},{4,8,12}}
for count=10,12 do
    check(true,count,horizontal,7,count==11)
    check(false,count,vertical,7,count==11)
end
print("All 4,096 slot masks project onto the visible edges of straight, multi-line and stepped bars.")
