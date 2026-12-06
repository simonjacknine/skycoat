local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local edge=A.runtime.edges.actionbar
local light,opts={},{effekt=2,reduced=false}
A.mixLight(light,720,true)
local state=A.newState(1701)
local clone
local function step(s) A.advance(s,720,"snow",1,1,.2,true,-8) end
local function shown(family,i)
    local q=edge.pool[family] and edge.pool[family][i]
    return q and q.shown and q
end
local releases,slabs={},{}
local cycles,sawSlide,sawDrop,otherLoaded=0,false,false,false
local bankX={}
for tick=1,1150 do
    step(state)
    local cap=state.sites.snow[1]
    if clone then
        step(clone)
        local copy=clone.sites.snow[1]
        assert(copy.mass==cap.mass and copy.shape==cap.shape and copy.nextShape==cap.nextShape
            and copy.loadedFor==cap.loadedFor and copy.shedRemaining==cap.shedRemaining)
    end
    edge:draw(state,light,opts,tick*.2,false)
    local bank=shown("bank",1)
    if bank and cap.mass>.14 and not cap.shedRemaining then
        bankX[cap.shape]=bankX[cap.shape] or bank.x
    end
    if cap.shedRemaining then
        if not releases[cap.shape] then
            cycles=cycles+1
            releases[cap.shape]=true
            for i=2,A.slots do
                local other=state.sites.snow[i]
                if other.mass>.15 and not other.shedRemaining then otherLoaded=true end
            end
        end
        if bank and math.abs(A.snowSlide(cap))>2 then
            local x=bank.x
            opts.reduced=true; edge:draw(state,light,opts,tick*.2,false)
            local still=shown("bank",1)
            if still and math.abs(x-still.x)>1 then sawSlide=true end
            opts.reduced=false
            if not clone then clone=A.restoreState(A.saveState(state),99) end
        end
    end
    local c=state.runoff.actionbar[1]
    for j,b in ipairs(c.packets) do
        local moving=shown("sliding",j)
        if b.snow>.25 and b.p>.02 and moving and moving.routeID==1 then slabs[b.shape]=true end
    end
    if c.solidDrop and not c.iceDrop and c.dropP>.1 and shown("overflow",1) then sawDrop=true end
end
local locations,total={},0
for _,x in pairs(bankX) do locations[#locations+1]=x end
table.sort(locations)
for _ in pairs(slabs) do total=total+1 end
assert(cycles>=2 and #locations>=3 and locations[#locations]-locations[1]>2,
    "light snow must repeatedly rebuild the cleared patch at a different visible position")
assert(sawSlide and sawDrop and total>=2 and otherLoaded and clone,
    "staggered releases must visibly creep, travel and fall off the lip")
print("Repeated light-snow shedding, distinct rebuilt footprints, falling slabs and mid-slide reload passed")
