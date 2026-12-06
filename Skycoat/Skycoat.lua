local addonName, A = ...
local driver=CreateFrame("Frame")
local R={mode="live", live={}, manual={minute=1170,kind="rain",level=2}, light={}, surfaces={}, edges={},
    events=0, nextDraw=0, nextBind=0, nextRead=0, play=0, ticks=0, nonce=0}
A.runtime=R
local db,ready,weatherEvent,nextLoaded
local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffdfb780Skycoat|r  "..msg) end
local function newSeed()
    R.nonce=R.nonce+1
    local stamp=type(GetServerTime)=="function" and GetServerTime() or 8159
    return A.hash(stamp,math.floor(GetTime()*100)+R.nonce)
end

local function advanceReal(now)
    local l=R.live
    local elapsed=now-(R.realAt or now)
    R.realAt=now
    if not l.kind or elapsed<=0 then return end
    -- A long hidden interval is integrated in bounded work with the last input.
    local steps=math.min(80,math.ceil(elapsed/.4))
    local air=l.thermal or "unlocated"
    for i=1,steps do A.advance(R.real,l.minute,l.kind,l.level,1,elapsed/steps,l.day,air,l.ambient) end
end

local function readLive(now)
    advanceReal(now)
    local l=R.live
    l.minute,l.day=A.readTime()
    l.kind,l.level,l.id,l.raw=A.readWeather(db.calibration)
    l.thermal,l.place,l.climateSource,l.ambient=A.readZoneClimate()
    A.advance(R.real,l.minute,l.kind,l.level,1,0,l.day,l.thermal or "unlocated",l.ambient)
    R.nextRead=now+4
end

local function sceneAt(t)
    if R.mode=="demo" then return A.demoScene(t) end
    if R.mode=="schmelze" then return A.thawScene(t) end
    if R.mode=="schmiede" then return A.forgeScene(t) end
    if R.mode=="klimawechsel" then return A.ambientScene(t) end
    if R.mode=="sandsturm" then return A.sandScene(t) end
    if R.mode=="material" then return A.materialScene(t) end
    if R.mode=="lang" then return A.longScene(t) end
    if R.mode=="kanten" then return A.contourScene(t) end
    if R.mode=="loop" then return A.loopScene(t) end
    local src=R.mode=="live" and R.live or R.manual
    return src.minute,src.kind,src.level,1,src.day,src.thermal,src.place,src.ambient
end

local simulationSpeeds={demo=3,schmelze=3,lang=1.5}
local function simulation(now)
    if R.mode=="live" then advanceReal(now); return R.real end
    local elapsed=math.max(0,now-R.playAt)
    R.playAt=now
    -- Loading screens or a sleeping client can return minutes in a single frame.
    -- The analytic loop is seekable. Other demos resume at the suspended tick.
    if elapsed>2 and R.mode~="loop" then elapsed=0 end
    R.play=R.play+elapsed
    if R.mode=="loop" then A.sampleLoop(R.sim,R.play,elapsed); return R.sim end
    -- A real pause in display playback freezes the demonstration. Ordinary slow
    -- frames get the same 20 Hz simulation ticks as a high-refresh capture.
    local finish=math.floor(R.play*20+.000001)
    local dt=(simulationSpeeds[R.mode] or 1)/20
    for i=R.ticks+1,finish do
        local minute,kind,level,gain,day,thermal,_,ambient=sceneAt((i-.5)/20)
        A.advance(R.sim,minute,kind,level,gain,dt,day,thermal,ambient)
    end
    R.ticks=finish
    return R.sim
end

local function hidden()
    if not db.enabled or R.combat or (InCombatLockdown and InCombatLockdown()) then return true end
    for _,key in ipairs(A.moduleKeys) do
        if db[key] and (not A.optionalModules[key] or nextLoaded) then return false end
    end
    return true
end

local function clearBrush()
    R.pointer=nil
    if R.brushPending then
        for _,edge in pairs(R.edges) do edge:clearBrush() end
        R.brushPending=nil
    end
end

