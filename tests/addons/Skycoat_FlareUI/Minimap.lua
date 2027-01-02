local _,A=...
local compassChanges={"SetAtlas","SetTexture","SetAllPoints"}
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

-- Use the native vertical material banks and drainage. Only the upper
-- rail has room for airborne weather, including snow, rain and gusts.
local contact={ice=true,snow=true,rainfilm=true,runoff=true}
local function flank(p,source,tools,slides,side,x,y,depth)
    local strip=source[side==1 and "left" or "right"]
    if not strip then return end
    if contact[source.class] then
        local row={class=source.class,minEffect=source.minEffect,point="TOPLEFT",relativePoint="TOPLEFT",
            x=side==1 and x-strip.depth or x,y=-y,width=strip.depth,height=depth}
        for key,value in pairs(strip) do row[key]=value end
        p.layers[#p.layers+1]=row
    else
        A.cornerRelease(p,source.class,tools,slides,side,x,y,depth)
    end
end

-- Keep the square frame fixed while FlareUI resizes or temporarily moves
-- terrain for node scans. The straight sides use the native column books.
local function square(tools,columns,slides,w,h,inset)
    -- SquareBorder.line is the visible edge inside the transparent
    -- shadow. Bronze has four different overhangs. With no line use the
    -- centered square terrain from MM.ArtBox instead.
    local left,top,right,bottom=-1.5,-3.5,w-2.5,h-1.5
    if inset>0 then
        left,top,right,bottom=inset,inset,w-inset,h-inset
    elseif inset<0 then
        local side=math.min(w,h)+2*inset
        left,top,right,bottom=(w-side)/2,(h-side)/2,(w+side)/2,(h+side)/2
    end
    local depth=bottom-top
    -- The tracker interior paints two contacts only 27.25 units apart.
    -- Stretching that sheet across a whole map freezes the terrain. Use
    -- the native single-edge chat veil for the inward-facing lip instead.
    local p=A.rails({layers=tools.rails.layers,immersive={}},w,h,left,top,right,bottom,1)
    local span=right-left
    for _,layer in ipairs(tools.chatVeil()) do
        -- The lower rail already has its own hanging fringe.
        if layer.class~="icefringe" then
            local sx=span/layer.width
            local row=A.place(layer,left,-top,sx,math.min(sx,.5))
            if row.class=="ice" then row.glass=true end
            p.immersive[#p.immersive+1]=row
        end
    end
    for _,source in ipairs(columns) do
        flank(p,source,tools,slides,1,left,top,depth)
        flank(p,source,tools,slides,2,right,top,depth)
    end
    A.plate(p,tools,left,top,depth)
    A.addTip(p,tools,left+(right-left)*.33,bottom)
    return p
end

table.insert(A.modules,function(s)
    local map=s.host.Minimap
    if not map or not map.IsSquare then return end
    local columns,slides
    local fit=A.memo(function(w,h,inset)
        columns=columns or s.tools.verticalStrips()
        slides=slides or A.slides(s.tools)
        return square(s.tools,columns,slides,w,h,inset)
    end)
    local function active()
        local db=s.host.db and s.host.db.profile
        return map==s.host.Minimap and map.initialized~=false and MinimapCluster
            and not (db and db.minimap and db.minimap.enabled==false)
    end
    s.add("minimap",function()
        if not active() then return end
        s.fade("minimap",MinimapCluster)
        if map.IsSquare() then
            local frame=map.Frame
            s.observe("minimap",frame)
            local root=A.bounds(frame)
            if not root then return false end
            local border=map.SquareBorder()
            local inset=border.none and -border.crop or border.line or 0
            return "FlareUI-Square",frame,frame,root.width,root.height,nil,fit(root.width,root.height,inset)
        end
        local holder=MinimapCluster.MinimapContainer
        s.observe("minimap",holder,{"SetScale"})
        -- Rotating mode moves the stationary rim to the underlay. React
        -- to that swap, never to the pointer's per-frame angle changes.
        s.observe("minimap",MinimapCompassTexture,compassChanges)
        s.observe("minimap",MinimapCompassTextureUnderlay,compassChanges)
        local ring=MinimapCompassTextureUnderlay
        if not A.bounds(ring) then ring=MinimapCompassTexture end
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
