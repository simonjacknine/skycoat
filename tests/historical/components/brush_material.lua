local A={}
for _,name in ipairs({"Live","Scene","Model","ContourModel","Runoff"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end
assert(loadfile("Skycoat/BrushMaterial.lua"))("Skycoat",A)
assert(type(A.displace)=="function" and type(A.brushedSite)=="function",
    "brushing needs a way to remove and read material at a single site")

local function close(a,b)
    return math.abs(a-b)<1e-12
end
local function new()
    local s=A.newState(517)
    A.advance(s,780,"clear",nil,1,0,true)
    return s
end
local function advance(s,seconds,kind,air,place)
    for i=1,seconds*4 do A.advance(s,780,kind,3,1,.25,true,air,place) end
end

local s=new()
s.sites.snow[1].mass=.84
s.sites.wet[1].mass=.64
s.sites.wet[1].ice=.27
s.sites.wet[2].mass=.31
s.sites.frost[1].mass=.43
s.condensation=.71
assert(A.brushedSite(s,"minimap","inner","snow",1)==.84 and not s.brush)
local family,removed=A.displace(s,"minimap","inner","wet",1,.5)
assert(family=="water" and removed==.32 and A.brushedSite(s,"minimap","inner","wet",1)==.32)
assert(s.sites.wet[1].mass==.64 and s.sites.wet[1].ice==.27)
assert(A.brushedSite(s,"minimap","outer","wet",1)==.64)
assert(A.brushedSite(s,"tracker","inner","wet",1)==.64)
assert(A.brushedSite(s,"minimap","inner","wet",2)==.31)
assert(A.brushedSite(s,"minimap","inner","snow",1)==.84)
assert(not A.displace(s,"minimap","inner","frost",1,1) and s.sites.frost[1].mass==.43)
family,removed=A.displace(s,"actionbar","outer","condensation",35,1)
assert(family=="water" and removed==.71 and A.brushedSite(s,"actionbar","outer","condensation",35)==0)
assert(A.brushedSite(s,"actionbar","outer","condensation",34)==.71 and s.condensation==.71)
assert(not A.displace(s,"actionbar","outer","condensation",35,1))

local saved=A.saveState(s)
local loaded=A.restoreState(saved,99)
assert(loaded.seed==s.seed and A.brushedSite(loaded,"actionbar","outer","condensation",35)==0)
assert(A.brushedSite(loaded,"minimap","inner","wet",1)==.32)
A.displace(loaded,"minimap","inner","wet",1,1)
assert(A.brushedSite(s,"minimap","inner","wet",1)==.32)
assert(A.brushedSite(A.restoreState(saved,99),"minimap","inner","wet",1)==.32)
saved.brush=nil
local legacy=A.restoreState(saved,99)
assert(not legacy.brush and A.brushedSite(legacy,"minimap","inner","wet",1)==.64)
assert(not A.newState(99).brush)

-- Equilibrium can have zero net growth while fresh precipitation keeps falling.
for _,case in ipairs({{"snow","snow",-16},{"dust","sand",20},{"wet","rain",16}}) do
    local kind,weather,air=unpack(case)
    local weatherState=new()
    advance(weatherState,120,weather,air)
    local raw=weatherState.sites[kind][1].mass
    assert(raw>.3)
    assert(A.displace(weatherState,"player","outer",kind,1,1))
    advance(weatherState,1,weather,air)
    local growing=A.brushedSite(weatherState,"player","outer",kind,1)
    assert(growing>0 and growing<raw*.6,kind.." should slowly receive new material")
    assert(A.brushedSite(weatherState,"target","outer",kind,1)==weatherState.sites[kind][1].mass)
end
local humid=new()
local jungle={humidity=.95}
advance(humid,120,"clear",32,jungle)
local unbrushed=A.restoreState(A.saveState(humid),99)
local saturated=humid.condensation
assert(saturated>.4)
assert(A.displace(humid,"target","outer","condensation",28,1))
advance(humid,1,"clear",32,jungle)
advance(unbrushed,1,"clear",32,jungle)
local film=A.brushedSite(humid,"target","outer","condensation",28)
assert(film>.005 and film<saturated*.5 and humid.condensation==unbrushed.condensation)
assert(A.displace(humid,"target","outer","condensation",28,1))
advance(humid,2,"clear",32)
assert(humid.condensation>0 and A.brushedSite(humid,"target","outer","condensation",28)==0)

local dry=new()
dry.sites.dust[1].mass=.85
assert(A.displace(dry,"tracker","inner","dust",1,1))
advance(dry,40,"clear",16)
assert(dry.sites.dust[1].mass>.4 and A.brushedSite(dry,"tracker","inner","dust",1)==0)
A.advance(dry,780,"clear",nil,1,4000,true,16)
assert(dry.sites.dust[1].mass==0 and not dry.brush and not A.saveState(dry).brush)
local cold=new()
cold.surfaceC=-20
cold.sites.snow[1].mass=.875
A.displace(cold,"actionbar","outer","snow",1,.0000001)
local lightStroke=A.brushedSite(cold,"actionbar","outer","snow",1)
advance(cold,1,"clear",-20)
assert(A.brushedSite(cold,"actionbar","outer","snow",1)==lightStroke,
    "even a light stroke on stable dry snow must wait for new material")
local thaw=new()
thaw.sites.wet[1].mass=.3
thaw.sites.wet[1].ice=.25
A.displace(thaw,"player","outer","wet",1,1)
advance(thaw,1,"clear",18)
assert(A.brushedSite(thaw,"player","outer","wet",1)>0 and thaw.sites.wet[1].ice<.25)

-- Only water still present on this patch can freeze. Its older glaze
-- survives the stroke, then supplies its own meltwater on reheating.
local frost=new()
frost.surfaceC=-20
frost.sites.wet[1].mass=.55
frost.sites.wet[1].ice=.20
A.displace(frost,"player","outer","wet",1,1)
assert(A.brushedSite(frost,"player","outer","glaze",1)==.20)
advance(frost,12,"clear",-20)
local otherIce=A.brushedSite(frost,"target","outer","glaze",1)
assert(otherIce>.70 and A.brushedSite(frost,"player","outer","glaze",1)==.20)
local frostedCopy=A.restoreState(A.saveState(frost),99)
assert(A.brushedSite(frostedCopy,"player","outer","glaze",1)==.20)
advance(frostedCopy,4,"clear",35)
assert(A.brushedSite(frostedCopy,"player","outer","wet",1)>0)
assert(A.brushedSite(frostedCopy,"player","outer","wet",1)<frostedCopy.sites.wet[1].mass*.7)

-- Follow the missing snow through local melt and later freezing. The
-- neighboring copy has the same weather but still owns its full mass.
local cap=new()
cap.surfaceC=20
cap.sites.snow[1].mass=.75
A.displace(cap,"tracker","inner","snow",1,1)
advance(cap,3,"clear",20)
assert(cap.sites.wet[1].mass>.08 and A.brushedSite(cap,"tracker","inner","wet",1)==0)
advance(cap,12,"clear",-20)
assert(cap.sites.wet[1].ice>0 and A.brushedSite(cap,"tracker","inner","glaze",1)==0)
assert(A.brushedSite(cap,"minimap","inner","glaze",1)==cap.sites.wet[1].ice)

-- The five-second capture keeps a fixed wet pose. Restore only struck
-- sources, according to the rain that actually fell during the elapsed time.
local loop=A.primeLoop(1729)
A.sampleLoop(loop,0)
local pocket=loop.runoff.player[1]
local shoulder=loop.runoff.tracker[1]
local bead=pocket.packets[#pocket.packets]
local pool,feed,water=pocket.pool,shoulder.feed,bead.water
local other=loop.runoff.player[2].pool
local wet=loop.sites.wet[1].mass
local previous=pocket.packets[1]
assert(A.displace(loop,"minimap","inner","wet",1,1))
assert(A.displace(loop,"tracker","outer","feed",1,1))
assert(A.displace(loop,"player","outer","pool",1,1))
assert(A.displace(loop,"player","outer","packetWater",1,1,bead.serial))
A.sampleLoop(loop,0,0)
assert(A.brushedSite(loop,"minimap","inner","wet",1)==0 and pocket.pool==0 and shoulder.feed==0)
A.sampleLoop(loop,.2,.2)
local fresh=A.brushedSite(loop,"minimap","inner","wet",1)
assert(fresh>0 and fresh<wet and pocket.pool>0 and pocket.pool<pool and shoulder.feed>0 and shoulder.feed<feed,
    "the analytic rain must refill cleared film and pockets")
assert(bead.water==0 and pocket.packets[1]==previous,"a swiped parcel must stay empty during its current transit")
assert(loop.runoff.player[2].pool==other and A.brushedSite(loop,"minimap","outer","wet",1)==wet)
A.sampleLoop(loop,5,4.8)
assert(bead.water>0 and bead.water<=water and pocket.packets[#pocket.packets]==bead)
A.sampleLoop(loop,305,300)
assert(bead.water==water and pocket.pool==pool and shoulder.feed==feed)
assert(A.brushedSite(loop,"minimap","inner","wet",1)==wet and not loop.brush and not loop.loopRefill)

local quiet=A.primeLoop(1729)
A.sampleLoop(quiet,2.4)
A.displace(quiet,"minimap","inner","wet",1,1)
A.sampleLoop(quiet,2.6,.2)
assert(A.brushedSite(quiet,"minimap","inner","wet",1)<fresh*.001,
    "a nearly dry trough must not refill at the pace of the rainy peak")
local stepped=A.primeLoop(1729)
A.sampleLoop(stepped,0)
A.displace(stepped,"minimap","inner","wet",1,1)
for i=1,20 do A.sampleLoop(stepped,i*.01,.01) end
assert(close(fresh,A.brushedSite(stepped,"minimap","inner","wet",1)))
local switched=quiet.runoff.player[1]
local count=#switched.packets
A.displace(quiet,"player","outer","packetWater",1,1,switched.packets[1].serial)
A.advance(quiet,780,"clear",nil,1,0,true)
assert(#switched.packets==count-1,"switching to a manual probe must release an emptied loop parcel")

local runoff=new()
A.restoreRunoff(runoff)
local c=runoff.runoff.player[1]
c.bank,c.footSnow,c.drift,c.feed,c.pool=.62,.33,.41,.19,.52
c.headIce,c.glaze=.38,.24
local fields={bank="snow",footSnow="snow",drift="sand",feed="water",pool="water"}
for field,wanted in pairs(fields) do
    local before=c[field]
    runoff.runoff.player[2][field]=before
    runoff.runoff.target[1][field]=before
    family,removed=A.displace(runoff,"player","outer",field,1,.75)
    assert(family==wanted and close(removed,before*.75) and close(c[field],before-removed))
    assert(runoff.runoff.player[2][field]==before and runoff.runoff.target[1][field]==before)
    assert(c.headIce==.38 and c.glaze==.24)
end
local mixed={p=.58,snow=.25,water=.1875,ice=.125,serial=11,shape=314}
local liquid={p=.04,snow=0,water=.0625,ice=0,serial=12,shape=123}
c.packets={mixed,liquid}
assert(not A.displace(runoff,"player","outer","packetSnow",1,1,1))
family,removed=A.displace(runoff,"player","outer","packetWater",1,1,12)
assert(family=="water" and removed==.0625 and #c.packets==1 and c.packets[1]==mixed)
family,removed=A.displace(runoff,"player","outer","packetSnow",1,.5,11)
assert(family=="snow" and removed==.125 and mixed.snow==.125 and mixed.water==.1875)
assert(A.displace(runoff,"player","outer","packetWater",1,1,11))
assert(mixed.ice==.125 and mixed.p==.58 and #c.packets==1)
for _,solid in ipairs({true,false}) do
    c.drop,c.dropP,c.solidDrop=.25,.34,solid
    family,removed=A.displace(runoff,"player","outer","drop",1,1)
    assert(family==(solid and "snow" or "water") and removed==.25)
    assert(c.drop==0 and c.dropP==1 and not c.solidDrop)
end
local restoredCorner=A.restoreState(A.saveState(runoff),99).runoff.player[1]
assert(restoredCorner.bank==c.bank and restoredCorner.pool==c.pool and restoredCorner.glaze==c.glaze)
assert(#restoredCorner.packets==1 and restoredCorner.packets[1].water==0 and restoredCorner.packets[1].ice==.125)
assert(not runoff.brush,"corner interactions use the actual runoff reservoirs")

local invalid=new()
invalid.sites.snow[1].mass=.5
for _,args in ipairs({
    {"wrong","inner","snow",1,.5},{"minimap","somewhere","snow",1,.5},
    {"minimap","inner","snow",.3,.5},{"minimap","inner","snow",10000,.5},
    {"minimap","inner","snow",1,0},{"minimap","inner","snow",1,0/0},
    {"minimap","inner","mystery",1,.5},{"minimap","outer","condensation",1000000,.5}
}) do assert(not A.displace(invalid,unpack(args))) end
assert(not invalid.brush and invalid.sites.snow[1].mass==.5)
for _,bad in ipairs({"nonsense",false,42,{unknown={{[1]=0}}},{condensation=42,snow={broken={1}}}}) do
    local state=A.saveState(invalid)
    state.brush=bad
    local recovered=A.restoreState(state,99)
    assert(not recovered.brush and A.brushedSite(recovered,"minimap","inner","snow",1)==.5)
end
local damaged=A.saveState(invalid)
damaged.brush={phases={[1]={[1]={snow=.125,wet=0/0},[2]={snow=-1},[3]={snow=math.huge},[4]={snow=0/0},
    [5]={snow=.51},[999]={snow=.12}},[1000000]={[1]={snow=0}}}}
local recovered=A.restoreState(damaged,99)
local kept=recovered.brush.phases[1]
assert(kept[1].snow==.125 and kept[1].wet==0 and not next(kept,1) and not recovered.brush.phases[1000000])
print("Brushed material, local refill, saved sites, mobile parcels and immovable phases passed.")
