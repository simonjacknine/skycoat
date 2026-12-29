local addonName, palette = ...
local root = "Interface\\AddOns\\"..addonName.."\\Media\\Immersive\\"

-- Reuse the same slot for the few lips whose silhouette depends on the bank.
function palette.interior(key)
    local chat=key=="chat"
    local media=root..(chat and "Chat\\" or "HUD\\")
    local layers={}
    for i,spec in ipairs(chat and palette.immersiveChat or palette.immersiveHUD[key]) do
        layers[i]=palette.winterLayer(media,spec.id,spec)
        if spec.byCover then
            local variants={}
            for index,suffix in pairs(spec.byCover) do
                variants[index]=palette.winterLayer(media,spec.id,spec,suffix)
            end
            layers[i].byCover=variants
        end
    end
    return layers
end

-- Two-tier unit frames share the same health and resource contacts.
-- The upper name rail and the portrait are outside this rectangle.
local interior,insideRim={},{}
for i,layer in ipairs(palette.immersiveHUD.player) do
    local spec={class=layer.class,glass=layer.glass,stages=layer.stages,minEffect=3,
        x=0,y=0,width=126,height=40.5}
    if layer.loop then
        spec.loop={}
        for key,value in pairs(layer.loop) do spec.loop[key]=value end
    end
    interior[i]=palette.winterLayer(root.."BBF\\",layer.id:sub(7),spec)
    if layer.stages then
        spec.width,spec.height=66,66
        insideRim[i]=palette.winterLayer(root.."BBF\\","PortraitFrost"..layer.id:sub(7),spec)
    end
end
palette.configureRows(interior)
palette.configureRows(insideRim)
palette.unitShapes.interior=interior
palette.unitShapes.insideRim=insideRim

local function deposit(id,w,h)
    return palette.winterLayer(root.."Buttons\\",id,{
        class="snow",stages=6,minEffect=3,x=0,y=0,width=w,height=h})
end

function palette.capInterior(spec)
    return {deposit(spec.id,spec.width,spec.height)}
end

local function motion(id,w,h,columns,rows)
    local function film(suffix,class)
        return palette.winterLayer(root.."Buttons\\",id..suffix,{
            class=class,minEffect=3,x=0,y=0,width=w,height=h,
            loop={columns=columns,rows=rows,frames=32,seconds=2.4}})
    end
    return film("S01","snowfall"),film("R04","meltwater")
end

local function strip(id,w,h,columns,rows)
    return {deposit(id,w,h),motion(id,w,h,columns,rows)}
end
-- One sheet per material for the standard twelve buttons. Other grids reuse
-- three individual silhouettes and a small number of moving patches.
local flakes,drops=motion("Button",45,45,4,8)
palette.buttonWeather={
    horizontal=strip("Row",562,45,2,16), vertical=strip("Column",45,562,16,2),
    tiles={deposit("ButtonA",45,45),deposit("ButtonB",45,45),deposit("ButtonC",45,45)},
    flakes=flakes,drops=drops,
    water={horizontal=palette.addRain({},"Row"),vertical=palette.addRain({},"Column"),
        tiles=palette.addRain({},"Button")},
}

-- Each native utility strip follows its first button. The artwork extends
-- to the last button only while both ends match the Studio measurement.
local function utility(key,id,first,span,height)
    local layers=palette.addRain(strip(id,span,height,4,8),id)
    local fog=palette.addFog(layers,"Main")
    fog.minEffect,fog.x,fog.y,fog.width,fog.height=3,0,0,span,3.5
    palette.RegisterProfile(key,"Camelot-"..id,{
        width=first,height=height,layers={},buttonFaces=true,
        immersive=layers,
    })
end
utility("actionmenu","Menu",32,302,40)
utility("actionbags","Bags",33,315,45)

-- The frozen lip reuses the chat veil with a much shallower fall. Its
-- narrow tips leave the progress colour and division marks readable.
function palette.xpInterior(spec)
    local layers={}
    for _,row in ipairs(palette.interior("chat")) do
        if row.class=="icefringe" or row.class=="meltwater" then
            row.height=row.loop and 15 or 10
            row.width=spec.width
            layers[#layers+1]=row
        end
    end
    return layers
end
