local _,A=...
local keys={"player","target","focus"}

-- These pre-baked contacts ship in Skycoat's BBF sibling. Reading the
-- textures does not load its Lua or require the BetterBlizzFrames host.
local function contact(class,name,count,wet)
    local function phases(id)
        if not id then return end
        local paths={}
        for i=1,count do
            paths[i]="Interface\\AddOns\\Skycoat_BetterBlizzFrames\\Media\\"..id.."V01P"..i..".tga"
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

local function materials(tools)
    local rows={tools.emitter("S04Arc"),tools.emitter("RingRight"),tools.emitter("I04Chips"),
        tools.emitter("S04Rail")}
    tools.configureRows(rows)
    local arc={contact("rainfilm","BBFPortrait\\ArcR03",4),contact("glaze","BBFPortrait\\ArcI02",4)}
    for _,row in ipairs(tools.portraitArc.arc) do arc[#arc+1]=row end
    return {arc=arc,particles=rows,slides=A.slides(tools),gold=ornament("gold"),winged=ornament("winged")}
end

local function round(profile,bank,r,face,rank,boss)
    local cx,cy=r.x+r.w/2,r.y+r.h/2
    local left=cx<profile.width/2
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
        glass.glass=true
        table.insert(profile.layers,A.place(glass,face.x,-face.y,face.w/128,face.h/128))
    end
end

local function build(tools,bank,w,h,r,face,rank,boss,top,bot,health,power)
    -- FlareUI's bars start four units below the root. Place snow,
    -- frost, sand and rain on the visible trim just outside the bar.
    -- The Forever nameplate has a separate header above its health row.
    local lip=health and math.min(3,math.max(0,health.y-1)) or 0
    local left,right=1,w-1
    local outerLeft=r and r.x+r.w/2<w/2
    if r then
        -- Intersect the actual shoulder with the straight ledge. The
        -- portrait diameter can be larger or smaller than the bar height.
        local radius=r.w/2
        local dx=math.sqrt(math.max(0,radius^2-(r.y+radius-lip)^2))
        -- Overlap the last transparent texel of the two contacts.
        if outerLeft then left=math.max(0,r.x+radius+dx-1)
        else right=math.min(w,r.x+radius-dx+1) end
    end
    if right-left<12 then left,right=0,w end
    local profile=A.rails(tools.rails,w,h,left,lip,right,h,math.min(1,h/28))
    profile.unitFace=true
    if rank then
        -- The decorated native target omits the ordinary interior and
        -- support-dependent spills. Keep the independent airborne gust.
        profile.immersive={}
        for i=#profile.layers,1,-1 do
            local row=profile.layers[i]
            if row.loop and row.loop.support=="sand" then table.remove(profile.layers,i) end
        end
    elseif health then
        local bottom=power and power.y+power.h or health.y+health.h
        for i,row in ipairs(profile.immersive) do
            profile.immersive[i]=A.place(row,health.x,-health.y,health.w/row.width,(bottom-health.y)/row.height)
        end
    end
    if r then round(profile,bank,r,face,rank,boss) end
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
        local depth=h-lip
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
    table.insert(profile.layers,A.place(chips,left,3-h,(right-left)/chips.width,1))
    A.addTip(profile,tools,left+(right-left)*(outerLeft and .82 or .18),h)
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
        local style=r and (plate and "Plate" or "Ring") or face and "Square" or "Bar"
        local name="FlareUI-Unit-"..style.."-"..(rank or "Normal")
        local signature=name..table.concat(sig,"/")
        if previous~=signature then
            profile=build(s.tools,bank,root.width,root.height,r,face,rank,boss,top,bot,health,power)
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
    local api=FlareUI_UnitFramesAPI
    if not api or api.version~=1 or not api.GetFrame or not api.GetPortrait then return end
    local bank=materials(s.tools)
    for _,key in ipairs(keys) do unit(s,api,bank,key) end
    return function()
        local function refresh()
            for _,key in ipairs(keys) do s.invalidate(key) end
        end
        if s.host.UnitFrames then s.watch(s.host.UnitFrames,{"Refresh","SettleAfterLogin"},refresh) end
        if api.RegisterCallback and api.UnregisterCallback then
            api:RegisterCallback(s,function(key) s.recheck(key) end)
            s.cleanup(function() api:UnregisterCallback(s) end)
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
