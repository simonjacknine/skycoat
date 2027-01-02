-- Only measured layout helpers cross the package boundary. Return separate
-- tables so a sibling can attach its own policies without changing native ones.
local _, A = ...
local function copy(from)
    local result={}
    for key,value in pairs(from) do result[key]=value end
    return result
end

function A.getLayoutTools(version)
    if version~=1 then return nil,"Unknown layout API version" end
    local art=copy(A.profileArtwork)
    art.textureChanges=copy(art.textureChanges)
    return {
        profileArtwork=art, playerFrame=copy(A.playerFrame), targetFrame=copy(A.targetFrame),
        finite=A.finite, readableProfileValue=A.readableProfileValue,
        availableWeatherRegion=A.availableWeatherRegion, edgeVisible=A.edgeVisible,
        weatherRegionPainted=A.weatherRegionPainted, edgeAtlas=A.edgeAtlas,
        originalEdgeUV=A.originalEdgeUV,
        builtinWeatherTargetActive=A.builtinWeatherTargetActive,
        boundLayout=function(key) return A.profileRenderer:boundLayout(key) end,
        resolveLayout=function(key) return (select(6,A.resolveWeatherProfile(key))) end,
    }
end

-- Compare local UI boxes in the lower shelf's units. Near-touching rows
-- shelter sockets. A detached XP rail also needs room for a 32-unit tip.
function A.actionContact(lower,upper,clearance)
    local scale=upper.scale/lower.scale
    local gap=(upper.top-upper.height)*scale-lower.top
    if gap< -10 or gap>clearance or upper.top*scale<=lower.top then return end
    local left=math.max(0,upper.x*scale-lower.x)
    local right=math.min(lower.width,(upper.x+upper.width)*scale-lower.x)
    if right-left<1 then return end
    return left,right
end

-- Separate physical columns from the host's button numbering. All
-- supported rows in a column cast one shadow onto the shelf below it.
local function column(spec,i)
    local cols=spec.horizontal and spec.stride or math.ceil(spec.count/spec.stride)
    local col=spec.horizontal and i%spec.stride or math.floor(i/spec.stride)
    return spec.right and cols-1-col or col
end

function A.actionShadow(spans,lower,upper,clearance,spec)
    local left,right=A.actionContact(lower,upper,clearance)
    if not left then return end
    if spec and spec.support~=2^spec.count-1 then
        local k=upper.scale/lower.scale
        for i=0,spec.count-1 do
            if math.floor(spec.support/2^i)%2==1 then
                local x=(upper.x+column(spec,i)*(45+spec.padding))*k-lower.x
                if x<lower.width and x+45*k>0 then spans[#spans+1]={x,x+45*k} end
            end
        end
    else
        -- Allow for the end margins of a continuous metal border.
        local margin=math.min(45,lower.width*.15)
        if left<=margin and right>=lower.width-margin then left,right=0,lower.width end
        spans[#spans+1]={left,right}
    end
end

local function sheltered(spans,x)
    for _,span in ipairs(spans) do
        if x>=span[1] and x<=span[2] then return true end
    end
end

function A.actionExposure(spec,spans)
    if #spans==0 then return spec.support end
    local bits=0
    for i=0,spec.count-1 do
        local x=column(spec,i)*(45+spec.padding)+22.5
        if math.floor(spec.support/2^i)%2==1 and not sheltered(spans,x) then bits=bits+2^i end
    end
    return bits
end

-- Map a custom XP bar to the two native twelve-column masks. The mask
-- pitch is local to the XP track, independent of the action button scale.
function A.xpExposure(width,spans)
    if #spans==0 then return 4095,4095 end
    local pitch=width/24
    local function half(offset)
        local bits=0
        for i=0,11 do
            if not sheltered(spans,(offset+i+.5)*pitch) then bits=bits+2^i end
        end
        return bits
    end
    return half(0),half(12)
end
