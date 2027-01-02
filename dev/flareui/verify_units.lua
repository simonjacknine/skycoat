-- Replay the pinned layout and rank code against the active integration. Consume
-- these samples locally so the measurement run still emits each record once.
local function no() return false end
local function noop() end
-- Inspect real playback on each host preset and additional portrait and
-- rank variants without rendering every slider position.
local weather={player="addon-square",target="flareui-rare-scale-150-right",focus="forever-elite-reverse-fill-left"}
local matrix=dofile("tests/helpers/weather_visibility.lua")
-- Independent expectations from the native unit rows of the weather matrix.
local common={"snow","snowfall","snowdrift","ice","icewind","icefringe","icicle","icechips","meltwater",
    "rain","rainfilm","runoff","storm","lightning","sand","sandstorm","wind","fog"}
local function checkClasses(label,classes,rank)
    for _,class in ipairs(common) do
        assert(classes[class] and classes[class][1],label.." missing "..class)
    end
    for _,class in ipairs({"glaze","snowslide"}) do
        local present=classes[class] and classes[class][1]~=nil or false
        assert(present==(rank==nil),label.." wrong decoration policy for "..class)
    end
end

-- Check the painted contacts, not just the presence of a class. The
-- native I05 sheets are handed and the portrait path starts above the rim.
local function checkContacts(label,profile,p)
    local right=p.ringSide=="LEFT"
    local arc,plate,top,ice
    for _,row in ipairs(profile.layers) do
        if row.class=="glaze" and row.fracture then
            local player=row.fracture.intact:find("PlayerFrame",1,true)~=nil
            if player==right then plate=row end
        elseif row.class=="snowslide" and row.motionKey==(right and "v1.Particles.S04Arc" or "v1.Particles.RingRight") then
            arc=row
        elseif row.class=="snow" and row.phases[1]:find("RailS02",1,true) then
            top=row
        elseif row.class=="ice" and row.phases[1]:find("RailI01",1,true) then
            if not ice or row.y>ice.y then ice=row end
        end
    end
    assert(plate and plate.height==plate.fracture.flipbook.height,label.." missing free-edge I05")
    local edge=plate.x+(right and 6.5 or 34.7)
    if p.style=="forever" then
        -- The straight metal edge lies between the name slot and the
        -- outside of the plate, one art pixel beyond the name slot.
        local trim=right and p.nameLeft+p.nameWidth or p.nameLeft
        local overhang=right and edge-trim or trim-edge
        assert(math.abs(overhang-p.ringDiameter/61.8)<.1,label.." detached plate I05")
    else
        assert(math.abs(edge-(right and profile.width or 0))<=2,label.." detached I05")
    end
    assert(arc,label.." wrong portrait particle book")
    local radius=p.ringDiameter/2
    assert(arc.width>radius*1.25 and arc.height>radius*1.95,label.." undersized portrait slide")
    local x=arc.x+arc.width*(right and 42/59 or 11/80)
    local y=-arc.y+arc.height*(right and 12.8/96 or 18/164)
    local dx,dy=x-(p.ringLeft+radius),y-(p.ringTop+radius)
    assert((dx<0)==right and dy<0 and math.abs(math.sqrt(dx*dx+dy*dy)-radius)<radius*.15,
        label.." slide did not start on the upper shoulder")
    if p.style=="flareui" then
        local first=profile.immersive[1]
        assert(top and ice and first and math.abs((12-top.y)-(2.5-ice.y))<.01,
            label.." split top contacts")
        assert(2.5-ice.y+2.18>=-first.y,label.." uncovered gap before the frost")
    end
end

-- A mirrored fill must not move the ornament to the opposite side.
-- Compare its snow contact with the actual atlas or segmented dragon.
local function checkDecoration(label,host,rows)
    local region=host.RingFrame and host.RingFrame.Boss or host.FUIDragon.top
    local ratio=region:GetEffectiveScale()/host:GetEffectiveScale()
    local left=region:GetLeft()*ratio-host:GetLeft()
    local right=left+region:GetWidth()*ratio
    for _,row in ipairs(rows) do
        local t=row.texture
        local center=t.x+t.w/2
        if t.point=="TOPLEFT" and t.relative=="TOPLEFT" and center>=left and center<=right then return end
    end
    error(label.." missing snow over rank art")
end
local cases={
    "addon-preset","addon-small","addon-wide","addon-tall","addon-square",
    "flareui-preset","flareui-small-ring","flareui-large-ring","flareui-tall",
    "forever-preset","forever-no-power","forever-min-clamp",
}
local function selection(key)
    local wanted={}
    for _,id in ipairs(cases) do wanted[id]=true end
    if key~="player" then
        for _,style in ipairs({"addon","flareui","forever"}) do
            for _,side in ipairs({"left","right"}) do
                for _,rank in ipairs({"normal","rare","rareelite","elite","worldboss"}) do
                    wanted[style.."-"..rank.."-"..side]=true
                end
            end
        end
        wanted["addon-elite-hidden-right"]=true
        wanted["addon-rare-bare-16-left"]=true
        wanted["addon-worldboss-bare-120-right"]=true
        wanted["forever-elite-reverse-fill-left"]=true
        wanted["forever-rare-boss-right"]=true
        wanted["flareui-rare-scale-150-right"]=true
        wanted["flareui-rare-quest-left"]=true
    end
    return wanted