local function paint(now,force,touched)
    if hidden() then
        clearBrush()
        for _,surface in pairs(R.surfaces) do surface:hide() end
        for _,edge in pairs(R.edges) do edge:hide() end
        R.playAt=now
        R.paused=true
        return
    end
    if not force and now<R.nextBind then
        for _,edge in pairs(R.edges) do
            if edge:needsLayout() then R.nextBind=0; break end
        end
    end
    if force or now>=R.nextBind then
        local ui=A.inspectUI()
        for _,key in ipairs(A.moduleKeys) do
            local surface,edge=R.surfaces[key],R.edges[key]
            local host,art,arcs
            if surface then
                if db[key] and not ui[key] then host,art,arcs=A.findSurface(key,ui) end
                local changed=not surface.active or art~=surface.art or arcs~=surface.openArcs or (art and
                    (surface.w~=art:GetWidth() or surface.h~=art:GetHeight() or art:GetAtlas()~=surface.atlas))
                if surface:bind(host,art,arcs) and changed then force=true end
            end
            local geometry=db[key] and A.resolveEdges(key,host,art,arcs,ui) or nil
            if edge:bind(geometry) then
                if A.optionalModules[key] and #edge.routes>0 then
                    A.wakeRunoff(R.real,key)
                    A.wakeRunoff(R.sim,key)
                end
                R.pointer=nil
                if R.brushPending then edge:clearBrush() end
                force=true
            end
        end
        R.lastBind=now; R.nextBind=now+.55
    end
    local any=false
    for _,surface in pairs(R.surfaces) do
        if surface.active then
            if surface:sourceVisible() then any=true else surface:hide() end
        end
    end
    for _,edge in pairs(R.edges) do
        if edge.active then
            if edge:sourceVisible() then any=true else edge:hide() end
        end
    end
    if not any then clearBrush(); R.paused=true; R.playAt=now; R.nextDraw=now+.25; return end
    if R.paused then R.playAt=now; R.paused=false end
    local s=simulation(now)
    local minute,_,_,_,day=sceneAt(R.play)
    local l=R.light
    local oldPower,oldX,oldY,oldR,oldG=l.power,l.x,l.y,l.r,l.g
    A.mixLight(l,minute,day,R.mode=="live" and (now-(R.lightAt or now)) or nil)
    R.lightAt=now
    local glowStep=math.floor((s.glow or 0)*1024+.5)
    local steaming=(s.steam or 0)>.0005
    local heatChanged=glowStep~=R.drawnGlow or steaming~=R.drawnSteam
    local coating=math.floor((s.condensation or 0)*1024+.5)
    local drift=math.floor((s.drift or 0)*1024+.5)
    local clock=R.mode=="live" and now or R.play
    if touched then R.brushPending=true end
    local brushDraw=R.brushPending
    if brushDraw then
        R.brushPending=nil
        for _,edge in pairs(R.edges) do
            if edge.active and edge:brushAnimating(clock) then R.brushPending=true; break end
        end
    end
    local dynamic=R.mode~="live" or s.snow+s.wet+s.dust+s.frost+s.mist+s.wind+s.dew+s.rain+s.fall+s.blow+(s.ice or 0)+(s.runoffActive or 0)>.0005
        or steaming or heatChanged or coating~=R.drawnCoating or drift~=R.drawnDrift
        or (s.sandImpact or 0)>.0005 or (not db.reduced and l.moon>.001) or brushDraw
    if dynamic or force or (R.edges.minimap.active and R.edges.minimap.compassDirty)
        or l.power~=oldPower or l.x~=oldX or l.y~=oldY or l.r~=oldR or l.g~=oldG then
        for _,surface in pairs(R.surfaces) do
            if surface.active then surface:draw(s,l,db,clock,R.mode=="loop") end
        end
        for _,edge in pairs(R.edges) do
            if edge.active then edge:draw(s,l,db,clock,R.mode=="loop") end
        end
        R.drawnGlow,R.drawnSteam=glowStep,steaming
        R.drawnCoating,R.drawnDrift=coating,drift
    end
    R.nextDraw=now+(dynamic and (db.reduced and .16 or .049) or .24)
end

local function onUpdate()
    local now=GetTime()
    R.edges.minimap:guardCompass()
    local touched=db.wischen and A.pollBrush(R,db,now)
    if not touched and now+.000001<R.nextDraw then
        -- A native rotating compass can move between ordinary material ticks.
        R.surfaces.minimap:guardCompass()
        return
    end
    if now>=R.nextRead then readLive(now) end
    paint(now,false,touched)
