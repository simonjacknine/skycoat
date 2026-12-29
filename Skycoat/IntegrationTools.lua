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
