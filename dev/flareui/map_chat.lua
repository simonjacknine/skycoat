-- Execute the pinned add-on's layout code. The game normally supplies the
-- chat text box, atlas lookup and Edit Mode settings used as inputs here.
local mapFile,chatFile="Modules/Minimap.lua","Modules/Chat.lua"

local function measure(fields,key,box,root)
    local x,y,w,h=box:GetRect()
    local left,bottom,_,height=root:GetRect()
    local k=box:GetEffectiveScale()/root:GetEffectiveScale()
    fields[key.."Left"]=x*k-left
    fields[key.."Top"]=bottom+height-(y+h)*k
    fields[key.."Width"]=w*k
    fields[key.."Height"]=h*k
end

local function chat(sim)
    local env=sim.block(chatFile,"local TEXT_PADDING","local TAB_TEXT_Y",{},nil,[[
        return {TEXT_PADDING=TEXT_PADDING,HEADER_HEIGHT=HEADER_HEIGHT,BORDER_INSET=BORDER_INSET}
    ]])
    env._G={}
    env.ns={IsGamepadUI=function() return false end}
    env.Chat={RoomForDescenders=function() end}
    env.CreateFrame=function(_,_,parent) return sim.frame(parent,1,1) end
    local skin=sim.block(chatFile,"local function CreateOrGetSkinFrame(","ns.CopyStrata(skin, chatFrame)",env,
        nil,"return skin\nend\nreturn CreateOrGetSkinFrame")
    -- Change one dimension at a time before varying the window scale.
    for _,v in ipairs({{400,160,1},{260,160,1},{640,160,1},{400,90,1},{400,300,1},{400,160,.8}}) do
        local w,h,s=unpack(v)
        local text=sim.frame(sim.root,w,h,100,100,s)
        sim.globals.ChatFrame1=text
        local frame=skin(text)
        local meta={textWidth=w,textHeight=h,windowScale=s,layout="Chat.CreateOrGetSkinFrame",
            assumption="Visible primary chat with a synthetic text box, no combat log or edit grip"}
        measure(meta,"separator",frame.Separator,frame)
        sim.capture("chat",("main-%dx%d-s%d"):format(w,h,s*100),meta)
    end
end

local function environment(sim,isSquare)
    local mm,db={initialized=true},{}
    local ns={db={profile={minimap=db}},SetSystemScale=function(f,s) f:SetScale(s) end}
    local env={MM=mm,ns=ns,squareStyle=isSquare,Scan={},InCombatLockdown=function() return false end,
        GetDb=function() return db end,Raise=function() end,_G=sim.globals}
    -- Shared Media is a representative registered border. Only FlareUI's
    -- geometry fallback can be inferred, never another add-on's painted edge.
    local media={IsValid=function(_,kind,name) return kind=="border" and name=="shared" end,
        Fetch=function(_,_,name) return name end}
    env.LibStub=function(key) assert(key=="LibSharedMedia-3.0"); return media end
    ns.BorderEdgeSize=function(_,default) return default end
    ns.DataBar={HidesMinimapBar=function() return db.topBarHidden end}
    ns.MinimapBag={SundialShown=function() return db.sundial end}
    local constants=sim.block(mapFile,"local MAP_SIZE","local MAIL_GAP",env,nil,[[
        return {MAP_SIZE=MAP_SIZE,FRAME_PAD=FRAME_PAD,HeaderStyle=HeaderStyle,
            BRONZE_OUT=BRONZE_OUT,BRONZE_ATLAS=BRONZE_ATLAS,
            HEADER_HEIGHT=HEADER_HEIGHT,HEADER_SIDE=HEADER_SIDE,HEADER_GAP=HEADER_GAP,SUN_SCALE=SUN_SCALE,
            CLOCK_WIDTH=CLOCK_WIDTH,PLATE_INSET=PLATE_INSET}
    ]])
    for key,value in pairs(constants) do env[key]=value end
    sim.block(mapFile,"function MM.IsSquare()","-- a node addon's scan has the map away",env)
    sim.block(mapFile,"MM.Moves = {","-- the icon's button, nil when",env,nil,"end")
    env.Bar=sim.block(mapFile,"local Bar = { cells =","Bar.ICONS =",env,nil,"return Bar")
    sim.block(mapFile,"Bar.BELOW_GAP =","function Bar.Lift()",env)
    sim.block(mapFile,"Bar.ROUND_UP =","-- Under a Shared Media map border",env)
    sim.block(mapFile,"local SUN_ROUND_X, SUN_ROUND_Y","local function PlaceSun()",env)
    -- Take the outer box through the font-minimum height. Text, cell
    -- widths and hover bounds still need the game and actual data.
    sim.block(mapFile,"function Bar.Place()","-- each cell an even share",env,nil,"end")
    sim.globals.FlareUI.Minimap=mm
    return env,mm,db
