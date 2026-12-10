local A={}
for _,name in ipairs({"Live","Scene","Model","ContourModel","Runoff"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end
local jungle={humidity=.92,sand=0}
local crater={humidity=.95,sand=0}
local desert={humidity=.16,sand=1}
local function tick(s,air,place,kind,level,dt)
    A.advance(s,780,kind or "clear",level,1,dt or .1,true,air,place)
end
local function run(s,seconds,air,place,kind,level)
    for i=1,math.floor(seconds*10+.5) do tick(s,air,place,kind,level) end
end

local damp=A.newState(517)
run(damp,45,32,jungle)
assert((damp.condensation or 0)>.35 and damp.wet>.025,
    "warm, humid air should sustain local condensation on an edge after its temperature settles")
assert(damp.kind=="clear" and damp.rain==0 and damp.fall==0 and damp.blow==0 and damp.mist==0)
assert(damp.steam==0,"a sheltered edge collecting atmospheric water must not continually steam")
local degrees,previousShape,film=damp.surfaceC,damp.sites.wet[1].shape,damp.condensation
tick(damp,32,desert)
assert(damp.surfaceC>=degrees and damp.condensation<film and damp.condensation>film*.85
    and damp.sites.wet[1].shape==previousShape,"leaving damp air should retain the existing film")
run(damp,120,32,desert)
assert(damp.condensation==0 and damp.wet<.005)

for _,probe in ipairs({{42,desert},{-12,jungle},{16,{humidity=.42}},{32,nil},{"cold",jungle}}) do
    local s=A.newState(517)
    run(s,35,probe[1],probe[2])
    assert(s.condensation==0 and s.wet==0 and s.steam==0)
end
for _,probe in ipairs({false,"mild"}) do
    local s=A.newState(517)
    run(s,35,probe or nil,jungle)
    assert(s.condensation>.15 and s.wet>0 and s.surfaceC==nil,
        "explicit humidity must work in the temperate manual model without inventing measured degrees")
end
local cool,hot=A.newState(413),A.newState(413)
run(cool,60,17,nil); run(hot,60,42,nil)
run(cool,2,34,crater); run(hot,2,34,crater)
assert(cool.condensation>hot.condensation+.08,"a hot edge should have to cool to the local dew point first")

local tropical=A.newState(517)
local packets,firstDrop,drops=0,nil,0
local dropping={}
for i=1,650 do
    tick(tropical,32,jungle)
    if tropical.runoff then
        for id,c in ipairs(tropical.runoff.actionbar) do
            for _,p in ipairs(c.packets) do
                assert(p.snow==0 and p.ice==0 and p.water>0)
                if p.p>.05 and p.p<.95 then packets=packets+1 end
            end
            local now=c.drop>0 and c.dropP<1
            if now and not dropping[id] then
                assert(not c.solidDrop and c.drop>.01)
                firstDrop=firstDrop or i/10
                drops=drops+1
            end
            dropping[id]=now
        end
    end
end
assert(packets>0 and firstDrop and firstDrop>4 and firstDrop<30 and drops<=14,
    "clear jungle condensation must coalesce into occasional real travelling and falling drops")
assert(tropical.rain==0 and tropical.fall==0 and tropical.mist==0 and tropical.steam==0)
local mature=A.newState(517)
run(mature,180,34,crater)
local matureDrops={0,0}
dropping={}
for i=1,600 do
    tick(mature,34,crater)
    for id,c in ipairs(mature.runoff.actionbar) do
        local now=c.drop>0 and c.dropP<1
        if now and not dropping[id] then matureDrops[id]=matureDrops[id]+1 end
        dropping[id]=now
    end
end
assert(math.max(matureDrops[1],matureDrops[2])<=9,
    "even after the basins fill, sustained tropical humidity must leave gaps between isolated drops")
local function leeside(s)
    local corners=s.runoff.actionbar
    local positive=(s.kind=="sand" and s.windX or s.windBearing)>=0
    return corners[positive and 2 or 1],corners[positive and 1 or 2]
end
local dunes=A.newState(517)
run(dunes,25,38,desert)
assert((dunes.drift or 0)>.045 and dunes.drift<.3 and dunes.sandImpact==0
    and dunes.blow==0 and dunes.wind==0 and dunes.rain==0 and dunes.mist==0,
    "clear desert air should leave a small bank without a reported sandstorm")
local sheltered,exposed=leeside(dunes)
assert(sheltered.drift>1.8*exposed.drift and sheltered.driftSeed~=0)
local seed=sheltered.driftSeed
tick(dunes,38,nil,"sand",3)
assert(sheltered.driftSeed==seed and sheltered.drift>.04,"an arriving storm must retain the deposit footprint")
local strengths={}
for level=1,3 do
    local s=A.newState(517)
    run(s,18,32,jungle,"sand",level)
    local lo,hi,total=1,0,0
    for i=1,100 do
        tick(s,32,jungle,"sand",level)
        lo,hi=math.min(lo,s.sandImpact),math.max(hi,s.sandImpact)
        total=total+s.sandImpact
    end
    local lee,windward=leeside(s)
    assert(hi-lo>.045*level and lo>0 and hi<=1 and lee.drift>windward.drift*1.35,
        "confirmed sand should strike in directional gusts even outside deserts")
    strengths[level]={impact=total/100,drift=s.drift,flow=s.flow}
end
for level=2,3 do
    assert(strengths[level].impact>1.4*strengths[level-1].impact
        and strengths[level].drift>strengths[level-1].drift+.08 and strengths[level].flow>strengths[level-1].flow)
end
run(dunes,20,38,desert,"sand",3)
local stormLoad=dunes.drift
tick(dunes,38,nil)
assert(dunes.sandImpact>0 and dunes.drift>stormLoad*.97)
run(dunes,8,38,nil,"rain",3)
assert(dunes.sandImpact==0 and dunes.drift<stormLoad*.12,"rain should wash both real corner banks back down")
local coast={humidity=.92,sand=.53}
local original=A.newState(413)
run(original,24,32,coast)
run(original,3,32,coast,"sand",2)
local loaded=A.restoreState(A.saveState(original),9)
local a,b=original.runoff.actionbar[2],loaded.runoff.actionbar[2]
assert(loaded.condensation==original.condensation and loaded.sandImpact==original.sandImpact
    and loaded.drift==original.drift and b.drift==a.drift and b.driftSeed==a.driftSeed
    and b.feed==a.feed and b.outlet==a.outlet,"restore must preserve the state of moisture and actual grains")
for _,s in ipairs({original,loaded}) do run(s,12,32,coast,"sand",2) end
assert(loaded.condensation==original.condensation and loaded.sandImpact==original.sandImpact
    and b.drift==a.drift and b.serial==a.serial and b.feed==a.feed and b.outlet==a.outlet)
local passive=A.newState(413)
tick(passive,38,desert,"clear",nil,21600)
assert(passive.drift>.04 and passive.drift<.4 and passive.runoffActive==0,
    "stationary sand alone must stay bounded across suspension and not request animated redraws")
tick(passive,32,jungle,"rain",3,21600)
assert(passive.drift<.01 and passive.condensation<=1)
for _,bad in ipairs({{humidity=0/0,sand=math.huge},false,{humidity=-1,sand=1.5}}) do
    local s=A.newState(517)
    run(s,10,32,bad)
    assert(s.condensation==0 and s.sandImpact==0 and s.drift==0)
end
print("Tropical condensation, actual runoff, desert banks, graded gusts and rain wash passed.")
