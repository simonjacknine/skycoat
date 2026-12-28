local _,A=...
local bbf=A.bbf

-- Measured contacts on the rim, in texture units from TOPLEFT (Y down).
-- Work in the painted area, not the footprint of the 232 x 100 button.
local native={
    player={cx=36.5,far=195.5,top=11.5,bottom=60},
    target={cx=157.5,far=2.7,top=8.4,bottom=55.2},
}
local function copy(t)
    local result={}
    for k,v in pairs(t) do result[k]=v end
    return result
end

local function place(layer,x,y,sx,sy)
    local row=copy(layer)
    row.x,row.y=x,y
    row.width,row.height=layer.width*sx,layer.height*sy
    return row
end

local function glass(profile,source,cx,cy,size)
    if not source.variants then return end
    profile.variants={}
    for i,rows in ipairs(source.variants) do
        for _,layer in ipairs(rows) do
            if layer.glass then
                profile.variants[i]={place(layer,cx-size/2,size/2-cy,size/layer.width,size/layer.height)}
            end
        end
    end
end

-- Keep the unit palette's socket positions, motion paths and compact
-- icicles together. Only the portrait glass needs its own circular fit.
local function unit(key,source,w,h,cx,cy,far,top,bottom,diameter)
    local ref=native[key]
    local sx,sy=(far-cx)/(ref.far-ref.cx),(bottom-top)/(ref.bottom-ref.top)
    local dx,dy=cx/sx-ref.cx,ref.top-top/sy
    local function shifted(rows,portrait)
        if not rows then return end
        local result={}
        for i,layer in ipairs(rows) do
            local row=copy(layer)
            row.x,row.y=layer.x+dx,layer.y+dy
            if portrait and layer.glass then
                row.width,row.height=diameter/sx,diameter/sy
                row.x,row.y=cx/sx-row.width/2,row.height/2-cy/sy
            end
            result[i]=row
        end
        return result
    end
    local profile=copy(source)
    profile.width,profile.height=w/sx,h/sy
    profile.layers,profile.immersive=shifted(source.layers),shifted(source.immersive)
    if source.variants then
        profile.variants={}
        for i,rows in ipairs(source.variants) do profile.variants[i]=shifted(rows,true) end
    end
    return profile
end

-- The reduced health bar moves independently of the portrait. Compose
-- its two ledges and circular cap from the palette's existing materials.
-- Transparent margins on portrait-off sheets must stay completely clear.
local air={snowfall=true,snowdrift=true,rain=true,storm=true,wind=true,lightning=true,icewind=true,fog=true}
local function rails(key,source,w,h,left,top,right,bottom,rim,spec)
    local shapes=source.unitShapes
    if not shapes or not shapes.rails or rim and not shapes.portrait then return end
    local profile={width=w,height=h,layers={},immersive={},unitFace=true,
        snowContinuity=true,snowCoverSalt=source.snowCoverSalt}
    if key=="target" then
        profile.targetFoot={icefringe="hide",meltwater="hide",runoff="hide",sandstorm="hide"}
    end
    -- The snout occupies the first six units of the painted upper
    -- ledge. Reduced health bars start below it and keep their own join.
    if spec and spec.dragon then
        local wing=spec.dragon=="winged"
        local dx,dy=spec.dragonX*w,spec.dragonY*h
        if top-dy<=(wing and 25 or 30) then
            if key=="player" then left=dx+spec.dragonW*w-6 else right=dx+6 end
        end
    end
    local function add(layer) table.insert(profile.layers,layer) end
    local function rail(layer,contact,y,sy,lower)
        local a,b=left,right
        if lower and rim then
            if key=="player" then a=rim.foot else b=rim.foot end
        end
        local sx=(b-a)/269
        return place(layer,a+(layer.x-12)*sx,(layer.y+contact)*sy-y,sx,sy)
    end
    for _,layer in ipairs(shapes.rails.layers) do
        local lower=layer.y < -20
        local class=layer.class
        local dust=class=="sandstorm" and layer.loop and not layer.loop.support
        if rim and (air[class] or dust) and not lower then
            -- A single continuous weather pass spans both surfaces.
            add(place(layer,(layer.x-12)*w/269,layer.y+7-math.min(top,rim.y-rim.radius),w/269,1))
        else
            local sy=.8
            if class=="snow" or class=="sand" then sy=rim and .64 or .42 end
            add(rail(layer,lower and 34.25 or 7,lower and bottom or top,sy,lower))
        end
    end
    for i,layer in ipairs(shapes.rails.immersive or {}) do
        if rim then
            -- The interior passes the widest part of the portrait even
            -- when the two ledges meet its narrower shoulders.
            local a=key=="player" and rim.x+rim.radius or left
            local b=key=="target" and rim.x-rim.radius or right
            local start=rim.health or top
            local sx,sy=(b-a)/269,(bottom-start)/27.25
            profile.immersive[i]=place(layer,a+(layer.x-12)*sx,(layer.y+7)*sy-start,sx,sy)
        else
            profile.immersive[i]=rail(layer,7,top,(bottom-top)/27.25)
        end
    end
    if rim then
        -- Scale from the painted outside radius. Glass uses the interior
        -- mask and must remain independent of the rim and its clearances.
        local portrait=shapes.portrait
        if spec and spec.dragon then
            local layers=shapes.elite and shapes.elite[spec.dragon]
            if not layers then return end
            profile.dragon=spec.dragon
            local wing=spec.dragon=="winged"
            local width,height=w*spec.dragonW,h*spec.dragonH
            local sx,sy=width/(wing and 110 or 100),height/(wing and 90 or 100)
            for _,layer in ipairs(layers) do
                -- Mirror around the actual atlas, including its unequal
                -- transparent margins. Only the player's dragon is flipped.
                local x=key=="player" and width-(layer.x+layer.width)*sx or layer.x*sx
                local row=place(layer,spec.dragonX*w+x,layer.y*sy-spec.dragonY*h,sx,sy)
                row.mirrorX=key=="player"
                add(row)
            end
        else
            local scale=rim.radius/portrait.radius
            for _,layer in ipairs(rim.flat and portrait.flat or portrait.arc) do
                local row=place(layer,rim.x+layer.x*scale,layer.y*scale-rim.y,scale,scale)
                row.mirrorX=key=="target"
                add(row)
            end
        end
        profile.variants={}
        local x,y=rim.glassX or rim.x,rim.glassY or rim.y
        local half=rim.diameter/2
        for i,layer in ipairs(portrait.glass) do
            local row=place(layer,x-half,half-y,rim.diameter/layer.width,rim.diameter/layer.height)
            row.mirrorX=key=="target"
            profile.variants[i]={row}
        end
    end
    return profile
