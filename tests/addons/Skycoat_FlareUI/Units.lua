local _,A=...
local keys={"player","target","focus"}

-- These pre-baked contacts ship in Skycoat's BBF sibling. Reading the
-- textures does not load its Lua or require the BetterBlizzFrames host.
local media="Interface\\AddOns\\Skycoat_BetterBlizzFrames\\Media\\"
local function contact(class,name,count,wet)
    local function phases(id)
        if not id then return end
        local paths={}
        for i=1,count do
            paths[i]=media..id.."V01P"..i..".tga"
        end
        return paths
    end
    return {class=class,point="TOPLEFT",relativePoint="TOPLEFT",width=128,height=128,
        phases=phases(name),thaw=phases(wet)}
end
local function ornament(name)
    local root="BBFElite\\"..name
    return {contact("rainfilm",root.."R03",4),contact("ice",root.."I01",6),
        contact("sand",root.."D02",8,root.."D03"),contact("snow",root.."S02",10)}
end

-- The native rain exporter cuts each lane separately. Keep its clock,
-- variants and pulse pauses, and fit positions only when the layout changes.
local function water(tools)
    local rows,lanes={},{}
    for _,source in ipairs({tools.playerRain,tools.targetRain()}) do
        for _,spec in ipairs(source) do
            if spec.loop and (spec.class=="rainfilm" or spec.class=="runoff" or spec.class=="wind") then
                tools.rainLayers(rows,{spec},tools.sharedMedia.."Rain\\")
                lanes[spec.id]=rows[#rows]
            end
        end
    end
    local crown={}
    for _,class in ipairs({"rain","storm"}) do
        local id=class=="rain" and "BBFRimR01" or "BBFRimW02"
        tools.rainLayers(crown,{{id=id,class=class,x=-37,y=71,width=74,height=60,
            minEffect=1,loop=A.wetBook(class,2,4,.61)}},media.."Rain\\")
    end
    tools.configureRows(crown)
    tools.configureRows(rows)
    return {lanes=lanes,crown=crown}
end

local function fit(rows,layer,x,y,sx,sy)
    rows[#rows+1]=A.place(layer,x+layer.x*sx,layer.y*sy-y,sx,sy)
end

-- Physical contacts from the Player and Target paths in docs/art/Rain.
-- Leave the detached drops at native size even on tall or wide bars.
local function edgeWater(rows,lanes,x,top,bottom,right)
    local edge=right and 194 or 2.5
    local start=right and 12 or 9
    local scale=(bottom-top)/(right and 45 or 46)
    local function flow(id) fit(rows,lanes[id],x-edge,top-start*scale,1,scale) end
    if right then
        flow("PlayerArcR03Lane10")
        flow("PlayerArcR03Lane11")
        flow("PlayerR02Lane7")
        flow("PlayerR02Lane8")
        fit(rows,lanes.PlayerR04Lane7,x-189,bottom-57,1,1)
    else
        flow("TargetArcR03Lane9")
        flow("TargetArcR03Lane10")
        flow("TargetR02")
        flow("TargetR02Lane2")
        fit(rows,lanes.TargetR04,x-5,bottom-55,1,1)
    end
end

local function rimWater(rows,water,cx,cy,radius,left)
    local lanes=water.lanes
    local x,y=left and 36 or 157.5,left and 35 or 32.5
    local scale=(radius-1)/(left and 31.4 or 32)
    local name=left and "PlayerArcR03" or "TargetArcR03"
    for i=1,8 do
        local lane=lanes[i==1 and name or name.."Lane"..i]
        fit(rows,lane,cx-x*scale,cy-y*scale,scale,scale)
    end
    local k=(radius-1)/32
    for _,layer in ipairs(water.crown) do fit(rows,layer,cx,cy,k,k) end
    local function release(layer,px,py)
        fit(rows,layer,cx+(px-x)*scale-px,cy+(py-y)*scale-py,1,1)
    end
    if left then
        release(lanes.PlayerR04,34,65)
        release(lanes.PlayerR04Lane2,48,63)
    else
        release(lanes.TargetR04Lane7,155,64)
        release(lanes.TargetR04Lane6,138,58)
    end
end

-- Pixel bounds on the native HUD and S03 sheets. The translucent lip
-- sits below a bright seam on the metal. Leave out the portrait and
-- preserve each strip's authored depth even on extra-tall health bars.
local function snowBanks(tools,player)
    local lip,seam=tools.unitSnow(player)
    local function strip(sheet,w,h,l,r,t,b)
        local row=A.place(sheet,0,0,(r-l)/w,(b-t)/h)
        row.minEffect=3
        row.sourceUV={l/w,r/w,t/h,b/h}
        return row
    end
    if player then
        return {
            name=strip(lip,256,128,88,255,15,40),
            health=strip(lip,256,128,88,255,53,72),
            power=strip(lip,256,128,88,255,84,97),
            crown=strip(seam,512,256,181,494,45,63),
            divider=strip(seam,512,256,181,494,98,112),
            foot=strip(seam,512,256,181,494,187,207),
        }
    end
    -- The normal C60 target has a single bright seam at the foot.
    return {
        name=strip(lip,256,128,4,168,14,34),
        health=strip(lip,256,128,4,168,50,67),
        power=strip(lip,256,128,4,168,84,96),
        foot=strip(seam,512,128,26,315,94,100),
    }
end

-- Two-tier health/resource glass and a separate badge cutout on the rim.
local function glassLayers(tools)
    local bars,portrait={},{}
    local function layer(source,stem,w,h)
        local spec={class=source.class,minEffect=3,stages=source.stages,glass=source.glass,
            x=0,y=0,width=w,height=h,loop=source.loop}
        return tools.winterLayer(media.."Immersive\\BBF\\",stem,spec,nil,"Immersive.BBF")
    end
    for _,source in ipairs(tools.playerInterior) do
        local id=source.id:sub(7)
        if source.class~="snow" then bars[#bars+1]=layer(source,id,126,40.5) end
        if source.stages then portrait[#portrait+1]=layer(source,"PortraitFrost"..id,66,66) end
    end
    tools.configureRows(bars)
    tools.configureRows(portrait)
    return bars,portrait
end

local function materials(tools)
    local rows={tools.emitter("S04Arc"),tools.emitter("RingRight"),tools.emitter("I04Chips"),
        tools.emitter("S04Rail")}
    tools.configureRows(rows)
    local arc={contact("rainfilm","BBFPortrait\\ArcR03",4),contact("glaze","BBFPortrait\\ArcI02",4)}
    for _,row in ipairs(tools.portraitArc.arc) do arc[#arc+1]=row end
    local bars,portrait=glassLayers(tools)
    local rails={}
    for _,layer in ipairs(tools.rails.layers) do
        -- Replace the tracker's flat flurries and wall beads, keeping its
        -- lower ledge outlets. No duplicate snowfall or trails across text.
        if layer.class~="snowfall" and layer.class~="wind" and not (layer.class=="runoff" and layer.y>-20) then
            rails[#rails+1]=layer
        end
    end
    return {arc=arc,particles=rows,slides=A.slides(tools),gold=ornament("gold"),winged=ornament("winged"),
        trim=tools.rails.immersive,snow={player=snowBanks(tools,true),target=snowBanks(tools,false)},
        rails={layers=rails,immersive={}},bars=bars,portrait=portrait,water=water(tools),fall=tools.unitSnowfall()}
end

local function round(profile,bank,r,face,rank,boss)
    local cx,cy=r.x+r.w/2,r.y+r.h/2
    local left=cx<profile.width/2
    rimWater(profile.layers,bank.water,cx,cy,r.w/2,left)
    if boss then
        local gold=rank=="Elite"
        local w=gold and 100 or 110
        local sx,sy=boss.w/w,boss.h/(gold and 100 or rank=="Rare" and 89 or 90)
        for _,layer in ipairs(gold and bank.gold or bank.winged) do
            local row=A.place(layer,boss.x+(left and w-120 or -8)*sx,12*sy-boss.y,sx,sy)
            row.mirrorX=left
            table.insert(profile.layers,row)
        end
    else
        local k=r.w/192
        for _,layer in ipairs(bank.arc) do
            local row=A.place(layer,cx-128*k,128*k-cy,256*k/layer.width,256*k/layer.height)
            row.mirrorX=not left
            table.insert(profile.layers,row)
        end
        local slide=bank.particles[left and 1 or 2]
        local radius=r.w/2
        if left then
            -- Native Player S04Arc is centred at (36,35), radius 34.
            local scale=radius/34
            table.insert(profile.layers,A.place(slide,cx+(slide.x-36)*scale,
                (slide.y+35)*scale-cy,scale,scale))
        else
            -- The native target book combines two separate ends on a
            -- fixed-width sheet. Fit the right-facing clump independently
            -- from shoulder (187,42) to release (230,121) on RingRight.
            local sx,sy=.72*radius/43,radius/79
            table.insert(profile.layers,A.place(slide,cx+.32*radius-11*sx,
                radius+18*sy-cy,sx,sy))
        end
    end
    if face then
        local glass=contact("ice","BBFPortrait\\PortraitFrostPlayer",12)
        glass.glass,glass.mirrorX=true,not left
        table.insert(profile.layers,A.place(glass,face.x,-face.y,face.w/128,face.h/128))
        if not rank then
            for _,layer in ipairs(bank.portrait) do
                local row=A.place(layer,face.x,-face.y,face.w/66,face.h/66)
                row.mirrorX=not left
                table.insert(profile.immersive,row)
            end
        end
    end
end

-- Forever's sliced plate uses 61.8 art pixels across the ring. The
-- upper trim follows the name box, independently of the health row.
local function trim(w,h,r,plate,border)
    if plate then
        local s=r.w/61.8
        return 2*s,plate.y-2.25*s,w-2*s,h-2*s
    end
    if border then
        -- The thin edge covers the root. Modern's thick edge is inset
        -- by one unit and carries less transparent padding of its own.
        local pad=border.x>.5 and 1.5 or 2.75
        return border.x+pad,border.y+pad,border.x+border.w-pad,border.y+border.h-pad
    end
    return 2,2,w-2,h-2
end

local function span(left,right,y,r,outerLeft,plate)
    if not r then return left,right end
    local radius=r.w/2
    local dy=r.y+r.h/2-y
    if math.abs(dy)>=radius then return left,right end
    -- The plate extends past the root to meet the portrait. Overlap
    -- the transparent end of each rail slightly with the painted arc.
    local reach=math.sqrt(radius^2-dy^2)-1.5
    local cx=r.x+radius
    -- Keep a usable ledge if a custom portrait covers the entire bar.
    if (outerLeft and right-cx-reach<12) or (not outerLeft and cx-reach-left<12) then
        return left,right
    end
    if outerLeft then left=plate and cx+reach or math.max(left,cx+reach)
    else right=plate and cx-reach or math.min(right,cx-reach) end
    return left,right
end

local function interior(profile,bank,snow,health,power,r,outerLeft,bottom,plate)
    local left,right=health.x,health.x+health.w
    if r then
        if outerLeft then left=math.max(left,r.x+r.w)
        else right=math.min(right,r.x) end
    end
    if right<=left or bottom<=health.y then return end
    -- The resource frost on the two-row sheet starts 61% down the image.
    -- With power hidden or a custom split, fit the ledges separately.
    local hp=math.min(health.h,bottom-health.y)
    local depth=power and math.min(bottom,power.y+power.h)-health.y or hp
    local paired=power and depth>hp and math.abs(.61*depth-hp)<hp*.25
    local function deposit(layer,bar,height,y)
        local x=math.max(left,bar.x)
        local width=math.min(right,bar.x+bar.w)-x
        if width>0 and height>0 then
            table.insert(profile.immersive,A.place(layer,x,-(y or bar.y),width/layer.width,math.min(1,height/layer.height)))
        end
    end
    local title=plate and plate.y<health.y and math.min(plate.h,health.y-plate.y)
    local resource=power and power.y>=health.y+hp-.1 and power.y<bottom and math.min(power.h,bottom-power.y)
    -- Retain the fine icicles along the metal. Fit the snow independently
    -- so changing or hiding Power never moves the other two snow lines.
    for _,layer in ipairs(bank.trim) do
        if layer.class=="ice" then
            local sx=(right-left)/layer.width
            if title then
                table.insert(profile.immersive,A.place(layer,left,-plate.y,sx,title/layer.height))
            end
            table.insert(profile.immersive,A.place(layer,left,-health.y,sx,hp/layer.height))
            if resource and not paired then
                table.insert(profile.immersive,A.place(layer,left,-power.y,sx,resource/layer.height))
            end
        end
    end
    if snow.crown then
        if title then
            deposit(snow.crown,plate,title,plate.y-2)
            local gap=math.min(snow.divider.height,health.y-plate.y-title)
            deposit(snow.divider,health,gap,health.y-gap)
        else
            deposit(snow.crown,health,hp,health.y-2)
        end
    end
    deposit(snow.foot,health,bottom-health.y,bottom-2.8)
    if title then deposit(snow.name,plate,title) end
    deposit(snow.health,health,hp)
    if resource then deposit(snow.power,power,resource) end
    for _,layer in ipairs(bank.bars) do
        if layer.loop or paired then
            local h=layer.loop and math.max(hp,depth) or math.min(depth,hp/.61)
            table.insert(profile.immersive,A.place(layer,left,-health.y,(right-left)/layer.width,h/layer.height))
        end
    end
end

local function build(tools,bank,key,w,h,r,face,rank,boss,top,bot,health,power,plate,border)
    local outerLeft=r and r.x+r.w/2<w/2
    local start,lip,finish,bottom=trim(w,h,r,plate,border)
    local left,right=span(start,finish,lip,r,outerLeft,plate)
    local footLeft,footRight=span(start,finish,bottom,r,outerLeft,plate)
    local profile=A.rails(bank.rails,w,h,left,lip,right,bottom,math.min(1,h/28),footLeft,footRight)
    profile.unitFace=true
    local a,b=left,right
    if r then a,b=math.min(left,r.x),math.max(right,r.x+r.w) end
    local fall=bank.fall
    table.insert(profile.layers,A.place(fall,a-13,fall.y+11.5-lip,(b-a+26)/fall.width,1))
    -- The tracker gust has gaps for its title and buttons. Fit the open
    -- unit gust to the full span, including portraits outside the root.
    local player=key=="player"
    local wind=player and bank.water.lanes.PlayerW01 or bank.water.lanes.TargetW01
    fit(profile.layers,wind,a,lip-(player and 11.5 or 9),(b-a)/(player and 198 or 194),1)
    if not outerLeft then edgeWater(profile.layers,bank.water.lanes,left,lip,bottom,false) end
    if not r or outerLeft then edgeWater(profile.layers,bank.water.lanes,right,lip,bottom,true) end
    if rank then
        -- The decorated native target omits the ordinary interior and
        -- support-dependent spills. Keep the independent airborne gust.
        for i=#profile.layers,1,-1 do
            local row=profile.layers[i]
            if row.loop and row.loop.support=="sand" then table.remove(profile.layers,i) end
        end
    elseif health then
        interior(profile,bank,bank.snow[key] or bank.snow.target,health,power,r,outerLeft,bottom,plate)
    end
    if r then
        round(profile,bank,r,face,rank,boss)
    elseif face and health then
        -- Modern shares the outer frame with its square portrait. Only
        -- the divider next to Health needs a separate drainage path.
        local leftFace=face.x<health.x
        local seam=leftFace and face.x+face.w or face.x
        edgeWater(profile.layers,bank.water.lanes,seam,face.y,face.y+face.h,leftFace)
    end
    if face and not rank then
        if not bank.tile then
            local buttons=tools.buttonWeather()
            bank.tile,bank.flakes=buttons.tiles[1],buttons.flakes
        end
        if not r then
            local tile=bank.tile
            table.insert(profile.immersive,A.place(tile,face.x,-face.y,face.w/tile.width,face.h/tile.height))
        end
        -- Inscribe the square flake patch in the actual portrait mask.
        local side=math.min(face.w,face.h)*(r and .7 or 1)
        local x,y=face.x+(face.w-side)/2,face.y+(face.h-side)/2
        local flakes=bank.flakes
        table.insert(profile.immersive,A.place(flakes,x,-y,side/flakes.width,side/flakes.height))
    end
    if top and bot then
        -- Modern dragons use tiled vertical sections. Only the two
        -- horizontal ends support deposits. The middle grows independently.
        local ledge=A.rails(tools.rails,w,h,top.x,top.y,top.x+top.w,bot.y+bot.h,.52)
        for _,row in ipairs(ledge.layers) do
            if row.class=="snow" or row.class=="ice" or row.class=="rainfilm" or row.class=="sand" then
                table.insert(profile.layers,row)
            end
        end
    end
    if not rank then
        local depth=bottom-lip
        if not outerLeft then
            A.slide(profile,bank.slides,1,left,lip,depth)
            A.plate(profile,tools,left,lip,depth)
        end
        if not r or outerLeft then
            local rail=bank.particles[4]
            local scale=math.min(1,depth/49)
            table.insert(profile.layers,A.place(rail,right+rail.x-195.5,(rail.y+11.5)*scale-lip,1,scale))
            A.plate(profile,tools,right,lip,depth,true)
        end
    end
    local chips=bank.particles[3]
    table.insert(profile.layers,A.place(chips,footLeft,3-bottom,(footRight-footLeft)/chips.width,1))
    A.addTip(profile,tools,footLeft+(footRight-footLeft)*(outerLeft and .82 or .18),bottom)
    return profile
end

-- During lockdown the prepared shape remains usable on a same-rank
-- target change. A different ornament waits for the next safe fit.
local function sameRank(_,f,layout)
    local dragon,ring=f.FUIDragon,f.RingFrame
    local rank
    if ring and ring.Boss and ring.Boss:IsVisible() and ring.Boss:GetAlpha()>0 then
        local atlas=ring.Boss:GetAtlas()
        if (issecretvalue and issecretvalue(atlas)) or type(atlas)~="string" then return false end
        rank=A.bossArt[atlas:lower()]
        if not rank then return false end
    elseif dragon and dragon.top:IsVisible() then rank=dragon.kind end
    return layout:match("([%a]+)$")==(rank or "Normal")
end

local occupied={sand="still",icefringe="hide",icicle="hide",icechips="hide",meltwater="hide",runoff="hide"}
local function footprint(s,key,f,root)
    if key=="player" then return end
    local function below(region)
        s.observe(key,region,nil,true)
        local box=A.localBox(region,root)
        return box and box.h>1 and box.w>1 and box.y+box.h>root.height-2
            and box.y<root.height+36 and box.x+box.w>0 and box.x<root.width
    end
    if below(f.Cast) then return occupied end
    for _,aura in pairs(f.Auras or {}) do
        if below(aura.container) then return occupied end
    end
end

local function unit(s,api,bank,key)
    local previous,profile
    s.add(key,function()
        if api~=FlareUI_UnitFramesAPI then return false end
        local f=api:GetFrame(key)
        if not f then return end
        -- RegisterStateDriver can show the secure unit after the unit
        -- event. The API's portrait callback sees IsShown on the portrait
        -- itself, which stays true while its owner is hidden. Listen to the
        -- unprotected artwork for the actual visibility and size changes.
        s.observe(key,f.Overlay,nil,true)
        -- PortraitAPI only reports portrait changes. The health/resource
        -- split can change independently while the outer frame stays put.
        s.observe(key,f.Health,nil,true)
        s.observe(key,f.Power,nil,true)
        local uf=s.host.UnitFrames
        if uf and uf.GetFadeFrame then s.fade(key,uf:GetFadeFrame(key)) end
        -- Prepare the fitted panel even before the first target exists.
        -- No weather is subscribed until the state driver actually shows
        -- the unit and sameRank has verified its decoration.
        local hidden=key~="player" and not f:IsVisible()
        local root=A.bounds(f,hidden and f)
        if not root or f.fuiSample then return false end
        if hidden then root.hiddenRoot=f end
        local portrait,mask=api:GetPortrait(key)
        local sig={root.width,root.height}
        local function box(region)
            local b=A.localBox(region,root)
            sig[#sig+1]=b and ("%.3f,%.3f,%.3f,%.3f"):format(b.x,b.y,b.w,b.h) or "-"
            return b
        end
        local face=box(portrait)
        local ring=mask and f.RingFrame
        local r=box(ring and ring.Centre)
        if mask and not r then return false end
        local boss=box(r and ring.Boss)
        local dragon=f.FUIDragon
        local top,bot=box(dragon and dragon.top),box(dragon and dragon.bot)
        local health,power=box(f.Health),box(f.Power)
        local rank=top and dragon.kind
        if boss then
            local atlas=ring.Boss:GetAtlas()
            if (issecretvalue and issecretvalue(atlas)) or type(atlas)~="string" then return false end
            rank=A.bossArt[atlas:lower()]
        end
        if (top or boss) and rank~="Rare" and rank~="Elite" and rank~="Boss" then return false end
        local plate=r and box(f.PlateFrame and f.PlateFrame.NameBox)
        local border=not plate and box(f.Border)
        local style=r and (plate and "Plate" or "Ring") or face and "Square" or "Bar"
        local name="FlareUI-Unit-"..style.."-"..(rank or "Normal")
        local signature=name..table.concat(sig,"/")
        if previous~=signature then
            profile=build(s.tools,bank,key,root.width,root.height,r,face,rank,boss,top,bot,health,power,plate,border)
            previous=signature
        end
        -- Ring.Icons owns Boss and sits above both the portrait and
        -- Overlay. Use the plain art host, never the secure unit button.
        local parent=r and ring.Icons or f.Overlay
        if not parent then return false end
        local ok,blocked=pcall(footprint,s,key,f,root)
        if not ok then blocked=occupied end
        return name,parent,f,root.width,root.height,blocked,profile,hidden
    end,sameRank)
end

local events
table.insert(A.modules,function(s)
    local api=s.unitAPI
    if not api then return end
    local bank=materials(s.tools)
    for _,key in ipairs(keys) do unit(s,api,bank,key) end
    return function()
        local function refresh()
            for _,key in ipairs(keys) do s.invalidate(key) end
        end
        if s.host.UnitFrames then s.watch(s.host.UnitFrames,{"Refresh","SettleAfterLogin"},refresh) end
        if type(api.RegisterCallback)=="function" and type(api.UnregisterCallback)=="function" then
            -- RegisterCallback stores the owner before refreshing ring levels.
            s.cleanup(function() api:UnregisterCallback(s) end)
            api:RegisterCallback(s,function(key) s.recheck(key) end)
        end
        events=events or CreateFrame("Frame")
        events:SetScript("OnEvent",function(_,event,key)
            if event=="PLAYER_TARGET_CHANGED" then s.recheck("target")
            elseif event=="PLAYER_FOCUS_CHANGED" then s.recheck("focus")
            elseif key=="target" or key=="focus" then s.recheck(key) end
        end)
        local names={"PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","UNIT_CLASSIFICATION_CHANGED"}
        for _,name in ipairs(names) do events:RegisterEvent(name) end
        s.cleanup(function()
            events:SetScript("OnEvent",nil)
            for _,name in ipairs(names) do events:UnregisterEvent(name) end
        end)
    end
end)
