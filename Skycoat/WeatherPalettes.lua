local addonName,A=...
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local floor=math.floor

-- Each group has one placement role. Paired roots/caps and attached/broken ice
-- deliberately use the same salt and station so the material keeps its outline.
local function group(bank,name,count,salt)
    return {bank=bank,name=name,count=count,salt=salt,base=media.."Palettes\\"..bank.."\\"..name,
        masks=A.paletteMasks[name]}
end
local groups={
    powder=group("Snow","Powder",16,101), crust=group("Snow","Crust",16,101),
    bank=group("Snow","OverBank",16,103), bridges=group("Snow","OverBridge",16,103),
    snowLip=group("Snow","SnowLip",16,103),
    flakes=group("Snow","OverFlake",20,105),
    frost=group("Ice","Ice",45,202), ice=group("Ice","OverRime",55,203),
    icicle=group("Icicles","Pendant",100,304), fallingIce=group("BrokenIce","Shard",100,304),
    sandRibbon=group("Wind","SandRibbon",50,405), sandCurl=group("Wind","SandCurl",50,406),
    flash=group("Storm","Flash",100,507),
    dust=group("Sand","Silt",50,608), silt=group("Sand","OverGrain",25,609),
    sandStrike=group("Sand","SandStrike",25,610),
    vapor=group("Heat","HeatVapor",50,711), heatRim=group("Heat","HeatRim",25,712),
    heatPatina=group("Heat","HeatPatina",25,713), glints=group("Sun","Reflection",100,814),
}
A.weatherPalettes=groups
local edge={
    snowPocket=groups.bank,snowPocketFront=groups.snowLip,
    bank=groups.bank,rimSnow=groups.bank,frozenLipSnow=groups.bank,bridges=groups.bridges,
    snowFront=groups.snowLip,rimSnowFront=groups.snowLip,frozenLipFront=groups.snowLip,
    flakes=groups.flakes,ice=groups.ice,rimeFront=groups.ice,dustFront=groups.silt,
    icicle=groups.icicle,fallingIce=groups.fallingIce,frostShard=groups.fallingIce,flash=groups.flash,
    sandRibbon=groups.sandRibbon,sandCurl=groups.sandCurl,sandEddy=groups.sandCurl,
    silt=groups.silt,sand=groups.silt,sandStrike=groups.sandStrike,sandBounce=groups.sandStrike,
    snowlight=groups.glints,waterlight=groups.glints,driftGlint=groups.glints,
    heatRim=groups.heatRim,
    footSteam=groups.vapor,frostSteam=groups.vapor,headSteam=groups.vapor,icicleSteam=groups.vapor,
    passSteam=groups.vapor,snowSteam=groups.vapor,tipSteam=groups.vapor,wetSteam=groups.vapor,
}
local special={}
for i=1,3 do
    special["OverFlake"..i]=groups.flakes
end
special.SandStrike1,special.SandStrike2=groups.sandStrike,groups.sandStrike
function A.edgePalette(family,asset)
    return edge[family] or family=="brushSpray" and special[asset]
end

-- The slot fixes station and owner for its lifetime. Only a new seed, logical flight
-- or material role can change its bitmap. Paths are interned on first use.
function A.weatherTexture(r,g,seed,station,cycle)
    if r.paletteGroup~=g or r.paletteSeed~=seed or r.paletteCycle~=cycle or r.paletteStation~=station then
        local salt=g.salt*103+station*71+(cycle or 0)*911
        local index=1+floor(A.unit(seed,salt)*g.count)
        local path=g[index]
        if not path then
            path=g.base..string.format("%02d.tga",index)
            g[index]=path
        end
        r.paletteGroup,r.paletteSeed,r.paletteCycle,r.paletteStation=g,seed,cycle,station
        r.paletteIndex,r.palettePath,r.paletteMask=index,path,g.masks and g.masks[index]
    end
    return r.palettePath
end
