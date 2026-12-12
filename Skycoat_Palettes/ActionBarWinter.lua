local addonName, palette = ...
local api = SkycoatWeatherProfiles
local data = palette.actionWinter
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\ActionBar\\"

-- One row per whole surface, never one per slot. The main frame, caps
-- and all XP spans use the same draw. Extra bars draw independently.
local function register(spec)
    local layers = {}
    local function add(id, class, stages, suffix, movie)
        local box = movie and movie.box or spec.box
        local cover = class=="snow" or nil
        local row = palette.winterLayer(media,id,{
            class=class, x=box[1], y=-box[2], width=box[3], height=box[4],
            stages=stages, thaw=cover and spec.id.."R05",
            loop=movie and movie.loop, minEffect=movie and movie.minEffect,
        },suffix)
        if not spec.target then
            -- RegisterActionBarPalette anchors the bottom edge of the strip.
            row = {class=class, snowCover=cover, minEffect=row.minEffect,
                top={depth=box[4], inset=box[2]+box[4], phases=row.phases, thaw=row.thaw, loop=row.loop}}
        else
            row.snowCover=cover
            if spec.target=="xp" then
                row.point="BOTTOMLEFT"
                row.y=-box[2]-box[4]
            end
        end
        layers[#layers+1]=row
    end
    add(spec.id.."I01","ice",data.frostStages)
    for i=1,data.motifs do
        add(spec.id.."S02","snow",data.snowStages,i>1 and ("V%02d"):format(i) or "")
    end
    for _,movie in ipairs(spec.movies or {}) do add(movie.id,movie.class,nil,nil,movie) end
    if spec.target then
        api.RegisterProfile(spec.target,spec.layout,{
            width=spec.width, height=spec.height, layers=layers, snowCoverSalt=3491,
        })
    else
        palette.addActionFlanks(layers,media,spec)
        api.RegisterActionBarPalette(spec.layout,layers)
    end
end
for _,spec in ipairs(data) do register(spec) end
