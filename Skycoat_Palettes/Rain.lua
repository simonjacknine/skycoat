local addonName,palette=...
local media="Interface\\AddOns\\"..addonName.."\\Media\\Rain\\"

-- Resolve paths once at registration. Reuse the four nested film poses in
-- reverse as the surface dries. All motion belongs to native flipbooks.
function palette.addRain(layers,name)
    -- Replace a legacy full-contour film in its original slot. An additional
    -- arc can drain independently of the flat ledges on a mixed frame.
    local filmIndex
    for i,layer in ipairs(layers) do
        if layer.class=="rainfilm" then filmIndex=i; break end
    end
    for _,spec in ipairs(palette.rainData[name]) do
        local row
        if spec.loop then
            row=palette.winterLayer(media,spec.id,spec)
            -- Strips and individual frames share the same native clock policy.
            -- Wind and lightning keep their own authored timing.
            if spec.class=="runoff" or spec.class=="rainfilm" or spec.class=="rain" or spec.class=="storm" then
                row.loop.water=true
            end
        else
            local phases={}
            for i=1,4 do phases[i]=media..spec.id..i..".tga" end
            row={point="TOPLEFT",relativePoint="TOPLEFT",class=spec.class,minEffect=spec.minEffect,motion=spec.motion,
                x=spec.x,y=spec.y,width=spec.width,height=spec.height,phases=phases}
        end
        if spec.class=="rainfilm" and filmIndex then
            layers[filmIndex]=row
            filmIndex=nil
        else
            layers[#layers+1]=row
        end
    end
    return layers
end

-- Adapt to the same exposed ledges as the winter strips. The bar adapter
-- owns grid fitting, partial rows and visibility when XP covers the edge.
local function strip(row,depth)
    return {depth=depth or row.height,phases=row.phases,loop=row.loop,
        motion=row.motion,motionVariants=row.motionVariants}
end
function palette.addBarRain(layers,name,bar)
    local top=palette.addRain({},name)
    local left=bar and palette.addRain({},"West")
    local right=bar and palette.addRain({},"East")
    local contacts={}
    for _,layer in ipairs(top) do contacts[layer.class]=strip(layer) end
    for i,layer in ipairs(left or top) do
        local row={class=layer.class,minEffect=layer.minEffect,top=contacts[layer.class]}
        if bar then
            -- Only falling rain crosses the air above a column. Residual
            -- water follows the two rails all the way to their lower ends.
            if not row.top then row.flanks=true end
            row.left=strip(layer,bar.left)
            row.right=strip(right[i],bar.right)
        else
            row.top.inset=layer.height-layer.y
        end
        layers[#layers+1]=row
    end
    if bar then
        -- Gusts and lightning stay above a column. Its two sides carry
        -- moving water only, even when the head has additional layers.
        for _,layer in ipairs(top) do
            if layer.class=="wind" or layer.class=="lightning" then
                layers[#layers+1]={class=layer.class,minEffect=layer.minEffect,headOnly=true,top=strip(layer)}
            end
        end
    end
end
