-- The zone strip can be scaled separately from the map in Edit Mode.
-- Bind its own artwork. The ring resolver has no dependency on this strip.
local _,A=...
local key,layout="minimapHeader","ui-hud-minimap-header-button"
local fixed="UI-HUD-Minimap-Frame"
local art=A.profileArtwork
local begin,watch,visible=art.observer(key,{layout})
local near=art.near
-- OnButtonStateChanged reapplies StateTexture's atlas on every hover.
-- Only an actual artwork change may retire the binding during combat.
local changes,atlasMethod={},{"SetAtlas"}
for _,method in ipairs(art.textureChanges) do
    if method~="SetAtlas" then changes[#changes+1]=method end
end
local current,atlas
local function atlasChanged(region)
    if region~=current or not A.builtinWeatherTargetActive(key,layout) then return end
    local ok,value=pcall(A.edgeAtlas,region)
    if ok and value==atlas then return end
    atlas=ok and value or nil
    A.weatherProfileChanged(key)
end

local function sized(region,w,h,scale)
    local width,height=region:GetSize()
    return near(width,w) and near(height,h) and near(region:GetEffectiveScale(),scale)
end

local function resolve()
    current,atlas=nil,nil
    if not begin() or not A.builtinWeatherTargetActive("minimap",fixed) then return end
    local host,ring,_,_,_,id=A.resolveWeatherProfile("minimap")
    if id~=fixed or host~=MinimapBackdrop or ring~=MinimapCompassTexture then return end
    -- Camelot/MinimapZoneTextButton.xml, above the map only. No button
    -- enumeration, text content, icon locations or cluster bounds needed.
    local label=MinimapZoneText
    if not watch(label,"FontString",nil,"local") or not visible(label) then return end
    local bar=label:GetParent()
    if not watch(bar,"Button",MinimapCluster,"local") or not visible(bar)
        or not art.anchored(bar,"TOP",MinimapCluster,"TOP",10,0)
        or not art.anchored(label,"LEFT",bar,"LEFT",8,-1) then return end
    local bg=bar.StateTexture
    if not watch(bg,"Texture",bar,"local",changes) then return end
    current=bg
    A.watchWeatherMethods(key,bg,atlasMethod,atlasChanged)
    atlas=A.edgeAtlas(bg)
    if not visible(bg) or atlas~=layout or not A.originalEdgeUV(bg,152,23) then return end
    local scale=bar:GetEffectiveScale()
    if not A.finite(scale) or scale<=0 or not sized(bar,152,23,scale)
        or not sized(bg,152,23,scale) or not sized(label,110,12,scale) then return end
    local x,y=bar:GetCenter()
    local bx,by=bg:GetCenter()
    if not near(x,bx) or not near(y,by) then return end
    return layout,bar,bg,152,23
end

A.registerBuiltinWeatherTarget(key,resolve)