end
local function refresh()
    local now=GetTime()
    R.pointer=nil
    if hidden() then
        driver:SetScript("OnUpdate",nil)
    else
        driver:SetScript("OnUpdate",onUpdate)
    end
    paint(now,true)
end

local optionsRequested=false
local function openRequestedOptions()
    if not optionsRequested or R.combat or (InCombatLockdown and InCombatLockdown()) then return end
    if A.registerOptions(db) and A.openOptions() then
        optionsRequested=false
        db.effectSetupComplete=true
    end
end

local function requestOptions()
    optionsRequested=true
    openRequestedOptions()
end

local function chooseEffect(level)
    db.effekt=level
    db.effectSetupComplete=true
    optionsRequested=false
    refresh()
    say("Effektstärke "..A.effectProfileNames[level]..".")
end

local function activate(mode)
    clearBrush()
    R.mode=mode; R.play=0; R.playAt=GetTime(); R.ticks=0; R.light={}; R.lightAt=nil
    if mode=="live" then readLive(R.playAt)
    else
        local seed=db.seedRandom and newSeed() or db.seed
        R.sim=mode=="loop" and A.primeLoop(seed) or A.newState(seed)
        local m,k,n,g,day,thermal,_,ambient=sceneAt(0)
        if mode~="loop" then A.advance(R.sim,m,k,n,g,0,day,thermal,ambient) end
    end
    refresh()
end

local function initialize()
    if type(SkycoatDB)~="table" then SkycoatDB={} end
    if type(SkycoatSurface)~="table" then SkycoatSurface={} end
    db=SkycoatDB
    if type(db.effectSetupComplete)~="boolean" then
        -- Earlier releases already saved account settings, including effect strength.
        db.effectSetupComplete=next(db)~=nil
    end
    if not A.effectGain[db.effekt] then db.effekt=2 end
    if type(db.enabled)~="boolean" then db.enabled=true end
    if type(db.minimapIcon)~="boolean" then db.minimapIcon=true end
    for _,key in ipairs({"reduced","blitz","seedRandom","wischen"}) do if type(db[key])~="boolean" then db[key]=false end end
    if not A.finite(db.seed) or db.seed<1 or db.seed>2147483646 then db.seed=1729 end
    if type(db.calibration)~="table" then db.calibration={} end
    R.real=A.restoreState(SkycoatSurface.world,newSeed())
    for _,key in ipairs(A.moduleKeys) do
        if type(db[key])~="boolean" then db[key]=true end
        R.edges[key]=A.newOverhang(key)
    end
    R.surfaces.minimap=A.newSurface("minimap")
    R.surfaces.tracker=A.newSurface("tracker")
    nextLoaded=nextLoaded or type(QuestTargets_ToggleTargetTracker)=="function"
        or QuestTargetsFrame~=nil or QuestTargetsMaster~=nil
        or C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("QuestTargets")
    R.combat=InCombatLockdown and InCombatLockdown()
    ready=true
    activate("live")
    A.registerOptions(db)
end
local function registerOptional(event)
    if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(event) then return false end
    local ok,result=pcall(driver.RegisterEvent,driver,event)
    return ok and result~=false
end
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do driver:RegisterEvent(event) end
local layoutEvents={PLAYER_TARGET_CHANGED=true,UNIT_CLASSIFICATION_CHANGED=true,UNIT_PORTRAIT_UPDATE=true,
    UNIT_AURA=true,UPDATE_SHAPESHIFT_FORM=true,ACTIONBAR_PAGE_CHANGED=true,UPDATE_BONUS_ACTIONBAR=true,
    UPDATE_OVERRIDE_ACTIONBAR=true,UPDATE_VEHICLE_ACTIONBAR=true,PLAYER_SPECIALIZATION_CHANGED=true,
    SPELL_ACTIVATION_OVERLAY_GLOW_SHOW=true,SPELL_ACTIVATION_OVERLAY_GLOW_HIDE=true}
