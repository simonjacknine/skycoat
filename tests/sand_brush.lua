local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local state=A.newState(1701)
local light,settings={},{effekt=3,reduced=false,blitz=false}
A.mixLight(light,720,true)
A.restoreRunoff(state,nil)
local edge=A.runtime.edges.actionbar
local pair=state.runoff.actionbar
pair[2].drift=.94
edge:draw(state,light,settings,0,false)
local crest=edge.pool.sandCrest and edge.pool.sandCrest[2]
assert(crest and crest.shown,"a substantial corner needs a visible second face on the same deposit")

-- Isolate the raised part of the dune. A pass through just this painted
-- texture must reach exactly the same corner as a pass over its base.
local function isolate(family,id)
    for name,group in pairs(edge.pool) do
        for index,r in pairs(group) do
            if name~=family or index~=id then r.shown=false; r.t:Hide() end
        end
    end
end
local function crossPaint(r,t)
    for row=1,8 do
        local d=(.5-(row-.5)/8)*r.h
        local x,y=r.x+r.nx*d,r.y+r.ny*d
        local dx,dy=r.ny*r.w*.49,-r.nx*r.w*.49
        if edge:brush(state,nil,x-dx,y-dy,x+dx,y+dy,.5,true,t) then return true end
    end
end
isolate("sandCrest",2)
local function excavated(f)
    local cut,piled=0,0
    for i,depth in ipairs(f.cuts) do cut=cut+depth; piled=piled+f.piles[i] end
    assert(math.abs(cut-piled)<1e-8,"each removed grain belongs to a local endwall")
    return cut
end
assert(crossPaint(crest,0) and excavated(pair[2].furrow)>0 and pair[2].drift==.94 and not pair[1].furrow,
    "swiping the raised sand ridge must excavate its own footprint")
edge:clearBrush()

-- Cross the common foot of the toe and the crest. Each silhouette is
-- touchable on this same path, and the combined hit debits the corner once.
for _,layer in ipairs({"sandDrift","sandCrest","both"}) do
    pair[2].drift,pair[2].furrow=.94,nil
    edge:draw(state,light,settings,0,false)
    local toe=edge.pool.sandDrift[2]
    local baseY=toe.y-toe.h*.5+1
    local left=math.min(toe.x-toe.w*.5,crest.x-crest.w*.5)
    local right=math.max(toe.x+toe.w*.5,crest.x+crest.w*.5)
    if layer~="both" then isolate(layer,2) end
    assert(edge:brush(state,nil,left,baseY,right,baseY,.25,true,0))
    local moved=excavated(pair[2].furrow)
    assert(moved>0 and moved<=.94*.25+.000001 and pair[2].drift==.94 and not pair[1].furrow,
        "overlapping toe and crest paint must share the same finite cut")
end
edge:clearBrush()

-- Loose grains can be displaced without removing the deposit beneath a
-- different corner. A later flight may reuse the same texture slot.
local families={sandRibbon=true,sandCurl=true,sandHop=true,sandEddy=true}
local checked={}
local air={humidity=.19,sand=.9}
for tick=1,2000 do
    local t=tick*.08
    A.advance(state,720,"sand",3,1,.08,true,36,air)
    edge:draw(state,light,settings,t,false)
    for name in pairs(families) do
        if not checked[name] then
            for i,r in pairs(edge.pool[name] or {}) do
                if r.shown then
                    local a,b=pair[1].drift,pair[2].drift
                    isolate(name,i)
                    assert(crossPaint(r,t),name.." must accept a sweep through its painted cells")
                    edge:draw(state,light,settings,t+.01,false)
                    assert(not r.shown and pair[1].drift==a and pair[2].drift==b,"only this airborne flight is displaced")
                    edge:clearBrush()
                    checked[name]=true
                    break
                end
            end
        end
    end
    if checked.sandRibbon and checked.sandCurl and checked.sandHop and checked.sandEddy then break end
end
assert(checked.sandCurl and checked.sandRibbon and checked.sandHop,"three distinct travelling grain families must be reachable")
-- Certain frame/seed combinations have no corner vortex.
print("Aufgesetzter Dünenkamm und einzelne bewegte Kornspuren mit dem Wischmodus geprüft.")
