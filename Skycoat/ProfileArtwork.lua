local _, A = ...
local readable = A.readableProfileValue
local art = {}
A.profileArtwork = art

function art.near(a,b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .01
end

function art.rect(region,x,y,w,h,scale)
    local rx,ry,rw,rh = region:GetRect()
    return art.near(region:GetEffectiveScale(),scale) and art.near(rx,x) and art.near(ry,y)
        and art.near(rw,w) and art.near(rh,h)
end

-- Compare the rim's center independently of rounding on its two edges.
-- Never extend the tolerance to the owner, container or portrait.
function art.unitRim(region,cx,cy,w,h,scale,tolerance)
    local x,y,width,height=region:GetRect()
    if not (A.finite(x) and A.finite(y) and A.finite(width) and A.finite(height)) then return end
    local limit=tolerance or .01
    if math.abs(width-w)<limit and math.abs(height-h)<limit
        and math.abs(x+width/2-cx)<limit and math.abs(y+height/2-cy)<limit then
        return width,height
    end
end

function art.point(region,index,point,parent,relative,dx,dy)
    local p,owner,r,x,y = region:GetPoint(index)
    return readable(p) and p == point and readable(owner) and owner == parent
        and readable(r) and r == relative and art.near(x,dx) and art.near(y,dy)
end

function art.anchored(region,point,parent,relative,x,y)
    local n = region:GetNumPoints()
    return A.finite(n) and n == 1 and art.point(region,1,point,parent,relative,x,y)
end

-- Some toolkits apply an additional warp without changing GetRect or the atlas.
function art.original(region,w,h,...)
    if not region.GetTexCoord or not A.originalEdgeUV(region,w,h,...) then return false end
    for i=1,4 do
        local x,y = region:GetVertexOffset(i)
        if not art.near(x,0) or not art.near(y,0) then return false end
    end
    return true
end

function art.unmasked(region)
    local n = region:GetNumMaskTextures()
    return A.finite(n) and n == 0
end

-- 1x and 2x can share the logical atlas name across both retail and C60.
-- GetTextureFileID identifies the sheet actually drawn.
function art.sheet(region)
    local name = region:GetAtlas()
    if not readable(name) or type(name) ~= "string" then return end
    local info = C_Texture.GetAtlasInfo(name)
    if not readable(info) or not info then return end
    local file = region:GetTextureFileID()
    if not readable(file) then return end
    if file == nil or file == 0 then file = info.file end
    if A.finite(file) then return file,info end
end

local geometry = {"SetParent","SetScale","SetPoint","SetAllPoints","ClearAllPoints"}
local hierarchy = {"SetParent","SetScale"}
local shown = {"Show","Hide","SetShown"}
local opacity = {"SetAlpha","SetVertexColor"}
art.textureChanges = {"SetAtlas","SetTexture","SetColorTexture","SetTexCoord","SetRotation",
    "SetVertexOffset","ClearVertexOffsets","AddMaskTexture","RemoveMaskTexture"}

local painted = A.weatherRegionPainted

function art.observer(key,ids)
    local observed = setmetatable({}, {__mode="k"})
    local function interested()
        for _,id in ipairs(ids) do
            if A.builtinWeatherTargetActive(key,id) then return true end
        end
        return false
    end
    local function changed(region)
        if observed[region] ~= nil and interested() then A.weatherProfileChanged(key) end
    end
    local function faded(region)
        if observed[region] == nil or not interested() then return end
        local ok, visible = pcall(painted,region)
        visible = ok and visible
        if visible ~= observed[region] then
            observed[region] = visible
            A.weatherProfileChanged(key)
        end
    end
    local function clear()
        for region in pairs(observed) do observed[region] = nil end
    end
    local function begin()
        if InCombatLockdown and InCombatLockdown() then return false end
        clear()
        return interested()
    end
    local function watch(region,kind,parent,placement,methods)
        if not A.availableWeatherRegion(region) then return false end
        observed[region] = painted(region)
        if placement == "contents" then A.watchWeatherMethods(key,region,shown,changed)
        else A.watchWeatherRegion(key,region,changed) end
        A.watchWeatherMethods(key,region,opacity,faded)
        A.watchWeatherMethods(key,region,placement == "local" and geometry or hierarchy,changed)
        if methods then A.watchWeatherMethods(key,region,methods,changed) end
        local actual = region:GetObjectType()
        if not readable(actual) or actual ~= kind then return false end
        if parent then
            local actualParent = region:GetParent()
            if not readable(actualParent) or actualParent ~= parent then return false end
        end
        if region.IsAnchoringSecret then
            local secret = region:IsAnchoringSecret()
            if not readable(secret) or secret then return false end
        end
        return true
    end
    local function visible(region)
        return observed[region] and A.edgeVisible(region)
    end
    return begin, watch, visible, clear
end