for event in pairs(layoutEvents) do registerOptional(event) end
weatherEvent=registerOptional("WEATHER_CHANGED")
for _,event in ipairs({"DIEL_CYCLE_CHANGED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","CVAR_UPDATE","QUEST_LOG_UPDATE",
    "EDIT_MODE_LAYOUTS_UPDATED"}) do registerOptional(event) end
driver:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" then
        if arg=="QuestTargets" then nextLoaded=true end
        if not ready and arg==addonName then initialize()
        elseif ready and arg=="Blizzard_Settings_Shared" then
            A.registerOptions(db)
            openRequestedOptions()
        elseif ready and arg=="Blizzard_Minimap" then
            A.updateMinimapButton(db,requestOptions)
            refresh()
        elseif ready and (arg=="Blizzard_ObjectiveTracker" or arg=="Blizzard_UnitFrame" or arg=="Blizzard_ActionBar" or arg=="QuestTargets") then refresh() end
        return
    end
    if not ready then return end
    local now=GetTime()
    if event=="PLAYER_LOGOUT" then
        advanceReal(now)
        SkycoatSurface.world=A.saveState(R.real)
    elseif event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then
        R.combat=event=="PLAYER_REGEN_DISABLED"; refresh()
        if not R.combat then
            A.updateMinimapButton(db,requestOptions)
            openRequestedOptions()
        end
    elseif event=="CVAR_UPDATE" then
        if type(arg)=="string" and arg:lower()=="rotateminimap" then refresh() end
    elseif layoutEvents[event] then
        if event=="PLAYER_TARGET_CHANGED" then refresh()
        elseif event~="UNIT_AURA" or arg=="target" or arg=="player" then
            R.nextBind=math.min(R.nextBind, math.max(now,(R.lastBind or 0)+.16))
        end
    elseif event=="QUEST_LOG_UPDATE" then
        R.nextBind=0
    elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" or event=="EDIT_MODE_LAYOUTS_UPDATED" then
        A.updateMinimapButton(db,requestOptions)
        refresh()
    else
        if event=="PLAYER_LOGIN" or event=="PLAYER_ENTERING_WORLD" then
            A.updateMinimapButton(db,requestOptions)
            if event=="PLAYER_LOGIN" and not db.effectSetupComplete then optionsRequested=true end
            openRequestedOptions()
        end
        if event=="PLAYER_ENTERING_WORLD" or event:find("^ZONE_CHANGED") then R.pointer=nil end
        if event=="WEATHER_CHANGED" then R.events=R.events+1 end
        readLive(now); paint(now,true)
    end
end)

local modes=A.modeNames
local airNames={cold="kalt",mild="mild"}
local levels={leicht=1,mittel=2,stark=3}
local effectLevels={gering=1,balanced=2,immersiv=3,["1"]=1,["2"]=2,["3"]=3}
local kinds={klar="clear",regen="rain",schnee="snow",sandsturm="sand",sonstiges="misc",unbekannt="unknown",
    sturm="storm",gewitter="storm",nebel="fog",frost="frost",tau="dew",wind="wind"}
local phases={morgen=390,tag=780,daemmerung=1170,nacht=1380}
local function timeArgument(w)
    if phases[w] then return phases[w] end
    local h,m=w:match("^(%d%d?):(%d%d)$")
    h,m=tonumber(h),tonumber(m)
    if h and h<24 and m<60 then return h*60+m end
end
local function timeText(m) return m and ("%02d:%02d"):format(math.floor(m/60)%24,math.floor(m)%60) or "Uhrzeit unbekannt" end
local function hasLevel(k) return k~="clear" and k~="unknown" end
local function label(k,n) return A.weatherNames[k]..(n and " · "..A.levelNames[n] or "") end
local function airText(thermal,place)
    local air=type(thermal)=="number" and ("%+d °C"):format(thermal) or (airNames[thermal] or "automatisch")
    return place and (place.." · "..air) or air
end
local function metalText(celsius)
    if celsius then return (" · Fassung %+.1f °C"):format(celsius):gsub("%.",",") end
    return ""
end
local function ambientText(profile)
    if not profile then return "" end
    local sand=(profile.sand or 0)>=.5 and " · sandiger Boden" or ""
    return (" · Luftfeuchte %d %%"):format(math.floor(profile.humidity*100+.5))..sand
