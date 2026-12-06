-- A simulated, offline client invokes the installed addon's slash command and
-- captures its actual texture regions. No film phase supplies its own effects.
local P=dofile("dev/preview_scene.lua")
local C,A=P.C,P.A
local R=A.runtime
local groups={
    ribbon={sandRibbon=true},curl={sandCurl=true},eddy={sandEddy=true},hop={sandHop=true},
    dune={sandDrift=true,sandCrest=true},
}
local enrolled={}
for group,entries in pairs(groups) do
    for family in pairs(entries) do enrolled[family]=group end
end
local started
function P.prepare(seed)
    P.layout(0,"contour")
    C.command("seed "..seed)
    C.command("effekt stark")
    C.command("sandsturm")
    assert(R.mode=="sandsturm" and A.period.sandsturm==64)
    started=R.sim
    assert(started.seed==seed and R.real~=started and not SkycoatDB.reduced)
end
function P.state(t)
    local minute,kind,level,_,day,air,place,ambient=A.sandScene(t)
    assert(R.mode=="sandsturm" and R.sim==started and math.abs(R.play-t)<.00001)
    assert(minute==720 and day and place=="Tanaris" and ambient.sand>.7 and air>25)
    assert(started.rain==0 and started.fall==0 and started.dew==0)
    local pair=started.runoff and started.runoff.actionbar
    return kind,level or 0,started.windX,started.sandImpact,pair and pair[1].drift or 0,pair and pair[2].drift or 0
end

-- Read the positions of issued quads. This is diagnostic information from the
-- observed textures, including their geometry and flight identities.
function P.observations()
    local rows={}
    for key,edge in pairs(R.edges) do
        local anchor=edge.geom.anchor
        local x,y=anchor:GetCenter()
        local k=anchor:GetEffectiveScale()
        for family,bucket in pairs(edge.pool) do
            if enrolled[family] then
                for i,r in pairs(bucket) do
                    if r.shown and r.t.shown and r.alpha>.03 then
                        assert(A.edgeClear(edge.geom,r.x,r.y,r.nx,r.ny,r.w*.5,r.h*.5))
                        rows[#rows+1]=("%s %s %d %d %.3f %.3f %.3f %.3f %.4f %.5f %.5f"):format(
                            key,family,i,r.flight or -1,(x+r.x)*k,P.height-(y+r.y)*k,r.w*k,r.h*k,r.alpha,r.nx,r.ny)
                    end
                end
            end
        end
    end
    return table.concat(rows,"\n")
end

-- Omit exactly one group from a diagnostic copy of the draw list. The frame
-- used in the film always reads the complete list, without any exclusions.
local original=P.regions
local omitted
function P.omit(group) omitted=group and assert(groups[group]) or nil end
function P.regions(key,layer)
    if not omitted or layer~=true then return original(key,layer) end
    local hidden={}
    for family in pairs(omitted) do
        for _,r in pairs(R.edges[key].pool[family] or {}) do
            if r.shown and r.t.shown then
                hidden[#hidden+1]=r.t
                r.t.shown=false
            end
        end
    end
    local ok,rows=pcall(original,key,layer)
    for _,region in ipairs(hidden) do region.shown=true end
    assert(ok,rows)
    return rows
end
return P