end

-- The compartment dimensions and badge size are FlareUI preview values.
-- SunSpot and ApplyTopBar are the actual placement routines.
local function controls(sim,env,db,root,header,calendar)
    local cluster,mm=env.Cluster,env.MM
    local drawer=sim.frame(cluster,23,22)
    local sun=sim.frame(cluster.MinimapContainer,42,42)
    cluster.DielFrame=sun
    env.Bar.frame=sim.frame(root)
    sim.globals.MinimapCluster,sim.globals.Minimap=cluster,env.MinimapFrame
    sim.globals.GameTimeFrame=calendar
    return function(id,meta,opts)
        opts=opts or {}
        db.topBarHidden,db.sundial=opts.hideTop~=nil,opts.sun~=false
        db.buttonMoves={sundial={angle=opts.angle,scale=opts.size}}
        sim.globals.FlareUI_DrawerButton=opts.drawer and drawer or nil
        drawer:ClearAllPoints()
        drawer:SetPoint("TOP",calendar,"BOTTOM",0,1)
        if mm.TopHidden then
            db.hideTop=opts.hideTop or ""
            env.PlaceHeader()
            meta.hideTop=db.hideTop
            db.topBarHidden=not header:IsShown()
            if cluster.ZoneTextButton:GetAlpha()>0 then measure(meta,"zone",cluster.ZoneTextButton,root) end
            local clock=sim.globals.TimeManagerClockButton
            if clock:GetAlpha()>0 then measure(meta,"clock",clock,root) end
        elseif env.squareStyle then
            mm.PlaceHeaderRow(mm.Frame,cluster.Tracking,header,calendar,mm.topBarGone)
            mm.ApplyTopBar()
        end
        mm.PlaceSunNow(sun)
        sun:SetAlpha(db.sundial and 1 or 0)
        meta.sundialVisible,meta.drawerEnabled=db.sundial,opts.drawer==true
        meta.sundialAngle,meta.sundialScale=opts.angle,mm.Moves.Scale("sundial")
        meta.topBarHidden=db.topBarHidden
        if header:IsShown() then measure(meta,"header",header,root) end
        if cluster.Tracking:GetAlpha()>0 then measure(meta,"tracking",cluster.Tracking,root) end
        if calendar:GetAlpha()>0 then measure(meta,"calendar",calendar,root) end
        if opts.drawer then measure(meta,"drawer",drawer,root) end
        if db.sundial then measure(meta,"sundial",sun,root) end
        if opts.bar then
            db.infoBarBelow=opts.bar=="below"
            env.Bar.Place()
            meta.infoBar=opts.bar
            measure(meta,"infoBar",env.Bar.frame,root)
        end
        sim.capture("minimap",id,meta)
    end
end

