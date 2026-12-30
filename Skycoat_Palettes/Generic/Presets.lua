-- Build only the requested family, once. Never modify a layer belonging to
-- a native profile. Coordinates are authored UI units at the contact line.
local addon,palette=...
local media="Interface\\AddOns\\"..addon.."\\Media\\"
local winterLayer,configureRows=palette.winterLayer,palette.configureRows
local buttons,arc,flurries=palette.buttonWeather,palette.portraitArc.arc,palette.flurries
-- Air follows the entire painted width. Contacts keep their authored sockets
-- and gravity follows the material that feeds it, even for shared classes.
local air={mask=media.."GenericAir.tga",overhang=.10}
local gravity={runoff=true,snowslide=true,meltwater=true,icicle=true,icechips=true}
local function band(row)
    if gravity[row.class] or row.loop and row.loop.support=="sand" then return "gravity" end
    if row.loop and row.class~="rainfilm" then return "atmosphere" end
    return "surface"
end
local function flurry(name)
    return winterLayer(media.."Harmony\\",name.."S01",flurries[name],nil,"Harmony")
end

local function place(source,point,anchor,x,y,width,height)
    local layer={}
    for k,v in pairs(source) do layer[k]=v end
    layer.point,layer.relativePoint,layer.x,layer.y=point,anchor,x,y
    layer.width,layer.height=width,height
    return layer
end

local function cap()
    return winterLayer(media.."ActionBarVertical\\","Bar4HeadS02",
        {class="snow",stages=9,thaw="Bar4HeadR05"})
end

local function strip(id,folder,width,height)
    return winterLayer(media..folder.."\\",id.."S02",
        {class="snow",stages=9,thaw=id.."R05",width=width,height=height})
end

local function slides(rows,scale)
    local grid=palette.actionWinter[2]
    for _,side in ipairs({"Left","Right"}) do
        local source=winterLayer(media.."ActionBar\\",grid.id..side.."S04Slide",
            {class="snowslide",minEffect=2,loop=grid.flanks.loop},nil,"ActionBar")
        local west=side=="Left"
        rows[#rows+1]=place(source,west and "TOPRIGHT" or "TOPLEFT",west and "TOPLEFT" or "TOPRIGHT",
            0,8*scale,5*scale,53*scale)
    end
end

