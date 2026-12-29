-- The zone strip can be scaled separately from the map in Edit Mode.
-- Bind its own artwork. The ring resolver has no dependency on this strip.
local _,A=...
local key,layout="minimapHeader","ui-hud-minimap-header-button"
local fixed="UI-HUD-Minimap-Frame"
local art=A.profileArtwork
local classic=art.classicMinimap
local classicHeader=classic.layout.."-Header"
local begin,watch,visible=art.observer(key,{layout,classicHeader})
local near=art.near
-- OnButtonStateChanged reapplies StateTexture's atlas on every hover.
-- Only an actual artwork change may retire the binding during combat.
local changes,atlasMethod={},{"SetAtlas"}
for _,method in ipairs(art.textureChanges) do
    if method~="SetAtlas" then changes[#changes+1]=method end
end
local function artwork(id,resource,observe,shown,w,h)
    local current,atlas
    local function atlasChanged(region)
        if region~=current or not A.builtinWeatherTargetActive(id,resource) then return end
        local ok,value=pcall(A.edgeAtlas,region)
        if ok and value==atlas then return end
        atlas=ok and value or nil
        A.weatherProfileChanged(id)
    end
    return function(owner)
        local bg=owner.StateTexture
        current=nil
        if not observe(bg,"Texture",owner,"local",changes) then return end
        current=bg
        A.watchWeatherMethods(id,bg,atlasMethod,atlasChanged)
        atlas=A.edgeAtlas(bg)
        if shown(bg) and atlas==resource and A.originalEdgeUV(bg,w,h) then return bg end
    end
end
local background=artwork(key,layout,watch,visible,152,23)

local function sized(region,w,h,scale)
    local width,height=region:GetSize()
    return near(width,w) and near(height,h) and near(region:GetEffectiveScale(),scale)
end

-- BBF publishes the cropped title separately. Its scale and visibility
-- can change independently of the circular border.
local function headerMatches(bg)
    return classic.matches(bg,176,28,.3125,1,0,.109375)
end
local function resolveClassic()
    if not A.builtinWeatherTargetActive(key,classicHeader) then return end
    local bg=BBF.classicMinimapHeader
    if not A.availableWeatherRegion(bg) then return end
    local title,bar,label=bg:GetParent(),MinimapCluster.ZoneTextButton,MinimapZoneText
    local container=MinimapCluster.MinimapContainer
    if not watch(bg,"Texture",title,"local",art.textureChanges) or not visible(bg)
        or not watch(title,"Frame",container,"local") or not visible(title)
        or not watch(bar,"Button",title,"local") or not visible(bar)
        or not watch(label,"FontString",bar,"local") or not visible(label)
        or not headerMatches(bg) or not art.anchored(bg,"BOTTOM",title,"BOTTOM",0,0)
        or not art.anchored(bar,"CENTER",bg,"CENTER",0,0)
        or not art.anchored(label,"CENTER",bar,"CENTER",0,1) then return end
    local _,_,_,_,offset=title:GetPoint(1)
    local scale=title:GetEffectiveScale()
    if not A.finite(offset) or offset<=0 or not art.anchored(title,"BOTTOM",container,"CENTER",0,offset)
        or not A.finite(scale) or scale<=0 or not sized(title,176,28,scale)
        or not sized(bg,176,28,scale) or not sized(bar,156,12,scale) or not sized(label,140,12,scale) then return end
    return classicHeader,title,bg,176,28
end
function A.profileVisibilityChecks.minimapHeader(_,bg,id)
    return id~=classicHeader or A.profileRenderer:boundLayout("minimap")==classic.layout
        and rawequal(bg,BBF.classicMinimapHeader) and headerMatches(bg)
end

local function resolve(_,_,_,ordered)
    if not begin() or not A.builtinWeatherTargetActive("minimap") then return end
    if ordered then
        if A.profileRenderer:boundLayout("minimap")==classic.layout then return resolveClassic() end
        if not A.profileRenderer:matchesAnchor("minimap",fixed,MinimapBackdrop,MinimapCompassTexture) then return end
    else
        local host,ring,_,_,_,id=A.resolveWeatherProfile("minimap")
        if id==classic.layout then return resolveClassic() end
        if id~=fixed or host~=MinimapBackdrop or ring~=MinimapCompassTexture then return end
    end
    -- Camelot/MinimapZoneTextButton.xml, above the map only. No button
    -- enumeration, text content, icon locations or cluster bounds needed.
    local label=MinimapZoneText
    if not watch(label,"FontString",nil,"local") or not visible(label) then return end
    local bar=label:GetParent()
    if not watch(bar,"Button",MinimapCluster,"local") or not visible(bar)
        or not art.anchored(bar,"TOP",MinimapCluster,"TOP",10,0)
        or not art.anchored(label,"LEFT",bar,"LEFT",8,-1) then return end
    local bg=background(bar)
    if not bg then return end
    local scale=bar:GetEffectiveScale()
    if not A.finite(scale) or scale<=0 or not sized(bar,152,23,scale)
        or not sized(bg,152,23,scale) or not sized(label,110,12,scale) then return end
    local x,y=bar:GetCenter()
    local bx,by=bg:GetCenter()
    if not near(x,bx) or not near(y,by) then return end
    return layout,bar,bg,152,23
end

A.registerBuiltinWeatherTarget(key,resolve)

-- Only the three measured Camelot controls. Anchor at each StateTexture so
-- that hiding the counter or moving the tracking button leaves no ghost.
local function control(id,suffix,h,owner)
    local resource="ui-hud-minimap-"..suffix
    local start,observe,shown=art.observer(id,{resource})
    local texture=artwork(id,resource,observe,shown,23,h)
    A.registerBuiltinWeatherTarget(id,function(_,_,_,ordered)
        if not start() or not A.availableWeatherRegion(MinimapCluster)
            or not A.builtinWeatherTargetActive(key,layout) then return end
        if ordered then
            if A.profileRenderer:boundLayout(key)~=layout then return end
        elseif select(6,A.resolveWeatherProfile(key))~=layout then return end
        local button,parent=owner(observe,shown)
        if not A.availableWeatherRegion(button) then return end
        local kind=button:GetObjectType()
        if not A.readableProfileValue(kind) or (kind~="DropdownButton" and kind~="Button")
            or not observe(button,kind,parent,"local") or not shown(button) then return end
        local bg=texture(button)
        if not bg then return end
        local scale=button:GetEffectiveScale()
        if not A.finite(scale) or scale<=0 or not sized(button,23,h,scale) or not sized(bg,23,h,scale) then return end
        return resource,button,bg,23,h
    end)
end
control("minimapTracking","tracking-button",23,function(observe,shown)
    local tracking=MinimapCluster.Tracking
    if observe(tracking,"Frame",MinimapCluster,"local") and shown(tracking) then return tracking.Button,tracking end
end)
control("minimapCalendar","calendar-button",23,function() return GameTimeFrame,MinimapCluster end)
control("minimapAddons","addon-indicator",22,function() return AddonCompartmentFrame,MinimapCluster end)