end

-- The Classic PNG contains the entire border. Its two unit variants use
-- exactly opposite UVs, unlike the independent portrait masks underneath.
local function classic(key,source,spec)
    local player=key=="player"
    local contour=spec.ornament or "classic"
    local profile={width=232,height=100,unitFace=true,layers={},immersive={},
        contour=contour,contourLayouts={}}
    local prefix=player and "BetterBlizzFrames-Player-" or "BetterBlizzFrames-Target-"
    if not player then
        profile.targetFoot={icefringe="hide",icechips="hide",runoff="hide",meltwater="hide"}
    end
    for _,layer in ipairs(source.unitShapes.classic) do
        local row=copy(layer)
        local bank=layer.contours[contour]
        if not bank then return end
        row.phases,row.thaw,row.mirrorX=bank.phases,bank.thaw,player
        profile.layers[#profile.layers+1]=row
    end
    for name in pairs(profile.layers[1].contours) do
        profile.contourLayouts[name]=prefix..(spec.big and "classicBig" or name)
    end
    -- Falling and drifting particles span the frame once. Drops and chips
    -- leave only the straight bottom ledge, clear of the level medallion.
    local ref=native[key]
    local left=player and 119 or 5
    for _,layer in ipairs(source.layers) do
        local class=layer.class
        local row
        if air[class] or class=="sandstorm" and layer.loop and not layer.loop.support then
            row=place(layer,layer.x*232/source.width,layer.y+ref.top-14,232/source.width,1)
        elseif class=="icechips" or class=="meltwater" then
            local sx=108/layer.width
            row=place(layer,left,layer.y+ref.bottom-66,sx,1)
        elseif class=="runoff" and -layer.y>=ref.bottom-7 then
            local sx=108/(source.width-30)
            row=place(layer,left+(layer.x-(player and 30 or 0))*sx,layer.y+ref.bottom-66,sx,1)
        end
        if row then profile.layers[#profile.layers+1]=row end
    end
    for _,layer in ipairs(source.immersive or {}) do
        if layer.class=="snowfall" or layer.class=="meltwater" then
            local sx,sy=108/layer.width,43/layer.height
            table.insert(profile.immersive,place(layer,left,-22,sx,sy))
        end
    end
    glass(profile,source,player and 76 or 158,player and 46 or 45,62)
    return profile
end

local function fit(key,source,spec)
    local player=key=="player"
    local style=spec.style
    if spec.left then
        return rails(key,source,spec.width,spec.height,spec.left,spec.top,spec.right,spec.bottom)
    elseif style=="c60" and spec.dragon then
        return rails(key,source,194,68,2.7,8.4,118,55.2,
            {x=157.5,y=32,radius=31.5,foot=134,diameter=58,health=23.5},spec)
    elseif style=="retail" or style=="prepatch" then
        local whole=player and not spec.mirrored
        local w,h=whole and 198 or 192,whole and 71 or 67
        local pre=style=="prepatch"
        local rim
        if whole then
            rim={x=pre and 37.1 or 36.9,y=pre and 34.9 or 34.7,radius=pre and 32.5 or 31.7,
                flat=true,foot=pre and 70 or 69,glassX=37,glassY=35,diameter=60}
        else
            rim={x=pre and 157.1 or 156.8,y=pre and 31.7 or 31.4,radius=pre and 30.7 or 30.1,
                foot=pre and 137.5 or 139,glassX=156.5,glassY=31.5,diameter=58}
        end
        local minus=spec.retailArt=="Target-MinusMob-PortraitOn"
        local top,join=whole and 11.5 or minus and 8.5 or 9,whole and 58 or 136
        if spec.big=="xl" then
            top,join=whole and 13 or 10.5,whole and (pre and 62.5 or 60) or (pre and 132.5 or 134.5)
        elseif spec.big=="big" then
            top,join=whole and 17 or 15,whole and (pre and 65.5 or 64.5) or (pre and 129.5 or 130)
        elseif spec.noShadow then
            top,join=whole and 25 or minus and 22 or 22.5,whole and 67.5 or 127
        else
            -- The outer shelf sits above the name. Interior frost starts
            -- at the measured health bar, leaving the name field open.
            rim.health=whole and 26 or minus and 23 or 23.5
        end
        if minus then rim.foot=131 end
        local left,right=whole and join or 1.5,whole and 194 or join
        if spec.mirrored then
            rim.x,rim.foot,rim.glassX=w-rim.x,w-rim.foot,w-rim.glassX
            left,right=w-right,w-left
        end
        return rails(key,source,w,h,left,top,right,whole and 59.5 or minus and 47.5 or 56.5,rim,spec)
    elseif spec.dragon and style:sub(1,7)=="classic" then
        -- Classic HD paints a separate ornament over a mirrored 232x100
        -- sheet. The two 62-unit portrait masks have independent offsets.
        return rails(key,source,232,100,player and 112 or 5,21,player and 227 or 120,66,
            {x=player and 76 or 158,y=player and 46 or 45,radius=33,
                foot=player and 102 or 130,diameter=62,health=not spec.big and 41 or nil},spec)
    elseif style=="big" or style=="noNameBg" or spec.dragon then
        local reduced,open=style=="big",style=="noNameBg"
        local join=reduced and 66 or open and 69.5 or 77
        local top=reduced and 19.5 or open and 29.5 or 11.5
        return rails(key,source,198,71,player and join or 2.5,top,
            player and 195.5 or 198-join,60,{x=player and 36.5 or 161.5,y=35.5,radius=33.3,
                foot=player and 59 or 139,diameter=60,
                health=not reduced and not open and style~="xl" and 29 or nil},spec)
    elseif style=="xl" or style=="noMana" or style=="forever" then
        if not player then return unit(key,source,198,71,161.5,35.5,2.5,11.5,60,60) end
        return copy(source)
    end
    if not spec.hd and source.unitShapes and source.unitShapes.classic then
        return classic(key,source,spec)
    end
    -- Classic HD dragons are separate atlas regions, not part of this sheet.
    local profile=unit(key,source,232,100,player and 76 or 158,player and 46 or 45,
        player and 227 or 5,21,66,62)
    profile.atContainerLevel=nil
    return profile
end

-- Bound the cache even when a slider resizes Pixel Border. Keep the
-- target's separate ornament independent of the plain fit on the same rim.
local cache={}
local geometry={"style","width","height","left","top","right","bottom","mirrored","big","ornament","retailArt","noShadow",
    "dragon","dragonX","dragonY","dragonW","dragonH"}
function bbf.fit(key,source,spec)
    if not source or not source.layers or not native[key] then return end
    local bucket=key=="target" and spec.dragon and "targetDragon" or key
    local last=cache[bucket]
    if last and last.source==source then
        local same=true
        for _,field in ipairs(geometry) do
            if last[field]~=spec[field] then same=false; break end
        end
        if same then return last.profile end
    end
    local profile=fit(key,source,spec)
    if not profile then return end
    last={source=source,profile=profile}
    for _,field in ipairs(geometry) do last[field]=spec[field] end
    cache[bucket]=last
    return profile
end
