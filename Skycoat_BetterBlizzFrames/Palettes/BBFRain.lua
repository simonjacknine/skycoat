local addon,palette=...
palette.onPalettes(function()
    -- Register the books once. A change of skin only fits their anchors.
    -- Coordinates are local to the painted rim, positive Y down.
    local books={}
    local rain="Interface\\AddOns\\"..addon.."\\Media\\Rain\\"
    local function register(name)
        local rows=palette.rainLayers({},palette.rainData["BBF"..name],rain)
        palette.configureRows(rows)
        books[name]=rows
    end
    register("Bar")
    register("Edge")
    register("Rim")
    for _,side in ipairs({"Left","Right"}) do
        for _,shape in ipairs({"Wing","Spine","ClassicWing","ClassicSpine"}) do
            register(shape..side)
        end
    end

    local function add(profile,layer,x,y,sx,sy,contours)
        local row={}
        for k,v in pairs(layer) do row[k]=v end
        row.x,row.y=x+layer.x*sx,layer.y*sy-y
        row.width,row.height=layer.width*sx,layer.height*sy
        row.onlyContours=contours
        profile.layers[#profile.layers+1]=row
    end

    -- R01 and W02 reach the rim at y=0. R04 centres move with the
    -- lower ledge while each pre-cropped drop retains its own aspect ratio.
    local outlets={}
    local media=palette.sharedMedia.."Rain\\"
    for _,spec in ipairs(palette.playerRain) do
        if spec.outlet then
            local row=palette.winterLayer(media,spec.id,spec,nil,"Rain")
            row.outlet=spec.outlet
            outlets[#outlets+1]=row
        end
    end
    palette.configureRows(outlets)

    local function bar(profile,player,g)
        local left,right=g.left,g.right
        local a,b=left,right
        if g.rim.foot then
            if player then a=g.rim.foot else b=g.rim.foot end
        end
        for _,layer in ipairs(books.Bar) do
            add(profile,layer,left,g.top,(right-left)/128,1)
        end
        for _,layer in ipairs(outlets) do
            local point=layer.outlet
            add(profile,layer,a+(b-a)*point.at-point.x,g.bottom-point.y,1,1)
        end
        local edge=player and right or left
        if g.classic then edge=player and 228.6 or 3.4 end
        for _,layer in ipairs(books.Edge) do
            if layer.class=="runoff" then
                add(profile,layer,edge,g.bottom,1,1)
            else
                add(profile,layer,edge,g.top,1,(g.bottom-g.top)/46)
            end
        end
    end

    local function crown(profile,name,x,y,sx,sy,only)
        for _,layer in ipairs(books[name]) do add(profile,layer,x,y,sx,sy,only) end
    end
    local plain,winged,spiked={classic=true},{elite=true,rareElite=true},{rare=true}
    function palette.unitShapes.addRain(profile,key,spec,g)
        local player=key=="player"
        local side=player and "Left" or "Right"
        local rim=g.rim
        bar(profile,player,g)
        if g.classic then
            -- The Classic art can change in combat without moving the anchor.
            crown(profile,"Rim",player and 74 or 158,45,34/32,34/32,plain)
            crown(profile,"ClassicWing"..side,0,0,1,1,winged)
            crown(profile,"ClassicSpine"..side,0,0,1,1,spiked)
        elseif g.dragons then
            local w,h=profile.width,profile.height
            for _,d in ipairs(g.dragons) do
                local wing=d.dragon=="winged" or d.dragon=="silverWinged"
                crown(profile,(wing and "Wing" or "Spine")..side,d.dragonX*w,d.dragonY*h,
                    d.dragonW*w/(wing and 110 or 100),d.dragonH*h/(wing and 90 or 100),d.only)
            end
        else
            local scale=(rim.radius-1)/32
            crown(profile,"Rim",rim.x,rim.y,scale,scale)
        end
    end
end)