end

return function(sim)
    local driver=sim.core.profileRenderer
    local savedAPI,savedTracker=FlareUI_UnitFramesAPI,FlareUI_QuestTrackerAPI
    local savedHost,savedDB=FlareUI.ObjectiveTracker,FlareUI.db
    local player,target=SkycoatDB.player,SkycoatDB.target
    local savedClass=UnitClassification
    local wanted,classes={},{}
    local units={enabled=true,units={}}
    for _,key in ipairs({"player","target","focus"}) do
        wanted[key]=selection(key)
        units.units[key]={enabled=true}
    end
    SkycoatDB.player,SkycoatDB.target=true,true
    UnitClassification=function(key) return classes[key] end
    FlareUI.db={profile={unitframes=units,objectivetracker={enabled=false}}}
    FlareUI.ObjectiveTracker={GetFrame=noop,WantedInMode=no,Pad={Parts=noop}}
    FlareUI_QuestTrackerAPI={version=1,IsActive=no,RegisterCallback=noop,UnregisterCallback=noop}

    local function refresh(key)
        SkycoatWeatherProfiles.Invalidate(key)
        sim.client.run(.35,20)
    end
    local function capture(key,id,p)
        if not wanted[key][id] then return end
        wanted[key][id]=nil
        local label=key.."/"..id
        local host=assert(FlareUI_UnitFramesAPI:GetFrame(key),label)
        -- Layout was built with preset values, decoration with live unit
        -- inputs. Present this frame as live through the real v1 getter.
        host.fuiSample=nil
        classes[key]=p.classification
        units.foreverStyle,units.plateStyle=p.style~="addon",p.style=="forever"
        if not sim.adapter.running then
            sim.client.event("PLAYER_ENTERING_WORLD",false,false)
            assert(sim.adapter.running,sim.client.messages[#sim.client.messages])
        end
        refresh(key)
        assert(driver:boundIntegration(key)=="FlareUI",label.." lost its owner")
        local layout=assert(driver:boundLayout(key),label.." did not bind")
        local style=p.style=="forever" and "Plate" or p.style=="flareui" and "Ring"
            or p.portraitMode=="none" and "Bar" or "Square"
        assert(layout=="FlareUI-Unit-"..style.."-"..(p.rankKind or "Normal"),label.." unexpected layout "..layout)
        local painted=host.RingFrame and host.RingFrame.Icons or host.Overlay
        assert(driver:matchesAnchor(key,layout,painted,host),label.." stale anchor")
        local view=sim.playback(key)
        checkClasses(label,view.classes,p.rankKind)
        if p.ringSide and not p.rankKind then checkContacts(label,view.profile,p) end
        if p.rankKind then
            checkDecoration(label,host,view.classes.snow)
            for _,row in ipairs(view.classes.sandstorm) do
                assert(not (row.loop and row.loop.support),label.." spill crossed the ornament")
            end
        end
        local frame=view.frame
        assert(math.abs(frame:GetWidth()-host:GetWidth())<.01 and
            math.abs(frame:GetHeight()-host:GetHeight())<.01,label.." mismatched frame extent")
        if id==weather[key] or id:match("%-preset$") then
            matrix.check(sim.client,sim.core,{[key]="full"})
            host:SetAlpha(.4)
            assert(math.abs(frame:GetEffectiveAlpha()-.4)<.001,label.." stale weather opacity")
            host:SetAlpha(1)
            if key~="player" then
                sim.client.combat=true
                sim.client.event(key=="target" and "PLAYER_TARGET_CHANGED" or "PLAYER_FOCUS_CHANGED")
                sim.client.run(.3,20)
                assert(matrix.visible(sim.core,key,"fog"),label.." lost unchanged rank during combat")
                sim.client.combat=false
                sim.client.event("PLAYER_REGEN_ENABLED")
                sim.client.run(.3,20)
            end
            host:Hide()
            refresh(key)
            assert(not driver:isBound(key) and driver:visibleRegionCount(key)==0,label.." left stale weather")
            host:Show()
            refresh(key)
            assert(matrix.visible(sim.core,key,"fog"),label.." lost weather on reshow")
            sim.client.command("temperature auto")
            sim.client.command("live")
        end
    end
    dofile("dev/flareui/units.lua")(setmetatable({capture=capture},{__index=sim}))
    for key,pending in pairs(wanted) do
        assert(not next(pending),key.." missing sample "..tostring(next(pending)))
    end
    assert(driver:isBound("tracker") and not driver:boundIntegration("tracker"),"lost native tracker")
    SlashCmdList.SKYCOATFLARE("stop")
    SkycoatDB.player,SkycoatDB.target=player,target
    UnitClassification=savedClass
    FlareUI_UnitFramesAPI,FlareUI_QuestTrackerAPI=savedAPI,savedTracker
    FlareUI.ObjectiveTracker,FlareUI.db=savedHost,savedDB
    sim.client.run(.35,20)
    for key in pairs(wanted) do assert(not driver:boundIntegration(key),key.." still owned after stop") end
end