local function square(sim)
    local env,mm,db=environment(sim,true)
    mm.MapAway=function() return false end
    sim.block(mapFile,"MM.SCALE_MIN, MM.SCALE_MAX, MM.SCALE_STEP","function MM.ScaleStore(create)",env)
    mm.ScaleStore=function() return db end
    sim.block(mapFile,"function MM.ScalePercent()","-- Edit Mode's Icon Size",env)
    env.SizeCluster=sim.block(mapFile,"local sizingCluster = false","-- Edit Mode's Size setting",env,
        nil,"return SizeCluster")
    -- Stop once FitArt positions the map. No map tiles, zoom or scanning.
    sim.block(mapFile,"function MM:UpdateLayout()","-- the game keeps drawing",env,nil,"end")
    sim.block(mapFile,"function MM.PlaceHeaderRow(","local function PlaceHeader()",env)
    if sim.version=="7.4.12" then
        -- Use FlareUI's minimum clock width. A wider localized time string
        -- depends on live font metrics.
        env.PlaceZone,env.clockWidth=sim.block(mapFile,"local clockWidth = CLOCK_WIDTH",
            "-- Forever's round art, parked",env,nil,"return PlaceZone,clockWidth")
        env.PlaceHeader=sim.block(mapFile,"local function PlaceHeader()","local function PlaceIndicators()",env,
            nil,"return PlaceHeader")
    end
    mm.PlaceIndicators=function() end
    -- ApplyBorder stretches the heavy bronze texture outside the host. This
    -- gives its full box with shadows, not the extent of the opaque pixels.
    env.C_Texture={GetAtlasInfo=function(atlas) return atlas==env.BRONZE_ATLAS end}
    mm.TintArt=function() end
    local bronze=sim.block(mapFile,"local bronze = style.bronze","-- Headerless in a FlareUI border",env,
        "return function(border,above,style)\n","end")

    local cluster=sim.frame(sim.root,1,1,80,80)
    cluster.MinimapContainer=sim.frame(cluster,1,1)
    cluster.ZoneTextButton=sim.frame(cluster,1,1)
    env.Cluster=cluster
    env.MinimapFrame=sim.frame(cluster.MinimapContainer,1,1)
    mm.Frame=sim.frame(cluster,1,1)
    mm.BorderAbove=sim.frame(mm.Frame)
    mm.BorderAbove:SetAllPoints()
    local size=env.HEADER_HEIGHT
    mm.Header=sim.frame(cluster,1,size)
    cluster.Tracking=sim.frame(cluster,size,size)
    if mm.TopHidden then
        cluster.Tracking.Button=sim.frame(cluster.Tracking,size,size)
        local clock=sim.frame(cluster,env.CLOCK_WIDTH,size)
        clock:SetPoint("TOPRIGHT",mm.Header,"TOPRIGHT",0,0)
        sim.globals.TimeManagerClockButton=clock
    end
    local calendar=sim.frame(cluster,size,size)
    sim.globals.MinimapCompassTexture,sim.globals.MinimapCompassTextureUnderlay=nil,nil
    local save=controls(sim,env,db,mm.Frame,mm.Header,calendar)
    for _,style in ipairs({"bronze","thick","thin","none","art","shared"}) do
        db.squareHeader=style=="art" and "art" or "headerless"
        db.squareBorder=style=="art" and "bronze" or style
        bronze(mm.Frame,mm.BorderAbove,env.HeaderStyle())
        local function capture(scale,side,suffix,opts)
            db.scale,db.side=scale,side
            mm:UpdateLayout()
            local meta={squareHeader=db.squareHeader,squareBorder=db.squareBorder,
                rotation=false,headerUnderneath=false,scalePercent=db.scale,mapSizePercent=db.side,
                layout="MM.UpdateLayout through FitArt, PlaceHeaderRow, ApplyTopBar and PlaceSunNow",
                assumption=style=="shared" and "Synthetic Shared Media registration using FlareUI's Thick geometry"
                    or "Stationary map with no HUD or node scan"}
            local edge=mm.BorderAbove.Bronze
            if edge and edge:IsShown() then measure(meta,"border",edge,mm.Frame) end
            local id=("square-%s-s%d-m%d"):format(style,scale,side)
            save(id..(suffix or ""),meta,opts)
        end
        for scale=mm.SCALE_MIN,mm.SCALE_MAX,mm.SCALE_STEP do capture(scale,100) end
        for side=mm.SIDE_MIN,mm.SIDE_MAX,mm.SCALE_STEP do
            if side~=100 then capture(100,side) end
        end
        for _,scale in ipairs({mm.SCALE_MIN,mm.SCALE_MAX}) do
            for _,side in ipairs({mm.SIDE_MIN,mm.SIDE_MAX}) do capture(scale,side) end
        end
        capture(100,100,"-drawer",{drawer=true,bar="inside"})
        -- Preserve the two legacy Data Bar layouts after 7.4.12 splits
        -- their single switch into four independent controls.
        local hidden={[false]="zone,clock",[true]="zone,clock,calendar"}
        capture(100,100,"-hidden",{hideTop=hidden[false],bar="below"})
        capture(100,100,"-hidden-drawer",{hideTop=hidden[true],drawer=true,sun=false,bar="inside"})
        capture(100,100,"-small-dial",{size=.5,angle=90})
        capture(100,100,"-large-dial",{size=2,angle=315,bar="inside"})
        if mm.TopHidden then
            for mask=1,2^#mm.TOP_PARTS-1 do
                local hide={}
                for i,part in ipairs(mm.TOP_PARTS) do
                    if math.floor(mask/2^(i-1))%2==1 then hide[#hide+1]=part end
                end
                local parts=table.concat(hide,",")
                for _,drawer in ipairs({false,true}) do
                    if parts~=hidden[drawer] then
                        capture(100,100,"-hide-"..table.concat(hide,"-")..(drawer and "-drawer" or ""),
                            {hideTop=parts,drawer=drawer})
                    end
                end
            end
        end
    end
    sim.globals.TimeManagerClockButton=nil
end

local function round(sim)
    -- FlareUI delegates round placement to Blizzard. Keep the FlareUI
    -- preview canvas as a stable reference. The live ResizeLayoutFrame
    -- can grow with its visible children and must be measured separately.
    local env,mm,db=environment(sim,false)
    env.C_Texture={GetAtlasInfo=function(atlas)
        assert(atlas=="UI-HUD-Minimap-Frame")
        return {width=253,height=253} -- docs/art/Minimap-Standardring/reference.json
    end}
    env.CreateFrame=function(_,_,parent) return sim.frame(parent,1,1) end
    local constants=sim.block(mapFile,"local TERRAIN =","local function ZoneAndClock(",env,nil,[[
        return {ROUND=ROUND,AtlasSize=AtlasSize,ArtFrame=ArtFrame,
            Terrain=Terrain,TRACKING_ATLAS=TRACKING_ATLAS,CALENDAR_ATLAS=CALENDAR_ATLAS}
    ]])
    for key,value in pairs(constants) do env[key]=value end
    env.ZoneAndClock=function(plate)
        plate.Zone,plate.Clock=plate:CreateFontString(),plate:CreateFontString()
    end
    local build=sim.block(mapFile,"local function BuildRound(f)","local mask = box:CreateMaskTexture()",env,
        nil,"return rd\nend\nreturn BuildRound")
    local buttons=sim.block(mapFile,'local zone = CreateFrame("Frame", nil, rd)',"rd.Calendar = calendar",env,
        "return function(rd)\n","return zone,tracking,calendar end")
    local cluster=build(sim.root)
    local header,tracking,calendar=buttons(cluster)
    cluster.ZoneTextButton,cluster.Tracking,cluster.MinimapContainer=header,tracking,cluster.Box
    env.Cluster,env.MinimapFrame=cluster,cluster.Terrain
    local save=controls(sim,env,db,cluster,header,calendar)
    local compass,underlay=cluster.Box:CreateTexture(),cluster.Box:CreateTexture()
    compass:SetAllPoints()
    underlay:SetAllPoints()
    sim.globals.MinimapCompassTexture,sim.globals.MinimapCompassTextureUnderlay=compass,underlay
    local function capture(id,percent,rotation,below,opts)
        -- Forever Blizzard_Minimap/Mainline/Minimap.lua scales only the map
        -- container. Camelot/Minimap.lua divides its offsets by that scale.
        -- Rotation and bottom headers can persist despite TrimMinimapDialog.
        local scale=percent/100
        local edge=below and "BOTTOM" or "TOP"
        cluster.Box:SetScale(scale)
        cluster.Box:ClearAllPoints()
        cluster.Box:SetPoint(edge,cluster,edge,env.ROUND.SHIFT/scale,(below and 1 or -1)*env.ROUND.TOP/scale)
        header:ClearAllPoints()
        header:SetPoint(edge,cluster,edge,below and -1 or env.ROUND.SHIFT,below and 8 or 0)
        compass:SetAtlas(env.ROUND.FRAME..(rotation and "-Pointer" or ""))
        underlay:SetAtlas(env.ROUND.FRAME.."-Circle")
        underlay:SetShown(rotation)
        local ring=rotation and underlay or compass
        local meta={layout="BuildRound preview with Forever container projection",
            assumption="Fixed 256 x 283 preview canvas. Native parent resizing, pointer angle and painted pixels excluded",
            scalePercent=percent,rotation=rotation,headerUnderneath=below,ringAtlas=ring:GetAtlas()}
        measure(meta,"compass",ring,cluster)
        save(id,meta,opts)
    end
    for _,rotation in ipairs({false,true}) do
        local mode=rotation and "rotating" or "fixed"
        for _,below in ipairs({false,true}) do
            local base="round-"..mode..(below and "-bottom" or "-top")
            for percent=50,200,10 do
                local id=base.."-s"..percent
                if not rotation and not below and percent==100 then id="round-preview-fixed" end
                capture(id,percent,rotation,below)
            end
            capture(base.."-drawer",100,rotation,below,{drawer=true,bar="below"})
            capture(base.."-no-dial",100,rotation,below,{sun=false,bar="inside"})
            capture(base.."-moved-dial",100,rotation,below,{angle=180,size=2})
        end
    end
end

return function(sim)
    chat(sim)
    square(sim)
    round(sim)
end
