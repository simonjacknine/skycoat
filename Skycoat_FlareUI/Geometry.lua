local _, adapter = ...

function adapter.finite(v)
    return (not issecretvalue or not issecretvalue(v)) and type(v)=="number"
        and v>-math.huge and v<math.huge
end

-- A hidden secure unit can be prepared for combat. Only ignore that
-- one ancestor's visibility. A hidden branch or foreign art stays excluded.
local function exposed(region,root)
    if not root then return region:IsVisible() end
    for i=1,8 do
        if region==root then return true end
        if not region or (region.IsForbidden and region:IsForbidden()) or not region:IsShown() then return false end
        region=region:GetParent()
    end
    return false
end

-- Read only on a safe bind or an explicit capture. Keep UI units separate
-- from effective scale. A child may have a different coordinate system.
function adapter.bounds(region,hiddenRoot)
    if not region or (region.IsForbidden and region:IsForbidden())
        or (region.IsAnchoringSecret and region:IsAnchoringSecret())
        or not exposed(region,hiddenRoot) then return end
    -- Font strings and textures expose GetAlpha, unlike a frame with inherited alpha.
    local alpha=(region.GetEffectiveAlpha or region.GetAlpha)(region)
    if not adapter.finite(alpha) or alpha<=0 then return end
    local x,y,w,h=region:GetRect()
    local s=region:GetEffectiveScale()
    local finite=adapter.finite
    if not (finite(x) and finite(y) and finite(w) and finite(h) and finite(s))
        or w<=0 or h<=0 or s<=0 then return end
    return {x=x,top=y+h,width=w,height=h,scale=s}
end

adapter.bossArt={
    ["ui-hud-unitframe-target-portraiton-boss-gold"]="Elite",
    ["ui-hud-unitframe-target-portraiton-boss-rare-silver-winged"]="Rare",
    ["ui-hud-unitframe-target-portraiton-boss-gold-winged"]="Boss",
}
