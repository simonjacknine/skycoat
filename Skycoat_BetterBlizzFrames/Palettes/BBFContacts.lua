local addon,palette=...
palette.onPalettes(function()
    local media="Interface\\AddOns\\"..addon.."\\Media\\"
    local root=media.."Immersive\\"

    -- Two-tier unit frames share the same health and resource contacts.
    -- The upper name rail and the portrait are outside this rectangle.
    local interior,insideRim={},{}
    for i,layer in ipairs(palette.playerInterior) do
        local spec={class=layer.class,glass=layer.glass,stages=layer.stages,minEffect=3,
            x=0,y=0,width=126,height=40.5}
        if layer.loop then
            spec.loop={}
            for key,value in pairs(layer.loop) do spec.loop[key]=value end
        end
        interior[i]=palette.winterLayer(root.."BBF\\",layer.id:sub(7),spec,nil,"Immersive.BBF")
        if layer.stages then
            spec.width,spec.height=66,66
            insideRim[i]=palette.winterLayer(root.."BBF\\","PortraitFrost"..layer.id:sub(7),spec)
        end
    end
    palette.configureRows(interior)
    palette.configureRows(insideRim)
    palette.unitShapes.interior=interior
    palette.unitShapes.insideRim=insideRim

    -- A portrait covers the inner end of a unit bar. Use the short vertical
    -- grain lane for the exposed end, leaving both tracker outlets intact.
    local flank={palette.shortFlank}
    palette.configureRows(flank)
    palette.unitShapes.sandFlank=flank[1]

    -- BBF Big Healthbar has a floating name just above the metal. Its banks
    -- taper under the text while keeping the full relief on both shoulders.
    local function ledge(prefix)
        local path=media.."BBFLedge\\"..prefix
        local sand={class="sand",point="TOPLEFT",relativePoint="TOPLEFT",
            x=0,y=12,width=130,height=16,phases={},thaw={}}
        for i=1,8 do
            sand.phases[i]=path.."D02P"..i..".tga"
            sand.thaw[i]=path.."D03P"..i..".tga"
        end
        local snow=palette.winterLayer(path,"S02",{class="snow",x=0,y=12,width=130,height=16,stages=9})
        palette.configureRows({snow,sand})
        return {snow=snow,sand=sand}
    end
    palette.unitShapes.ledge=ledge("")
    palette.unitShapes.guardedLedge=ledge("Badge")

    -- UI-Minimap-Border (136468), BBF 2.2.6. Keep the original layer units so
    -- the renderer scales every fracture and its flight with the same contact.
    local function shifted(rows,x,y)
        local result={}
        for i,source in ipairs(rows) do
            local row={}
            for field,value in pairs(source) do row[field]=value end
            row.x,row.y=source.x+x,source.y-y
            result[i]=row
        end
        return result
    end
    local classic="BetterBlizzFrames-Minimap-Classic"
    local base=palette.minimap
    -- Metal circle centered at (104,73) in the 192-square crop, radius 72.
    local k=103.8/72
    local x,y=104*k-126.5,73*k-126.5
    -- The 176x28 title has a 168x22 metal strip starting at (4,2).
    local sx,sy=152/168,23/22
    palette.profiles={
        [classic]={width=192*k,height=192*k,layers=shifted(base.layers,x,y),
            snowCoverSalt=base.coverSalt,immersive=shifted(base.interior,x,y)},
        [classic.."-Header"]={width=176*sx,height=28*sy,layers=shifted(base.header,4*sx,2*sy),
            snowCoverSalt=base.coverSalt},
    }
end)
