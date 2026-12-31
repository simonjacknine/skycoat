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

local function sandFlank(profile,shapes,x,top,bottom)
    local row=shapes.sandFlank
    if row then
        profile.layers[#profile.layers+1]=place(row,x-row.width/2,-top,1,(bottom-top)/row.height)
    end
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
    -- A fitted skin owns its own bounds and does not follow native atlas swaps.
    profile.targetCanvas,profile.layoutID,profile.alternateLayout=nil,nil,nil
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
local showers={rain=true,storm=true,runoff=true}
local function addMotion(shapes,profile,key,spec,g)
    if shapes.release then
        local corner=shapes.release[key]
        local edge=key=="player" and g.right or g.left
        local lip=place(corner,edge+corner.x,corner.y-g.top,1,1)
        if g.classic then
            -- The same corner survives a combat switch of the portrait.
            for _,family in ipairs(profile.variants) do table.insert(family,1,lip) end
        else
            table.insert(profile.layers,lip)
        end
    end
    if shapes.addSlides then shapes.addSlides(profile,key,spec,g) end
    if g.rim and shapes.addRain then shapes.addRain(profile,key,spec,g) end
end

local function edgePlate(layer,ref,outer,top,bottom)
    -- I05 paints the first 38.5 UI units below the contact. Leave the
    -- flight canvas intact unless a compact rail is shorter than that.
    local scale=math.min(1,(bottom-top)/39)
    local row=place(layer,outer+layer.x-ref.far,(layer.y+ref.top)*scale-top,1,scale)
    if scale<1 then
        row.fracture=copy(layer.fracture)
        local book=copy(layer.fracture.flipbook)
        book.height,book.offsetY=book.height*scale,book.offsetY*scale
        row.fracture.flipbook=book
    end
    return row
end

local function innerBead(layer,ref,player)
    local d=(layer.x+layer.width/2-ref.cx)*(player and 1 or -1)
    if d>28 and d<math.abs(ref.far-ref.cx)-8 then return d end
end

-- A raised portrait and the ledge below it do not have a common scale.
-- Fit the bottom strip once, but translate each detachable piece intact:
-- its flight and the resting texture must share the same origin and size.
local function unitWeather(profile,source,key,g)
    local ref=native[key]
    local player=key=="player"
    local rim,top,bottom=g.rim,g.top,g.bottom
    local outer=player and g.right or g.left
    local inner=rim and rim.foot or (player and g.left or g.right)
    local start=player and 30 or 159
    local sx=(outer-inner)/(ref.far-start)
    local function onFoot(x) return outer+(x-ref.far)*sx end
    local function socket(layer)
        local x=onFoot(layer.x+layer.width/2)
        return place(layer,x-layer.width/2,(player and 4 or 1.7)-bottom,1,1)
    end
    local full=g.full
    local span=full and (outer-rim.x)/(ref.far-ref.cx)
    local function inside(layer)
        local sy=(bottom-top)/(ref.bottom-ref.top)
        return place(layer,outer+(layer.x-ref.far)*span,(layer.y+ref.top)*sy-top,span,sy)
    end
    for _,layer in ipairs(source.layers) do
        local c=layer.class
        local row
        if air[c] and not showers[c] or rim and c=="sandstorm" and layer.loop and not layer.loop.support then
            -- The tracker gust operates on a short, wide header. Native
            -- unit sheets already include the full travel and soft edges.
            local scale=(rim and profile.width or g.right-g.left)/source.width
            local y=rim and rim.y-rim.radius or top
            row=place(layer,(rim and 0 or g.left)+layer.x*scale,layer.y-y,scale,1)
        elseif c=="glaze" and layer.fracture then
            row=edgePlate(layer,ref,outer,top,bottom)
        elseif c=="icicle" then
            row=socket(layer)
        elseif rim and c=="icefringe" then
            local scale=(outer-rim.x)/(ref.far-ref.cx)
            row=place(layer,outer+(layer.x-ref.far)*scale,layer.y+ref.bottom-bottom,scale,1)
        elseif c=="icechips" or c=="meltwater" then
            row=place(layer,onFoot(layer.x),layer.y+ref.bottom-bottom,sx,1)
        elseif full and c=="snow" and not layer.fracture and not layer.snowCover and not layer.snowCycle then
            row=inside(layer)
        elseif rim and c=="runoff" and layer.minEffect==3 then
            -- The outer lanes belong to BBFRain. Only the small beads on
            -- the inner shoulder and divider are missing from that book.
            local distance=innerBead(layer,ref,player)
            if distance then
                if full then row=inside(layer)
                elseif distance>45 then
                    row=place(layer,onFoot(layer.x),layer.y+(player and 30.5 or 26.8)-(bottom-13.5),sx,1)
                end
            end
        end
        if row then table.insert(profile.layers,row) end
    end
    for i,family in ipairs(source.variants or {}) do
        for _,layer in ipairs(family) do
            if layer.class=="icicle" then
                profile.variants=profile.variants or {}
                profile.variants[i]=profile.variants[i] or {}
                table.insert(profile.variants[i],socket(layer))
            end
        end
    end
    if full then
        for i,layer in ipairs(source.immersive) do profile.immersive[i]=inside(layer) end
    else
        local left=player and rim and rim.x+rim.radius or g.left
        local right=not player and rim and rim.x-rim.radius or g.right
        local startY=rim and rim.health or top
        for i,layer in ipairs(A.unitShapes.interior or {}) do
            profile.immersive[i]=place(layer,left,-startY,(right-left)/layer.width,(bottom-startY)/layer.height)
        end
        if rim then
            for _,layer in ipairs(A.unitShapes.insideRim or {}) do
                local s=rim.radius/33
                local row=place(layer,rim.x-33*s,33*s-rim.y,s,s)
                row.mirrorX=not player
                table.insert(profile.layers,row)
            end
        end
    end
end

-- One prepared placement per distinct silhouette. Gold and BBF's
-- unwinged silver share their motion tracks but have separate films.
local spine={gold=true,silver=true}
local goldOnly,silverOnly={gold=true},{silver=true}
local wingOnly,rareOnly={winged=true},{silverWinged=true}
local function dragonPlacements(spec)
    if not spec.dragonBank then return {spec} end
    local classic=spec.check==bbf.classicVisible
    local project=classic and bbf.classicOrnamentSpec or bbf.targetOrnamentSpec
    local plain,wing=spec,project(spec,"winged")
    plain.only,wing.only=spine,wingOnly
    local placements={plain,wing}
    if not classic then
        local rare=project(spec,"silverWinged")
        rare.only=rareOnly
        placements[3]=rare
    end
    return placements
end

local function dragonLayers(profile,player,placement,name,only)
    local wing=name=="winged" or name=="silverWinged"
    local elite=A.unitShapes.elite
    local layers=elite and elite[wing and "winged" or name]
    if not layers then return false end
    local w,h=profile.width,profile.height
    local width,height=w*placement.dragonW,h*placement.dragonH
    local sx,sy=width/(wing and 110 or 100),height/(wing and 90 or 100)
    for _,layer in ipairs(layers) do
        -- Mirror around the actual atlas, including its unequal margins.
        local x=player and width-(layer.x+layer.width)*sx or layer.x*sx
        local row=place(layer,placement.dragonX*w+x,layer.y*sy-placement.dragonY*h,sx,sy)
        row.mirrorX,row.onlyContours=player,only
        profile.layers[#profile.layers+1]=row
    end
    return true
end

local function rails(key,source,w,h,left,top,right,bottom,rim,spec)
    local shapes=A.unitShapes
    if not shapes or not shapes.rails or rim and not shapes.portrait then return end
    local profile={width=w,height=h,layers={},immersive={},unitFace=true,
        snowContinuity=true,snowCoverSalt=source.snowCoverSalt}
    if key=="target" then
        profile.targetFoot={icefringe=rim and "compact" or "hide",icicle="hide",icechips="hide",meltwater="hide",runoff="hide"}
        if not (rim and shapes.sandFlank) then profile.targetFoot.sand="still" end
    end
    -- The snout occupies the first six units of the painted upper
    -- ledge. Reduced health bars start below it and keep their own join.
    local dragons
    if spec and spec.dragon then
        dragons=dragonPlacements(spec)
        for _,d in ipairs(dragons) do
            local wing=d.dragon=="winged" or d.dragon=="silverWinged"
            local dx,dy=d.dragonX*w,d.dragonY*h
            if top-dy<=(wing and 25 or 30) then
                if key=="player" then left=dx+d.dragonW*w-6 else right=math.min(right,dx+6) end
            end
        end
        -- The small portrait at the root of the dragon sits on top of
        -- the target's name rail. Only the upper contact stops early.
        if key=="target" and spec.style=="forever" then right=math.min(right,rim.x-48) end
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
    local function fitRail(layer)
        local lower=layer.y < -20
        local class=layer.class
        if class=="meltwater" or (rim and class=="icefringe") or (air[class] and not showers[class]) then return end
        -- Raised portraits have their own impact and runoff geometry.
        if rim and shapes.addRain and showers[class] then return end
        if rim and class=="sandstorm" and layer.loop and not layer.loop.support then return end
        if rim and shapes.sandFlank and class=="sandstorm" and layer.loop and layer.loop.support=="sand" then
            sandFlank(profile,shapes,key=="player" and right or left,top,bottom)
        else
            local sy,y=.8,lower and bottom or top
            if class=="snow" or class=="sand" then
                -- Bodify leaves the name floating just above the metal.
                -- A low central saddle keeps the two shoulders full-height.
                if spec and (spec.style=="big" or spec.style=="xl" or spec.style=="noNameBg"
                    or spec.big=="big" or spec.big=="xl" or spec.noShadow) and shapes.ledge then
                    local badge=key=="target" and spec.dragon and shapes.guardedLedge
                    local bank=(badge or shapes.ledge)[class]
                    local row=place(bank,left,bank.y-top,(right-left)/bank.width,1)
                    row.mirrorX=key=="target"
                    add(row)
                    return
                end
                sy=rim and .84 or .64
            end
            add(rail(layer,lower and 34.25 or 7,y,sy,lower))
        end
    end
    for _,layer in ipairs(shapes.rails.layers) do fitRail(layer) end
    if rim then
        -- Scale from the painted outside radius. Glass uses the interior
        -- mask and must remain independent of the rim and its clearances.
        local portrait=shapes.portrait
        if dragons then
            profile.dragon=spec.dragon
            for _,d in ipairs(dragons) do
                if d.only==spine then
                    if not dragonLayers(profile,false,d,"gold",goldOnly)
                        or not dragonLayers(profile,false,d,"silver",silverOnly) then return end
                elseif not dragonLayers(profile,key=="player",d,d.dragon,d.only) then return end
            end
            if spec.style=="c60" then profile.contactCount=#profile.layers end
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
    local g={left=left,right=right,top=top,bottom=bottom,rim=rim,dragons=dragons,
        full=spec and spec.dragon and rim.health~=nil and not (key=="target" and spec.style=="forever")}
    unitWeather(profile,source,key,g)
    addMotion(shapes,profile,key,spec,g)
    return profile
end

-- A stock rim has room for one prepared ornament panel. Fold the BBF
-- self contacts into the NPC panel so a marked self-target cannot evict
-- either native boss shape. Air and the lower ledge remain shared.
local selfOnly={self=true}
function bbf.stockOrnaments(npc,selfFit,current)
    if not selfFit or not selfFit.contactCount or not npc or not npc.contourLayouts then return npc end
    local mode=current and "self" or npc.contour
    local cache=selfFit.ornaments or {}
    selfFit.ornaments=cache
    local result=cache[mode]
    if result and result.npc==npc then return result end
    result=copy(npc)
    result.npc,result.dragon,result.contour=npc,selfFit.dragon,mode
    result.contourLayouts=copy(npc.contourLayouts)
    result.contourLayouts.self=A.targetFrame.layout
    result.layoutID=result.contourLayouts[mode]
    result.layers={}
    for i,layer in ipairs(npc.layers) do
        if layer.contours then
            layer=copy(layer)
            layer.onlyContours=npc.contourLayouts
            layer.contours=copy(layer.contours)
            layer.contours.self=layer.contours[npc.contour]
        end
        result.layers[i]=layer
    end
    for i=1,selfFit.contactCount do
        local row=copy(selfFit.layers[i])
        row.onlyContours=selfOnly
        result.layers[#result.layers+1]=row
    end
    cache[mode]=result
    return result
end

-- The Classic PNG contains the entire border. Its two unit variants use
-- exactly opposite UVs, unlike the independent portrait masks underneath.
local classicSockets={145,172,214}
local function classic(key,source,spec)
    local player=key=="player"
    local contour=spec.ornament or "classic"
    local profile={width=232,height=100,unitFace=true,layers={},immersive={},
        contour=contour,contourLayouts={}}
    local prefix=player and "BetterBlizzFrames-Player-" or "BetterBlizzFrames-Target-"
    if not player then
        profile.targetFoot={icefringe="hide",icicle="hide",icechips="hide",runoff="hide",meltwater="hide"}
    end
    for _,layer in ipairs(A.unitShapes.classic) do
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
    local cx,cy=player and 76 or 158,player and 46 or 45
    local edge=player and 228.6 or 3.4
    -- Interior sheets include the portrait. Fit the full span from its
    -- centre to the exposed edge, retaining the native separator spacing.
    local span=(edge-cx)/(ref.far-ref.cx)
    local function interior(layer,sy)
        return place(layer,cx+(layer.x-ref.cx)*span,(layer.y+ref.top)*sy-21,span,sy)
    end
    local plate,tip,residue
    for _,layer in ipairs(source.layers) do
        local class=layer.class
        local row
        local custom=A.unitShapes.addRain and showers[class]
        if not custom and (air[class] or class=="sandstorm" and layer.loop and not layer.loop.support) then
            row=interior(layer,1)
        elseif class=="icechips" or class=="meltwater" then
            local sx=108/layer.width
            row=place(layer,left,layer.y+ref.bottom-66,sx,1)
        elseif class=="glaze" and layer.fracture then
            -- Translate the whole split. Its FlipBook and the intact
            -- plate share the same scale and origin.
            plate=edgePlate(layer,ref,edge,21,66)
        elseif class=="icicle" then
            tip=layer
        elseif class=="snow" and not layer.snowCover and not layer.snowCycle and not layer.fracture then
            residue=interior(layer,45.5/(ref.bottom-ref.top))
        elseif custom and class=="runoff" and layer.minEffect==3 then
            -- BBF supplies the outer arcs. Only retain R02 along the
            -- inside shoulder and the small ledges between the bars.
            if innerBead(layer,ref,player) then row=interior(layer,1) end
        elseif not custom and class=="runoff" and -layer.y>=ref.bottom-7 then
            local sx=108/(source.width-30)
            row=place(layer,left+(layer.x-(player and 30 or 0))*sx,layer.y+ref.bottom-66,sx,1)
        end
        if row then profile.layers[#profile.layers+1]=row end
    end
    sandFlank(profile,A.unitShapes,edge,21,66)
    for _,layer in ipairs(source.immersive or {}) do
        table.insert(profile.immersive,interior(layer,1))
    end
    glass(profile,source,cx,cy,62)
    -- Keep the contour banks independent of the native accessory set.
    -- Choose a clear socket between the short icicles on the shared foot.
    for i,family in ipairs(profile.variants or {}) do
        local icicle=tip
        for _,layer in ipairs(source.variants[i]) do
            if layer.class=="icicle" then icicle=layer end
        end
        if icicle then
            local center=player and classicSockets[1+(i-1)%#classicSockets] or 18
            table.insert(family,1,place(icicle,center-icicle.width/2,-63,1,1))
        end
        if plate then table.insert(family,1,plate) end
        if residue then table.insert(family,1,residue) end
    end
    addMotion(A.unitShapes,profile,key,spec,{left=left,right=left+108,top=21,bottom=66,classic=true,
        rim={x=cx,y=cy,radius=33}})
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
    elseif style=="big" or style=="xl" or style=="noNameBg" or spec.dragon then
        local reduced,open=style=="big",style=="noNameBg"
        local join=reduced and 66 or style=="xl" and 59 or open and 69.5 or 77
        local top=reduced and 19.5 or open and 29.5 or 11.5
        return rails(key,source,198,71,player and join or 2.5,top,
            player and 195.5 or 198-join,60,{x=player and 36.5 or 161.5,y=35.5,radius=33.3,
                foot=player and 59 or 139,diameter=60,
                health=not reduced and not open and style~="xl" and 29 or nil},spec)
    elseif style=="noMana" or style=="forever" then
        if not player then return unit(key,source,198,71,161.5,35.5,2.5,11.5,60,60) end
        return copy(source)
    end
    if not spec.hd and A.unitShapes and A.unitShapes.classic then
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
-- The live panel holds the fit strongly while it is in use. A cache entry
-- must not extend the lifetime of a retired bbfSpec and its backing frames.
local weakValues={__mode="v"}
function bbf.clearCache()
    for key in pairs(cache) do cache[key]=nil end
    bbf.clearPlayer()
    bbf.clearClassic()
end

local geometry={"style","width","height","left","top","right","bottom","mirrored","big","ornament","noShadow","hd",
    "dragon","dragonX","dragonY","dragonW","dragonH","dragonBank","parent","anchor","dragonPortrait","overlay"}
function bbf.fit(key,source,spec)
    if not source or not source.layers or not native[key] then return end
    local bucket=spec.dragonBank and "targetBank" or key=="target" and spec.dragon and "targetDragon" or key
    local last=cache[bucket]
    local cached=last and last.profile
    -- Retail rare and normal crops share the same contacts. Only the
    -- shorter minus-mob crop changes the fit within a given bar style.
    local minus=spec.retailArt=="Target-MinusMob-PortraitOn"
    if cached and last.source==source and last.minus==minus then
        local same=true
        for _,field in ipairs(geometry) do
            if last[field]~=spec[field] then same=false; break end
        end
        if same then return cached end
    end
    local profile=fit(key,source,spec)
    if not profile then return end
    last=setmetatable({source=source,profile=profile,minus=minus},weakValues)
    for _,field in ipairs(geometry) do last[field]=spec[field] end
    cache[bucket]=last
    return profile
end

local function targetFit(source,spec)
    local profile=bbf.fit("target",source,spec)
    if profile and spec.check then profile.bbfSpec=spec end
    return profile
end

-- Keep the plain and decorated panels ready on the same anchor. A target
-- can acquire its very first ornament in combat, independently of PlayerElite.
function bbf.fitTarget(source,spec,prepare)
    local classic=spec.check==bbf.classicVisible
    if not prepare or spec.left or classic and not bbf.classicDragonEnabled(spec) then
        return targetFit(source,spec)
    end
    local bare=spec
    if spec.dragon then
        bare=copy(spec)
        bare.dragon,bare.overlay,bare.ornament=nil,nil,nil
        bare.dragonX,bare.dragonY,bare.dragonW,bare.dragonH=nil,nil,nil,nil
    end
    local project=classic and bbf.classicOrnamentSpec or bbf.targetOrnamentSpec
    -- Cache one set of rows per rim, independent of the current target.
    -- Each selection keeps its own initial contour for an out-of-combat bind.
    local decorated=project(bare,"gold")
    decorated.dragonBank=true
    local plain,bank=targetFit(source,bare),targetFit(source,decorated)
    if not bank then return not spec.dragon and plain or nil end
    local shape=spec.dragon or "gold"
    bank.selections=bank.selections or {}
    local selected=bank.selections[shape]
    if not selected then
        selected=copy(bank)
        selected.preparedContours,selected.contour,selected.dragon=bank,shape,shape
        bank.selections[shape]=selected
    end
    selected.bbfSpec=bank.bbfSpec
    if spec.dragon then return selected,plain end
    return plain,selected
end
