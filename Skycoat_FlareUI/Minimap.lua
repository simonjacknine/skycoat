local _,A=...
local compassChanges={"SetAtlas","SetTexture","SetAllPoints","SetParent"}
local function atlas(region)
    if not region or region.IsForbidden and region:IsForbidden() then return end
    local name=region:GetAtlas()
    if issecretvalue and issecretvalue(name) then return end
    if type(name)=="string" then return name:lower():gsub("%-c60$","") end
end
local controls={
    minimapHeader="header-button",minimapTracking="tracking-button",
    minimapCalendar="calendar-button",
}
local function control(key,map,cluster)
    if key=="minimapHeader" then
        if map.IsSquare() then return map.Header end
        return cluster.ZoneTextButton
    elseif key=="minimapTracking" then return cluster.Tracking
    elseif key=="minimapCalendar" then return GameTimeFrame
    end
end

-- Use the native vertical material banks and drainage. Airborne weather
-- outside the glass stays above the upper rail.
local contact={ice=true,snow=true,rainfilm=true,runoff=true}
local function flank(p,source,tools,slides,side,x,y,depth)
    local strip=source[side==1 and "left" or "right"]
    if not strip then return end
    if contact[source.class] then
        local row={class=source.class,minEffect=source.minEffect,point="TOPLEFT",relativePoint="TOPLEFT",
            x=side==1 and x-strip.depth or x,y=-y,width=strip.depth,height=depth}
        for key,value in pairs(strip) do row[key]=value end
        p.layers[#p.layers+1]=row
        return row
    else
        A.cornerRelease(p,source.class,tools,slides,side,x,y,depth)
    end
end

local function inside(p,layer,x,y,w,h)
    local row=A.place(layer,x,-y,w/layer.width,h/layer.height)
    row.minEffect=3
    if row.class=="ice" then row.glass=true end
    p.immersive[#p.immersive+1]=row
    return row
end

local function glass(p,tools,x,y,size)
    -- Single straight lips keep the terrain clear between the two rails.
    -- Only reflect deposits. Meltwater always falls from the upper rail.
    for _,layer in ipairs(tools.chatVeil()) do
        if layer.class=="ice" or layer.class=="snow" then
            local h=math.min(layer.height,size*.15)
            inside(p,layer,x,y,size,h)
            local lower=inside(p,layer,x,y+size-h,size,h)
            lower.mirrorX,lower.mirrorY=true,true
        elseif layer.class=="meltwater" then
            inside(p,layer,x,y,size,math.min(25,size*layer.height/layer.width))
        end
    end
    -- The native foreground FlipBook already protects the player marker.
    for _,layer in ipairs(tools.minimap.interior) do
        if layer.class=="snowfall" then inside(p,layer,x,y,size,size) end
    end
end

-- Keep the square frame fixed while FlareUI resizes or temporarily moves
-- terrain for node scans. The straight sides use the native column books.
local function square(tools,columns,slides,w,h,inset,crop)
    -- MM.ArtBox centres the terrain in FlareUI borders. The metal title
    -- reserves its extra height above the terrain.
    local size=math.min(w,h)-2*crop
    local x,y=(w-size)/2,inset==0 and h-size-crop or (h-size)/2
    -- SquareBorder.line is the visible edge inside the transparent
    -- shadow. Bronze has four different overhangs.
    local left,top,right,bottom=-1.5,-3.5,w-2.5,h-1.5
    if inset>0 then
        left,top,right,bottom=inset,inset,w-inset,h-inset
    elseif inset<0 then
        left,top,right,bottom=x,y,x+size,y+size
    end
    local depth=bottom-top
    local p=A.rails({layers=tools.rails.layers,immersive={}},w,h,left,top,right,bottom,1)
    glass(p,tools,x,y,size)
    for _,source in ipairs(columns) do
        local west=flank(p,source,tools,slides,1,left,top,depth)
        local east=flank(p,source,tools,slides,2,right,top,depth)
        if source.class=="ice" or source.class=="snow" then
            -- Swap sides to turn the column banks inward. Let the frost
            -- show through past the narrower strip of settled snow.
            local d=math.min(10,size*.045)*(source.class=="ice" and 1 or .6)
            inside(p,east,x,y,d,size)
            inside(p,west,x+size-d,y,d,size)
        end
    end
    A.plate(p,tools,left,top,depth)
    A.addTip(p,tools,left+(right-left)*.33,bottom)
    return p
end

table.insert(A.modules,function(s)
    local map=s.host.Minimap
    if type(map)~="table" or type(map.IsSquare)~="function" then return end
    local columns,slides
    local fit=A.memo(function(w,h,inset,crop)
        columns=columns or s.tools.verticalStrips()
        slides=slides or A.slides(s.tools)
        return square(s.tools,columns,slides,w,h,inset,crop)
    end)
    local function active()
        local db=s.host.db and s.host.db.profile
        return map==s.host.Minimap and map.initialized and MinimapCluster
            and not (db and db.minimap and db.minimap.enabled==false)
    end
    s.add("minimap",function()
        if not active() then return end
        s.fade("minimap",MinimapCluster)
        if map.IsSquare() then
            local frame=map.Frame
            s.observe("minimap",frame)
            s.fade("minimap",frame)
            local root=A.bounds(frame)
            if not root then return false end
            local border=map.SquareBorder()
            local inset=border.none and -border.crop or border.line or 0
            local profile=fit(root.width,root.height,inset,border.crop or 4)
            return "FlareUI-Square",frame,frame,root.width,root.height,nil,profile
        end
        local holder=MinimapCluster.MinimapContainer
        s.observe("minimap",holder,{"SetScale"})
        s.fade("minimap",holder)
        -- Rotating mode moves the stationary rim to the underlay. React
        -- to that swap, never to the pointer's per-frame angle changes.
        local compass,underlay=MinimapCompassTexture,MinimapCompassTextureUnderlay
        s.observe("minimap",compass,compassChanges)
        s.observe("minimap",underlay,compassChanges)
        s.fade("minimap",compass)
        s.fade("minimap",underlay)
        local shape,ring=atlas(compass),compass
        if shape=="ui-hud-minimap-frame-pointer" then
            -- The pointer can appear a frame before its stationary rim.
            if atlas(underlay)~="ui-hud-minimap-frame-circle" then return false end
            ring=underlay
        elseif shape~="ui-hud-minimap-frame" then return false end
        local b=A.bounds(ring)
        if not holder or not b then return false end
        return "UI-HUD-Minimap-Frame",holder,ring,b.width,b.height
    end)
    -- Suppress both drawer styles and the parked native compartment.
    -- Yield the control to Blizzard again when FlareUI releases the map.
    s.add("minimapAddons",function()
        if active() then return false end
    end)
    local function resolve(key)
        if not active() then return end
        local region=control(key,map,MinimapCluster)
        s.fade(key,region)
        s.observe(key,region,{"SetScale"})
        local b=A.bounds(region)
        if not b then return false end
        return "ui-hud-minimap-"..controls[key],region,region,b.width,b.height
    end
    for key in pairs(controls) do s.add(key,resolve) end
    return function()
        -- Skycoat invalidates the title and controls with their map.
        s.watch(map,{"Init","Refresh","UpdateLayout","ApplyTopBar","PlaceHeaderRow"},function()
            s.invalidate("minimap")
        end)
    end
end)
