local addonName, palette = ...
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\Sand\\"

-- Mass and airborne dust have independent clocks. D03 shares the D02
-- contact so a film can change the finish without changing the support.
function palette.sandLayers(name, still)
    local spec = palette.sand[name]
    local layers = {}
    local root = media .. name
    -- A vertical lane has no supporting ledge, even when the sand is wet.
    if spec.stages>0 then
        local row = {class="sand", point="TOPLEFT", relativePoint="TOPLEFT",
            x=spec.x, y=spec.y, width=spec.width, height=spec.height, phases={}, thaw={}}
        for i=1,spec.stages do
            row.phases[i] = root .. "D02P" .. i .. ".tga"
            row.thaw[i] = root .. "D03P" .. i .. ".tga"
        end
        layers[1] = row
    end
    if still then return layers end
    local air = palette.winterLayer(media,name.."D01",spec,nil,"Sand")
    if spec.airHeight then
        -- Extend D01 upwards while keeping the XP contact fixed for both halves.
        air.y,air.height=spec.y-spec.height+spec.airHeight,spec.airHeight
    end
    -- Rails and flanks only carry grains released from the adjacent bank.
    -- Horizontal D01 gusts can still pass over a completely bare ledge.
    if spec.stages==0 then
        air.loop.support="sand"
    else
        air.loop.reverseWest=true
    end
    -- On a light deposit the gale carries thinner airborne streaks.
    air.thaw = {air.phases[1],air.phases[2],root.."D01Gale.tga"}
    layers[#layers+1] = air
    if spec.spill then
        -- Wind never pauses with the spill. Keep the same Studio anchor
        -- and let ProfileMotion choose the next release at a clear seam.
        local stem=root.."D01Spill"
        layers[#layers+1]={class="sandstorm",point=air.point,relativePoint=air.relativePoint,
            x=air.x,y=air.y,width=air.width,height=air.height,loop=spec.spill,
            motionKey=spec.spillKey or "v1.Sand."..name.."D01SpillA",
            phases={stem.."A.tga",stem.."B.tga",stem.."C.tga",stem.."D.tga",stem.."E.tga",stem.."F.tga"}}
    end
    return layers
end

function palette.addSand(layers,name,still)
    for _,row in ipairs(palette.sandLayers(name,still)) do
        layers[#layers+1] = row
    end
end