-- Keep the release book on the same socket as the growing tip. Small
-- controls use a short fringe instead of a flight into the next control.
local function addTip(rows)
    rows[#rows+1]=place(palette.winterTip({0,0}),"TOPRIGHT","BOTTOMRIGHT",-2,2,16,32)
end

local function fringe(id)
    local row=winterLayer(media.."Minimap\\StandardRing\\",id,
        palette.minimapWinter.layers[id],nil,"Minimap.StandardRing")
    row.minEffect=2
    return row
end

local function rectangular()
    local head=cap()
    local left=place(head,"BOTTOMLEFT","TOPLEFT",-2,-1,30.6,8.4)
    local right=place(head,"BOTTOMRIGHT","TOPRIGHT",2,-1,30.6,8.4)
    left.mirrorX=true
    -- Only the passive film and deposits are mirrored. Each outlet owns
    -- an independent native clock and gravity always points down.
    local film=palette.addRain({},"Button")[1]
    local dune=palette.sandLayers("Head",true)[1]
    local first,last
    for _,row in ipairs(palette.addRain({},"Header")) do
        if row.class=="runoff" then first,last=first or row,row end
    end
    local function endcap(rows,side,outlet)
        local west=side=="LEFT"
        local edge="TOP"..side
        local x=west and -2 or 2
        local function deposit(source,h)
            local row=place(source,"BOTTOM"..side,edge,x,-1,30.6,h)
            row.mirrorX=west
            row.minEffect=1
            rows[#rows+1]=row
        end
        deposit(film,5)
        deposit(dune,16.8)
        rows[#rows+1]=place(outlet,edge,edge,0,1,outlet.width,outlet.height)
        local spill=place(palette.shortFlank,west and "TOPRIGHT" or "TOPLEFT",edge,-x,1,5,50)
        spill.motionKey,spill.minEffect="generic.rect.grains."..side,2
        rows[#rows+1]=spill
    end
    local rail=strip("Rail","Tracker",269,14.4)
    rail.y=-1.4 -- extra bottom padding below the tracker's painted contact
    local grid=strip("Grid","ActionBar",562,18)
    local wide=strip("XP","ActionBar",1020,14)
    local function book(folder,id,w,h)
        return winterLayer(media..folder.."\\",id,{class="snowfall",width=w,height=h,
            loop={columns=2,rows=16,frames=32,seconds=2.4},motionKey="generic.rect.flakes"})
    end
    -- Each pair of vertical offsets selects one pre-baked feather lane
    -- of ActionWetEnds. The two outer anchors follow the clip automatically.
    local function weather(name)
        local layers=palette.addRain({},name)
        palette.addSand(layers,name)
        palette.addFog(layers,name)
        return layers
    end
    local standard,long=weather("Grid"),weather("XP")
    local function bucket(width,cover,flakes,top,bottom)
        -- The contact clip ends one unit below the host's upper edge.
        -- Keep the same landing line when anchoring air directly to the host.
        local bank=place(cover,"BOTTOM","BOTTOM",0,cover.y or 0,cover.width,cover.height)
        local lane=place(flakes,"BOTTOM","TOP",0,0,flakes.width,flakes.height)
        bank.center,lane.motionKey=true,"generic.rect.flakes"
        local rows={left,right,bank,lane}
        for _,source in ipairs(width<=600 and standard or long) do
            local row=place(source,"BOTTOM","TOP",0,-1,source.width,source.height)
            local region=band(row)
            if region=="surface" then
                row.relativePoint,row.y,row.center="BOTTOM",0,true
            elseif region=="gravity" then
                -- The row of tiny drops spans the rim, not the air above it.
                row.spanExtra=0
            end
            -- The original lightning is off-centre in the source strip.
            if row.class=="lightning" then row.x=width<=600 and -140 or -100 end
            rows[#rows+1]=row
        end
        endcap(rows,"LEFT",first)
        endcap(rows,"RIGHT",last)
        slides(rows,1)
        addTip(rows)
        return {width=width,height=40,minWidth=80,minHeight=12,maxWidth=width,
            clip={left=21,right=21,top=44,bottom=-1,
                mask="Interface\\AddOns\\Skycoat\\Media\\ActionWetEnds.tga",
                maskTop=top,maskBottom=bottom},
            layers=rows}
    end
    return {
        bucket(192,rail,flurry("Header"),32,-2016),
        bucket(308,rail,book("Tracker","RailS01",269,26),160,-1888),
        bucket(460,grid,flurry("Sill"),416,-1632),
        bucket(600,grid,book("ActionBar","GridS01",562,44),672,-1376),
        bucket(1060,wide,flurry("XP"),1184,-864),
    }
end

-- Reuse the first rounded lane from the action bar mask. Keep moving
-- grains, runoff and slides outside it so the fall path remains open.
local function rounded()
    local profiles=rectangular()
    for _,profile in ipairs(profiles) do
        local ends={}
        profile.clip.shoulderMask="Interface\\AddOns\\Skycoat\\Media\\ActionSnowEnds.tga"
        profile.clip.shoulders=ends
        for _,layer in ipairs(profile.layers) do
            if layer.point=="BOTTOMLEFT" or layer.point=="BOTTOMRIGHT" then
                ends[#ends+1]=layer
                layer.shoulder=#ends
            elseif band(layer)=="gravity" and layer.loop then
                -- Outlets need a visible rim, but the mask would crop the fall.
                layer.waitForShoulders=true
            end
        end
    end
    return profiles
end

-- Compact water and the moving sheets use the same measured contacts as
-- the gamepad. Build only the requested family, once per authored size.
local function addWater(rows,water,scale)
    for _,row in ipairs(water) do
        rows[#rows+1]=place(row,"TOPLEFT","CENTER",row.x*scale,row.y*scale,
            row.width*scale,row.height*scale)
    end
end

local function square()
    local head=cap()
    local water=palette.addRain({},"PadSquare")
    local rim,drops=fringe("HeaderI03"),fringe("HeaderR04")
    local air=palette.addRain({},"Head")
    palette.addSand(air,"Head")
    palette.addFog(air,"Head")
    local function slot(size,h)
        local flakes=place(buttons.flakes,"CENTER","CENTER",0,0,size,size)
        flakes.minEffect=1
        local rows={
            place(head,"BOTTOM","TOP",0,-1,size,h),
            place(buttons.tiles[1],"CENTER","CENTER",0,0,size,size),flakes,
        }
        addWater(rows,water,size/40)
        for _,row in ipairs(air) do
            rows[#rows+1]=place(row,"BOTTOM","TOP",0,-1,size,size*row.height/row.width)
        end
        slides(rows,size/45)
        for _,row in ipairs({rim,drops}) do
            local k=size/row.width
            rows[#rows+1]=place(row,"TOP","BOTTOM",0,(23+row.y)*k,size,row.height*k)
        end
        return {width=size,height=size,uniform=true,layers=rows}
    end
    local profiles={}
    for _,size in ipairs({24,28,32,36,40,45,48,56,64,72,80,96}) do
        -- Preserve the quarter-unit contact pitch of the original four slots.
        profiles[#profiles+1]=slot(size,math.floor(size*14/51*4+.5)/4)
    end
    return profiles
end

local function circular()
    local water=palette.addRain({},"PadRound")
    -- Only atmospheric lanes come from the full-size minimap. Keep its
    -- many individual drainage outlets off small circular contacts.
    local air={}
    for _,spec in ipairs(palette.rainData.Ring) do
        if spec.class~="rainfilm" and spec.class~="runoff" then air[#air+1]=spec end
    end
    local lanes=palette.rainLayers({},air,media.."Rain\\")
    lanes[#lanes+1]=palette.sandLayers("Ring")[2]
    palette.addFog(lanes,"Ring")
    lanes[#lanes+1]=fringe("I03")
    lanes[#lanes+1]=fringe("R04")
    lanes[#lanes+1]=palette.emitter("RingLeft")
    lanes[#lanes+1]=palette.emitter("RingRight")
    local function ring(size,canvas)
        local flakes=place(buttons.flakes,"CENTER","CENTER",0,0,size,size)
        flakes.center,flakes.minEffect=true,1
        local rows={place(arc[1],"CENTER","CENTER",0,0,canvas,canvas),
            place(arc[3],"CENTER","CENTER",0,0,canvas,canvas),flakes,
            place(arc[2],"CENTER","CENTER",0,0,canvas,canvas)}
        addWater(rows,water,size/38)
        -- The painted diameter of the minimap is 207.6 around (126.5,126.5).
        local k=size/207.6
        for _,row in ipairs(lanes) do
            rows[#rows+1]=place(row,"TOPLEFT","CENTER",(row.x-126.5)*k,(row.y+126.5)*k,
                row.width*k,row.height*k)
        end
        return {width=size,height=size,uniform=true,
            clip={mask="Interface\\CharacterFrame\\TempPortraitAlphaMask"},layers=rows}
    end
    -- The painted diameter occupies 192 of the 256 source units.
    local profiles={}
    for _,size in ipairs({32,36,40,48,56,64,80,96,120,128,144,160,192,224,256}) do
        profiles[#profiles+1]=ring(size,size*256/192)
    end
    return profiles
end

-- Solid side banks clip at the foot. Moving trails keep the same starting
-- sockets on the outer frame so they can fade below the foot.
local function vertical()
    local rows={}
    local bar=palette.actionVertical.bars[1]
    local function add(strip,source,point,anchor,x,y,w,h)
        local row=place(strip,point,anchor,x,y,w,h)
        row.class,row.minEffect=source.class,source.minEffect
        rows[#rows+1]=row
        return row
    end
    local function flank(source,strip,point,x)
        local lift=source.class=="snowslide" and 8 or 0
        local row=add(strip,source,point,point,x,lift,strip.depth,562+lift)
        if band(row)=="surface" then
            row.x,row.y,row.center=0,lift-8,true
        else
            row.trail=true
        end
    end
    for _,source in ipairs(palette.verticalStrips) do
        if source.top then
            local extra=source.headOnly and 0 or bar.left+bar.right
            local x=source.headOnly and 0 or -bar.left
            local row=add(source.top,source,"BOTTOMLEFT","TOPLEFT",x,0,45+extra,source.top.depth)
            row.spanExtra=extra
        end
        if source.left then
            flank(source,source.left,"TOPLEFT",-bar.left)
            flank(source,source.right,"TOPRIGHT",bar.right)
        end
    end
    addTip(rows)
    return {{width=45,height=562,minWidth=32,maxWidth=64,minHeight=80,maxHeight=562,
        clip={vertical=true,left=-bar.left,right=-bar.right,top=8,bottom=0},layers=rows}}
end

local builders={
    rect_3slice_pixelborder=rectangular,rect_3slice_rounded=rounded,
    grid_slot_square=square,
    circle_ring_standard=circular,rail_vertical=vertical,
}
local cache={}
function palette.genericPreset(name)
    if not builders[name] then return end
    if not cache[name] then
        local buckets=builders[name]()
        for _,profile in ipairs(buckets) do
            profile.air=air
            for _,row in ipairs(profile.layers) do row.band=band(row) end
            configureRows(profile.layers)
        end
        cache[name]=buckets
    end
    return cache[name]
end