end
local function describeClimate()
    local l=R.live
    if l.thermal==nil then
        say("Spielerzone · "..(l.place or "Ort offen").." · Klimaprofil offen")
    else
        say("Spielerzone · "..airText(l.thermal,l.place).." · Zonenklima (Modell)"..
            (l.climateSource=="parent" and " · vom übergeordneten Gebiet" or "")..ambientText(l.ambient)
            ..metalText(R.mode=="live" and R.real.surfaceC))
    end
end
local function manual(m,k,n,thermal,copyWeather,place,base,humidity)
    local t=R.manual
    local now=GetTime()
    paint(now,false)
    if R.mode=="live" then
        advanceReal(now)
        if copyWeather then
            -- A temperature probe starts with the actual wet footprint and
            -- independent material buffers. Live weather continues in R.real.
            R.sim=A.restoreState(A.saveState(R.real),R.real.seed)
        else R.sim=A.newState(db.seedRandom and newSeed() or db.seed) end
    end
    R.sim.film=nil
    if R.mode~="test" then clearBrush(); R.ticks=0; R.play=0; R.playAt=now end
    R.mode="test"
    t.minute,t.kind,t.level,t.thermal,t.place=m,k,n,thermal,place
    t.zoneAmbient,t.humidityOverride=base,humidity
    t.ambient=humidity and {humidity=humidity,sand=base and base.sand or 0} or base
    A.advance(R.sim,m,k,n,1,0,nil,thermal,t.ambient)
    refresh()
    say("Einzeltest · "..timeText(m).." · "..label(k,n).." · Simulierte Luft "..airText(thermal,place)..ambientText(t.ambient))
end
local function currentSelection()
    if R.mode=="live" then
        local l=R.live
        return l.minute or (l.day==false and 1380 or 780),l.kind,l.level,1,l.day,l.thermal,l.place,l.ambient
    elseif R.mode=="test" then
        local t=R.manual
        return t.minute,t.kind,t.level,1,t.day,t.thermal,t.place,t.zoneAmbient,t.humidityOverride
    end
    return sceneAt(R.play)
end
local function nameKey(text)
    return (text:lower():gsub("’","'"):gsub("Ä","ae"):gsub("ä","ae"):gsub("Ö","oe"):gsub("ö","oe")
        :gsub("Ü","ue"):gsub("ü","ue"):gsub("ß","ss"):gsub("%s+"," "):match("^%s*(.-)%s*$"))
end
local function probeZone(name)
    local wanted=nameKey(name)
    for place,temperature in pairs(A.climateCatalog.names) do
        if nameKey(place)==wanted then
            local m,k,n=currentSelection()
            manual(m,k,n,temperature,true,place,A.climateCatalog.ambientByName[place])
            return
        end
    end
    say("Für diesen Namen ist kein Zonenprofil hinterlegt. Die Schreibweisen stehen in Zonenklima.md.")
end
local function signal()
    local l=R.live
    return timeText(l.minute).." · natives Tag/Nacht-Signal "..(l.day==nil and "offen" or (l.day and "Tag" or "Nacht"))
end
local function measurements()
    local l=R.live
    local ref=db.calibration[l.kind] or {}
    say("Client · "..label(l.kind,l.level).." · Typ "..tostring(l.id or "–").." · Rohstärke "..tostring(l.raw or "–"))
    if hasLevel(l.kind) then
        say(("Gemessene Referenzen für %s · Leicht %s · Mittel %s · Stark %s"):format(A.weatherNames[l.kind],
            tostring(ref[1] or "–"),tostring(ref[2] or "–"),tostring(ref[3] or "–")))
        if not (ref[1] and ref[2] and ref[3]) then say("Bis zur vollständigen Messreihe gilt Leicht.") end
    end
