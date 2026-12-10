local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
-- The independently movable left sculpture and paging control can expose the side rail.
bar.layout{paging=false}
local cap=bar.bar.EndCaps.LeftEndCap
cap.x,cap.Texture.x=cap.x-60,cap.Texture.x-60
SkycoatDB={effekt=3,blitz=true}
local A=C.load()
local R=A.runtime
-- Every chapter can lead or follow every other chapter, with no repeats.
local function itinerary(seed,step)
    local order,last={},nil
    for t=0,A.period.demo-.01,step do
        local chapter=A.demoChapter(t,seed)
        if chapter~=last then order[#order+1]=chapter; last=chapter end
    end
    assert(#order==4)
    return table.concat(order,"/")
end
local orders,orderCount={},0
for seed=1,512 do
    local order=itinerary(seed,1)
    if not orders[order] then orders[order]=true; orderCount=orderCount+1 end
end
assert(orderCount==24)

local function visible(row)
    return row and row.texture and row.texture.shown and row.texture.alpha>=.004
end
local function observe(seen,inner,edges,spray,palettes)
    for _,edge in pairs(edges) do
        if edge.active and edge.frame:IsVisible() then
            for family,group in pairs(edge.visibleGroups) do
                if family=="brushSpray" then
                    for i,row in pairs(group) do
                        if row.shown and row.t.shown and row.t.alpha>=.004 then
                            spray[edge.particles[i].kind]=true
                        end
                    end
                end
                if not seen[family] then
                    for _,row in pairs(group) do
                        if row.shown and row.t.shown and row.t.alpha>=.004 and row.owner:IsVisible() then
                            seen[family]=true
                            if row.paletteGroup then
                                local bank=row.paletteGroup.bank
                                assert(row.t.path:match("^Palettes/"..bank.."/"))
                                palettes[bank]=true
                            end
                            break
                        end
                    end
                end
            end
        end
    end
    for _,surface in pairs(R.surfaces) do
        if surface.active and surface.frame:IsVisible() then
            for key in pairs(A.renderFamilies.inner) do
                local group=surface[key]
                if not inner[key] and type(group)=="table" then
                    if visible(group) then inner[key]=true
                    else
                        for _,row in ipairs(group) do
                            if type(row)=="table" and visible(row) then inner[key]=true; break end
                        end
                    end
                end
            end
        end
    end
end
local function missing(expected,seen)
    local missing={}
    for family in pairs(expected) do
        if not seen[family] then missing[#missing+1]=family end
    end
    table.sort(missing)
    return table.concat(missing,", ")
end
local function shown(edge,family,i)
    local r=edge.pool[family] and edge.pool[family][i]
    return r and r.shown and r.t.shown and r.owner:IsVisible() and r.t.alpha>=.004 and r
end
local function transitions(progress,chapter,age)
    local edge,s=R.edges.tracker,R.sim
    if not s.runoff or not s.runoff.tracker then return end
    for _,family in ipairs(progress.airFamilies) do
        local sample=progress.air[family]
        if not sample.moved then
            local r=shown(edge,family,1)
            if r then
                if r.flight==sample.flight and r.flightSeed==sample.seed and (r.x~=sample.x or r.y~=sample.y) then
                    assert(r.appliedTexture==sample.path,"a particle switched artwork in mid-flight")
                    sample.moved=true
                end
                sample.flight,sample.seed,sample.x,sample.y,sample.path=r.flight,r.flightSeed,r.x,r.y,r.appliedTexture
            end
        end
    end
    if chapter=="Dunes" then
        for id,corner in ipairs(s.runoff.tracker) do
            local dry=shown(edge,"sandDrift",id)
            if age<16 and s.kind=="sand" and dry and corner.sandWet[1]+corner.sandWet[2]==0 then
                progress.dunes[id]=1
            end
            local slot=(id-1)*2+1
            if progress.dunes[id]==1 and s.kind=="rain" and (shown(edge,"sandWet",slot) or shown(edge,"sandWet",slot+1)) then
                progress.dunes[id]=2
            elseif progress.dunes[id]==2 and s.kind=="clear" and (shown(edge,"sandDryRim",slot) or shown(edge,"sandDryRim",slot+1)) then
                progress.dried=true
            end
        end
    elseif chapter=="Winter" then
        if s.kind=="rain" and s.snow>.1 and s.rain>.01 then progress.wetSnow=s.snow end
        if s.kind=="indoors" and (s.glow or 0)>.02 and progress.wetSnow and s.snow<progress.wetSnow-.05 then progress.thaw=true end
        for i,corner in ipairs(s.runoff.tracker) do
            local ice=shown(edge,"icicle",i)
            local flight=shown(edge,"fallingIce",i)
            local sample=progress.ice[i]
            if ice and s.cold>.1 then
                if not sample then sample={h=ice.h}; progress.ice[i]=sample end
                if ice.h>sample.h+.15 then sample.grown=true end
                sample.groundVariant=ice.paletteIndex
            elseif flight and sample and sample.grown and corner.iceDrop then
                assert(flight.paletteIndex==sample.groundVariant)
                if sample.p and corner.dropP>sample.p and flight.y<sample.y-.03 then progress.fracture=true end
                sample.p,sample.y=corner.dropP,flight.y
            end
        end
        if not progress.drop and s.melt>.012 then
            for i,site in ipairs(s.sites.snow) do
                local drip=shown(edge,"drips",i)
                if drip and site.mass>0 and s.sites.wet[i].mass>0 and drip.flightSeed==site.shape then
                    progress.drop=true; break
                end
            end
        end
    end
end

local function run(seed,fps)
    C.command("seed "..seed)
    C.command("demo")
    local live=R.real
    local outer,inner,spray,palettes={},{},{},{}
    local progress={dunes={},ice={},airFamilies={"flakes","sandRibbon","rainOutlets"},air={flakes={},sandRibbon={},rainOutlets={}}}
    for frame=1,A.period.demo*fps do
        C.advance(1/fps)
        observe(outer,inner,R.edges,spray,palettes)
        transitions(progress,A.demoChapter(R.scenePlay,seed))
    end
    local absent=missing(A.renderFamilies.edge,outer).." / "..missing(A.renderFamilies.inner,inner)
    assert(absent==" / ","missing stock UI families for seed "..seed.." at "..fps.." fps: "..absent)
    assert(spray.snow and spray.sand and spray.water,"missing brush material for seed "..seed)
    for _,bank in ipairs({"Snow","Ice","Icicles","BrokenIce","Wind","Storm","Sand","Heat","Sun"}) do
        assert(palettes[bank],"missing visible palette "..bank)
    end
    assert(progress.fracture,"no growth, fracture and downward movement on one ice-bearing route")
    assert(progress.wetSnow and progress.thaw and progress.drop,"no rain on snow, warm thaw and site-fed meltwater")
    assert(progress.dried,"dry dune did not acquire wet patches and then a drying rim")
    for family,sample in pairs(progress.air) do assert(sample.moved,"no moving "..family.." flight") end
    local p=progress.ice
    local pendantDesign=p[1].groundVariant.."/"..p[2].groundVariant
    C.command("live")
    assert(live==R.real and not SkycoatDB.wischen and not live.brush)
    return pendantDesign
end
local first=run(1729,30)
-- A storm before winter leaves water on the native contours that can freeze under snow.
assert(run(7,20)~=first,"different seeds produced the same icicles on both routes")
assert(run(1729,48)==first,"changing frame rate changed seeded artwork")
assert(itinerary(1729,.37)==itinerary(1729,1) and itinerary(7,1)~=itinerary(1729,1))

-- A seeded storm respects module visibility and the two independent user
-- controls for motion and lightning. Simulated brushes never enable input.
local seed=1
while A.demoChapter(0,seed)~="Thunderstorm" do seed=seed+1 end
C.command("module tracker off"); C.command("motion reduced"); C.command("lightning on")
C.command("seed "..seed); C.command("demo")
local storm
for step=1,115 do
    if step==65 then C.command("lightning off"); C.command("motion normal") end
    C.advance(.2)
    storm=storm or R.sim.kind=="storm" and R.sim.rain>.01
    assert(not R.edges.tracker.active and not R.surfaces.tracker.active and not SkycoatDB.wischen)
    for _,edge in pairs(R.edges) do
        assert(not shown(edge,"flash",1))
        if SkycoatDB.reduced then assert(not shown(edge,"brushSpray",1)) end
    end
    for _,surface in pairs(R.surfaces) do
        assert(not (surface.active and visible(surface.flash)))
    end
end
assert(storm)
print("All weather families and nine art banks appeared on the stock UI in one journey per seed; freeze, fracture, thaw and dune drying observed.")
