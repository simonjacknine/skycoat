local A={}
for _,name in ipairs({"Live","Scene","Model","ContourModel"}) do
    assert(loadfile("Skycoat/"..name..".lua"))("Skycoat",A)
end

local function run(s,seconds,minute,kind,level,air,day)
    for i=1,math.floor(seconds*10+.5) do
        A.advance(s,minute,kind,level,1,.1,day,air)
    end
end

local function legacySave()
    local pack={seed=181,episode=3,kind="rain",sites={}}
    for _,name in ipairs({"snow","frost","dust","wet"}) do
        pack.sites[name]={}
        for i=1,A.slots do pack.sites[name][i]={0,0} end
    end
    pack.sites.wet[1]={.47,531,"top"}
    return pack
end

local failures={}
local function check(name,test)
    local ok,reason=pcall(test)
    if not ok then failures[#failures+1]=name.." — "..tostring(reason) end
end

check("Without a zone profile, confirmed snow supplies the live cold cue",function()
    local s=A.newState(9)
    for _,kind in ipairs({"clear","rain","sand","misc","unknown"}) do
        run(s,12,1380,kind,3,nil,false)
        run(s,4,nil,kind,3,nil,false)
        assert(s.cold==0 and s.ice==0 and s.frost==0,"night or uncertain weather activated cold")
    end
    run(s,.1,780,"snow",1)
    assert(s.cold>0 and s.cold<1,"confirmed snow must cool the surface gradually")
    run(s,14,780,"snow",1)
    local last=s.cold
    run(s,.1,nil,"unknown",nil,nil,false)
    assert(s.cold>0 and s.cold<last,"residual cold should recede after evidence ends")
    local unmeasured=A.newState(9)
    run(unmeasured,2,780,"snow")
    assert(unmeasured.cold>0,"confirmed weather supplies a cue when its strength is missing")
end)

check("Bare edges can acquire dry hoarfrost on a clear day",function()
    local s=A.newState(7)
    run(s,8,780,"clear")
    local episode=s.episode
    run(s,24,780,"clear",nil,"cold")
    assert(s.frost>.15,"dry cold air should grow a visible rime deposit")
    assert(s.episode==episode and s.cold>.7)
    assert(s.ice==0 and s.wet==0 and s.rain==0 and s.snow==0 and s.fall==0)
    assert(s.sites.frost[1].mass>0 and s.sites.frost[1].shape~=0)
end)

check("Bare sites favour hoarfrost while soaked sites glaze",function()
    local dry,soaked
    for _,wet in ipairs({false,true}) do
        local pack=legacySave()
        for i=1,A.slots do pack.sites.wet[i]={wet and .84 or 0,900+i,"edges"} end
        local s=A.restoreState(pack,2)
        run(s,20,780,"clear",nil,"cold")
        if wet then soaked=s else dry=s end
    end
    assert(dry.frost>soaked.frost*2,"existing water should favour glaze over dry rime")
    assert(dry.ice==0 and soaked.ice>.5)
end)

check("A rain film freezes and thaws at its original sites",function()
    local s=A.newState(413)
    run(s,20,1380,"rain",3)
    local original={}
    for i,w in ipairs(s.sites.wet) do original[i]={w.mass,w.shape,w.zone} end
    local rainFilm=s.wet
    run(s,32,1380,"clear",nil,"cold")
    assert((s.ice or 0)>.75*rainFilm and s.wet<.15*rainFilm,"the rain film should become glaze")
    for i,w in ipairs(s.sites.wet) do
        local old=original[i]
        assert(w.ice>.75*old[1] and w.mass+w.ice<=old[1]+1e-10)
        assert(w.shape==old[2] and w.zone==old[3],"freezing moved the deposit")
    end
    run(s,4,1380,"rain",3,"cold")
    for i,w in ipairs(s.sites.wet) do
        assert(w.shape==original[i][2] and w.zone==original[i][3],"fresh rain moved an icy deposit")
    end
    local glaze=s.ice
    run(s,.1,780,"clear",nil,"mild")
    assert(s.ice>.95*glaze,"ice vanished on the first mild tick")
    run(s,9,780,"clear",nil,"mild")
    assert(s.ice<.85*glaze and s.wet>.15*glaze and s.melt>0,"warming should release liquid")
    for i,w in ipairs(s.sites.wet) do
        assert(w.shape==original[i][2] and w.zone==original[i][3],"thaw moved the deposit")
    end
    assert(s.snow==0 and s.fall==0)
end)

check("Surface temperature and falling precipitation are independent",function()
    local s=A.newState(30)
    run(s,24,780,"rain",3,"cold")
    assert(s.rain>.9 and (s.ice or 0)>.4,"cold rain should form glaze")
    assert(s.fall==0 and s.snow==0 and s.charge==0)
    local warm=A.newState(30)
    run(warm,12,780,"snow",3,"mild")
    assert(warm.fall>.9 and warm.snow>0 and warm.cold==0 and warm.ice==0)
end)

check("Phase changes transfer exactly the same amount into the other phase",function()
    local cold=legacySave()
    cold.cold=1
    local freezing=A.restoreState(cold,2)
    run(freezing,.1,780,"clear",nil,"cold")
    local w=freezing.sites.wet[1]
    assert(w.mass>0 and (w.ice or 0)>0 and math.abs(w.mass+w.ice-.47)<1e-10)

    local pack=legacySave()
    pack.sites.wet[1]={0,531,"top",.72}
    local s=A.restoreState(pack,2)
    run(s,.1,780,"clear",nil,"mild")
    local water=s.sites.wet[1]
    assert(water.mass>0 and (water.ice or 0)>0,"one warm tick should transfer part of the ice")
    assert(math.abs(water.mass+water.ice-.72)<1e-10 and s.melt>0)
    assert(water.shape==531 and water.zone=="top")
end)

check("Reload preserves the thermal trajectory and deposit identity",function()
    local a=A.newState(211)
    run(a,17,1380,"rain",3)
    run(a,7,1380,"clear",nil,"cold")
    assert((a.ice or 0)>.05 and a.wet>.05,"fixture should contain both phases")
    local b=A.restoreState(A.saveState(a),2)
    assert(b.seed==a.seed and b.cold==a.cold and b.ice==a.ice and b.wet==a.wet)
    for _,s in ipairs({a,b}) do run(s,8,780,"clear",nil,"mild") end
    assert(b.cold==a.cold and b.ice==a.ice and b.wet==a.wet and b.melt==a.melt)
    for i,w in ipairs(a.sites.wet) do
        local copy=b.sites.wet[i]
        assert(copy.ice==w.ice and copy.shape==w.shape and copy.zone==w.zone)
    end
end)

check("A 0.4.0 deposit retains its seed, shape and zone",function()
    local s=A.restoreState(legacySave(),9)
    local w=s.sites.wet[1]
    assert(s.seed==181 and s.episode==3 and w.mass==.47 and w.shape==531 and w.zone=="top")
    assert(s.cold==0 and s.ice==0 and w.ice==0,"legacy liquid must start unfrozen")
    run(s,18,1380,"clear",nil,"cold")
    assert(w.ice>.35 and w.shape==531 and w.zone=="top")
end)

assert(#failures==0,table.concat(failures,"\n"))
print("Temperaturträgheit, trockener Reif, ortsfestes Gefrieren, Tauwasser und Altstände geprüft.")