end
local function status()
    readLive(GetTime())
    local m,k,n,_,_,thermal,place,ambient=sceneAt(R.play)
    say(modes[R.mode].." · "..timeText(m).." · "..label(k,n).." · Effekt "..A.effectProfileNames[db.effekt]
        ..(R.mode~="live" and (" · Seed "..R.sim.seed.." · Luft "..airText(thermal,place)..ambientText(ambient)..metalText(R.sim.surfaceC)) or ""))
    say("Client · "..signal().." · WEATHER_CHANGED "..(weatherEvent and (R.events.." empfangen") or "nicht verfügbar"))
    describeClimate()
    local parts={}
    for _,k in ipairs(A.moduleKeys) do
        local active=R.edges[k].active or (R.surfaces[k] and R.surfaces[k].active)
        local state=not db[k] and "aus" or (active and "aktiv" or "ruht")
        if R.edges[k].active and R.edges[k].geom.provider then state=state.." ("..R.edges[k].geom.provider..")" end
        parts[#parts+1]=A.moduleNames[k].." "..state
    end
    say(table.concat(parts," · "))
    say("Gesamt "..(db.enabled and "an" or "aus").." · Bewegung "..(db.reduced and "weniger" or "normal")
        .." · Wischen "..(db.wischen and "an" or "aus"))
    measurements()
end
local function help()
    say("/skycoat demo · lang · kanten · loop · schmelze · schmiede · klimawechsel · sandsturm · material · live · status · an · aus")
    say("/skycoat test <HH:MM|morgen|tag|dämmerung|nacht> <Wetter> [leicht|mittel|stark]")
    say("/skycoat zeit <Zeit> · wetter <Wetter> · stärke <Stufe>")
    say("/skycoat optionen · Einstellungen öffnen. /skycoat effekt gering|balanced|immersiv · Profil direkt wählen.")
    say("/skycoat symbol an|aus · Minimap-Symbol anzeigen oder ausblenden.")
    say("/skycoat temperatur <kalt|mild|auto> · Luft im Einzeltest")
    say("/skycoat feuchte <0–100|auto> · relative Luftfeuchte im Einzeltest")
    say("/skycoat wischen an|aus · mit freiem Mauszeiger über Schnee, Wasser oder Sand streichen")
    say("/skycoat klima · Spielerzone und Modelltemperatur anzeigen. klima <Zonenname> · Zonenklima im Einzeltest ausprobieren.")
    say("Wetter · klar, regen, schnee, sandsturm, sonstiges, unbekannt, gewitter, nebel, frost, tau, wind")
    say("/skycoat seed <Zahl|fest|zufall> · modul <minimap|tracker|spieler|ziel|aktionsleiste|next|nextleiste> an|aus · bewegung weniger|normal · blitz an|aus")
    say("/skycoat messen [leicht|mittel|stark] · Referenz aus dem Live-Client übernehmen")
end
SLASH_SKYCOAT1="/skycoat"
local function command(input)
    if not ready then return end
    local words={}
    for w in (input or ""):lower():gsub("ä","ae"):gsub("Ä","ae"):gmatch("%S+") do words[#words+1]=w end
    local cmd,arg,third=words[1],words[2],words[3]
    if cmd=="modul" then
        local aliases={spieler="player",ziel="target",aktionsleiste="actionbar",nextleiste="nextbar"}
        arg=aliases[arg] or arg
    end
    if modes[cmd] and cmd~="test" and #words==1 then
        activate(cmd); say(modes[cmd]..(cmd=="live" and " · aktuelle Clientdaten." or (" · Simulation · Seed "..R.sim.seed)))
    elseif cmd=="klima" then
        if arg then probeZone(input:match("^%s*%S+%s+(.+)$"))
        else readLive(GetTime()); describeClimate() end
    elseif cmd=="test" and (#words==3 or #words==4) then
        local m,k,n=timeArgument(arg),kinds[third],levels[words[4] or "leicht"]
        if not m or not k or not n or (not hasLevel(k) and words[4]) then help(); return end
        local selection=R.mode=="test" and R.manual or nil
        manual(m,k,hasLevel(k) and n or nil,selection and selection.thermal,false,selection and selection.place,
            selection and selection.zoneAmbient,selection and selection.humidityOverride)
    elseif (cmd=="zeit" or cmd=="wetter" or cmd=="staerke" or cmd=="temperatur" or cmd=="feuchte") and #words==2 then
        local m,k,n,_,_,thermal,place,base,humidity=currentSelection()
        if cmd=="zeit" then m=timeArgument(arg)
        elseif cmd=="wetter" then k=kinds[arg]; n=hasLevel(k) and (n or 1) or nil
        elseif cmd=="feuchte" then
            if arg=="auto" then humidity=nil
            else
                local percent=tonumber(arg:match("^(%d+)%%?$"))
                if not percent or percent>100 then say("Luftfeuchte · eine ganze Prozentzahl von 0 bis 100 oder auto."); return end
                humidity=percent/100
            end
        elseif cmd=="temperatur" then
            if arg=="kalt" then thermal="cold"
            elseif arg=="mild" then thermal="mild"
            elseif arg=="auto" or arg=="automatisch" then thermal=nil
            else help(); return end
        else
            if not hasLevel(k) then say(label(k).." hat keine Wetterstärke."); return end
            n=levels[arg]
        end
        if not m or not k or (hasLevel(k) and not n) then help(); return end
        manual(m,k,n,thermal,cmd=="temperatur" or cmd=="feuchte",cmd~="temperatur" and place or nil,base,humidity)
    elseif (cmd=="effekt" or cmd=="optionen") and #words==1 then
        requestOptions()
        if R.combat or (InCombatLockdown and InCombatLockdown()) then say("Die Optionen öffnen sich nach dem Kampf.") end
    elseif cmd=="symbol" and #words==2 and (arg=="an" or arg=="aus") then
        db.minimapIcon=arg=="an"
        A.updateMinimapButton(db,requestOptions)
        refresh()
    elseif cmd=="effekt" and #words==2 and (effectLevels[arg] or levels[arg]) then
        chooseEffect(effectLevels[arg] or levels[arg])
    elseif (cmd=="aus" or cmd=="an") and #words==1 then
        db.enabled=cmd=="an"; refresh(); say("Skycoat "..cmd..".")
    elseif cmd=="modul" and #words==3 and R.edges[arg] and (third=="an" or third=="aus") then
        db[arg]=third=="an"
        if arg=="next" then db.nextbar=db.next end
        refresh(); say(arg.." "..third..".")
    elseif cmd=="wischen" and (#words==1 or (#words==2 and (arg=="an" or arg=="aus"))) then
        if arg then
            db.wischen=arg=="an"; clearBrush(); refresh()
        end
        say("Wischen "..(db.wischen and "an · mit freiem Mauszeiger über die Ablagerung streichen." or "aus."))
        if db.wischen and type(GetCursorPosition)~="function" then say("Cursorposition derzeit nicht verfügbar.") end
    elseif cmd=="bewegung" and #words==2 and (arg=="weniger" or arg=="normal") then
        db.reduced=arg=="weniger"; clearBrush(); refresh(); say("Bewegung "..arg..".")
    elseif cmd=="blitz" and #words==2 and (arg=="an" or arg=="aus") then
        db.blitz=arg=="an"; refresh(); say("Lokaler Gewitterreflex "..arg..".")
    elseif cmd=="seed" and #words==2 then
        local n=tonumber(arg)
        if arg=="zufall" then db.seedRandom=true
        elseif arg=="fest" then db.seedRandom=false
        elseif n and A.finite(n) and n==math.floor(n) and n>=1 and n<=2147483646 then db.seed=n; db.seedRandom=false
        else say("Seed · ganze Zahl zwischen 1 und 2147483646, fest oder zufall."); return end
        if R.mode~="live" then activate(R.mode) end
        say(db.seedRandom and "Neuer Seed bei jedem Demostart." or ("Fester Seed "..db.seed.."."))
    elseif cmd=="messen" and (not arg or (levels[arg] and #words==2)) then
        readLive(GetTime())
        if arg then
            if R.mode~="live" then say("Für eine Wetterreferenz zuerst /skycoat live wählen."); return end
            if not A.measure(db.calibration,R.live.kind,levels[arg],R.live.raw) then
                say("Messung nicht übernommen. Ein lesbarer Rohwert und eindeutig geordnete Referenzen sind erforderlich."); return
            end
            readLive(GetTime()); refresh()
        end
        measurements()
    elseif cmd=="status" then status()
    else help() end
end


function A.runOptionCommand(input)
    command(input)
    if ready then A.refreshOptions() end
end
SlashCmdList.SKYCOAT=A.runOptionCommand
