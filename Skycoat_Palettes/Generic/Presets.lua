-- Build only the requested family, once. Never modify a layer belonging to
-- a native profile. Coordinates are authored UI units at the contact line.
local addon,palette=...
local media="Interface\\AddOns\\"..addon.."\\Media\\"
local winterLayer,configureRows=palette.winterLayer,palette.configureRows
local buttons,arc,flurries=palette.buttonWeather,palette.portraitArc.arc,palette.flurries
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

local function rectangular()
    local head=cap()
    local left=place(head,"BOTTOMLEFT","TOPLEFT",-2,-1,30.6,8.4)
    local right=place(head,"BOTTOMRIGHT","TOPRIGHT",2,-1,30.6,8.4)
    left.mirrorX=true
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
    local function bucket(width,cover,flakes,top,bottom)
        -- The clip overlaps the feathered inner edge of each cap. Both the
        -- material and the flurry keep their complete authored canvas.
        local bank=place(cover,"BOTTOM","BOTTOM",0,cover.y or 0,cover.width,cover.height)
        local lane=place(flakes,"BOTTOM","BOTTOM",0,1,flakes.width,flakes.height)
        bank.center,lane.center,lane.motionKey=true,true,"generic.rect.flakes"
        return {width=width,height=40,minWidth=80,minHeight=12,maxWidth=width,
            clip={left=21,right=21,top=44,bottom=-1,
                mask="Interface\\AddOns\\Skycoat\\Media\\ActionWetEnds.tga",
                maskTop=top,maskBottom=bottom},
            layers={left,right,bank,lane}}
    end
    return {
        bucket(192,rail,flurry("Header"),32,-2016),
        bucket(308,rail,book("Tracker","RailS01",269,26),160,-1888),
        bucket(460,grid,flurry("Sill"),416,-1632),
        bucket(600,grid,book("ActionBar","GridS01",562,44),672,-1376),
        bucket(1060,wide,flurry("XP"),1184,-864),
    }
end

local function square()
    local head=cap()
    local function slot(size,h)
        local flakes=place(buttons.flakes,"CENTER","CENTER",0,0,size,size)
        flakes.minEffect=1
        return {width=size,height=size,exact=true,layers={
            place(head,"BOTTOM","TOP",0,-1,size,h),
            place(buttons.tiles[1],"CENTER","CENTER",0,0,size,size),flakes,
        }}
    end
    return {slot(32,8.75),slot(36,10),slot(40,11),slot(45,12.25)}
end

local function circular()
    local function ring(size,canvas)
        local flakes=place(buttons.flakes,"CENTER","CENTER",0,0,size,size)
        flakes.center,flakes.minEffect=true,1
        return {width=size,height=size,exact=true,
            clip={mask="Interface\\CharacterFrame\\TempPortraitAlphaMask"},
            layers={place(arc[1],"CENTER","CENTER",0,0,canvas,canvas),
                place(arc[3],"CENTER","CENTER",0,0,canvas,canvas),flakes}}
    end
    -- The painted diameter occupies 192 of the 256 source units.
    return {ring(36,48),ring(48,64),ring(96,128),ring(120,160),ring(192,256)}
end

local builders={rect_3slice_pixelborder=rectangular,grid_slot_square=square,circle_ring_standard=circular}
local cache={}
function palette.genericPreset(name)
    if not builders[name] then return end
    if not cache[name] then
        local buckets=builders[name]()
        for _,profile in ipairs(buckets) do configureRows(profile.layers) end
        cache[name]=buckets
    end
    return cache[name]
end
