-- Replay the pinned chat skin and minimap placements in a fresh client.
-- Do not append the verification samples to the measurement report.
local weather=dofile("tests/helpers/weather_visibility.lua")
local mapWeather={minimap="full",minimapHeader="rim",minimapTracking="snow ice rain",
    minimapCalendar="snow ice rain"}
local native={
    minimap={"UI-HUD-Minimap-Frame"},
    minimapHeader={"ui-hud-minimap-header-button"},
    minimapTracking={"ui-hud-minimap-tracking-button"},
    minimapCalendar={"ui-hud-minimap-calendar-button"},
    chat={"Blizzard-Chat-Docked","Blizzard-Chat-Docked-Top"},
    typing={"Blizzard-Chat-Docked-Typing","Blizzard-Chat-Docked-Typing-Top"},
}

return function(sim)
    local C,A=sim.client,sim.core
    local driver=A.profileRenderer
    local db={chat={enabled=true},minimap={enabled=true},objectivetracker={enabled=false}}
    FlareUI.db={profile=db}
    FlareUI.Chat={}
    C.command("module tracker off")
    C.command("module chat on")
    C.command("module minimap on")
    local function start()
        assert(not FlareUI_QuestTrackerAPI and not FlareUI.ObjectiveTracker)
        -- Each new map shape uses a fresh host module. Simulate the
        -- registration at reload after the preceding teardown check.
        if sim.adapter.unregister then C.event("PLAYER_ENTERING_WORLD",false,false)
        else sim.adapter.install() end
        assert(sim.adapter.running,sim.adapter.failure or C.messages[#C.messages])
    end
    local function stop()
        SlashCmdList.SKYCOATFLARE("stop")
        C.run(.4,20)
        for key in pairs(mapWeather) do assert(not driver:boundIntegration(key),key.." still owned") end
        assert(not driver:boundIntegration("chat"),"chat still owned")
    end
    local function refresh(key)
        SkycoatWeatherProfiles.Invalidate(key)
        C.run(.45,20)
    end
    local function expect(id,key,shown,typing)
        local label=id.."/"..key
        if not shown then
            assert(not driver:isBound(key) and driver:visibleRegionCount(key)==0,label.." left stale weather")
            return
        end
        assert(driver:boundIntegration(key)=="FlareUI",label.." lost its owner")
        local view=sim.playback(key)
        -- Compare the union of native contacts, including the static typing
        -- profile. A small control must not inherit the entire rim palette.
        local wanted={}
        for _,layout in ipairs(typing and native.typing or native[key]) do
            local profile=assert(A.profileForLayout(key,layout),layout)
            for _,row in ipairs(profile.layers) do wanted[row.class]=true end
        end
        for class in pairs(wanted) do
            assert(view.classes[class] and view.classes[class][1],label.." missing "..class)
        end
        for class in pairs(view.classes) do assert(wanted[class],label.." unexpected "..class) end
    end
    local function edges(id,profile,top,left,right)
        local expected=left and 2 or 1
        local count=0
        for _,row in ipairs(profile.layers) do
            if row.class=="snowslide" then
                -- Grid side books start 6.6 units from the top of a 53-unit
                -- tile, 16% of its width away from the contact.
                local west=row.x<profile.width/2
                local edge=assert(west and left or right)
                assert(row.width>=5 and row.height<=53,id.." distorted slide")
                assert(math.abs(row.x+row.width*(west and .84 or .16)-edge)<.1,
                    id.." loose slide at the wrong edge")
                assert(math.abs(row.y-6.6*row.height/53+top)<.1,id.." loose slide at the wrong height")
                count=count+1
            elseif row.class=="snowfall" or row.class=="snowdrift" or row.class=="rain" or row.class=="storm" then
                assert(row.width>row.height,id.." vertical "..row.class)
            end
        end
        assert(count==expected,id.." slide count "..count)
    end
    local function verifySnow(id,key)
        C.command("test night snow heavy")
        C.command("temperature cold")
        C.run(10,20)
        assert(weather.visible(A,key,"snowslide"),id.." missing moving corner clumps")
        assert(weather.visible(A,key,"snowfall"),id.." lost upper flakes")
    end

    local chats,shapes,checked={}, {}, {}
    local originalHook=hooksecurefunc
    local function noop() end
    local env={Chat=FlareUI.Chat,HEADER_HEIGHT=24,
        ns={ObjectiveTracker={Build={ArtReach=function() return 0 end,PlaceStrip=noop,HideStrip=noop},
            C={ART_KNOB_IN=0,ART_TITLE_LEFT=0,ART_TITLE_RIGHT=0}}},
        CreateFrame=function(_,_,parent) return sim.frame(parent) end}
    sim.block("Modules/Chat.lua","function Chat.NoFrame(db)","-- Details! in a chat tab",env)
    local function chat(id,p)
        local skin=ChatFrame1.FlareUI_Skin
        local edit=sim.frame(ChatFrame1,200,20,0,0)
        edit.chatFrame,edit.objectType=ChatFrame1,"EditBox"
        function edit:HasFocus() return self.focused end
        edit:Hide()
        ChatFrame1.editBox,ChatFrame1EditBox=edit,edit
        if not sim.adapter.running then start() end
        refresh("chat")
        expect(id,"chat",true)
        edges(id,sim.playback("chat").profile,p.separatorTop+p.separatorHeight/2,nil,
            p.separatorLeft+p.separatorWidth)
        if id=="main-400x160-s100" then
            -- FlareUI hides the ordinary separator and paints an independent
            -- band. Read that band's geometry instead of the hidden texture.
            for _,style in ipairs({"flareui","custom"}) do
                db.chat.frameStyle=style
                FlareUI.Chat.ApplyFrameStyleArt(skin,db.chat)
                assert(skin.Separator:IsShown()==(style=="custom"))
                refresh("chat")
                expect(id.."/"..style,"chat",true)
                verifySnow(id.."/"..style,"chat")
                weather.check(C,A,{chat="full"})
            end
            edit.focused=true
            edit:Show()
            refresh("chat")
            expect(id,"chat",true,true)
            -- Hidden focus answers go through the same active-box fallback
            -- as the pinned host, even for an always-visible idle editor.
            local hidden,active={},nil
            sim.block("Modules/Chat.lua","function Chat.BoxFocused(box)","-- Is any chat window being typed in?",
                {Chat=FlareUI.Chat,canaccessvalue=function(value) return value~=hidden end,
                ChatFrameUtil={GetActiveWindow=function() return active end}})
            edit.focused=hidden
            refresh("chat")
            expect(id.."/idle","chat",true)
            active=edit
            refresh("chat")
            expect(id.."/active","chat",true,true)
            edit:Hide()
            local other=sim.frame(sim.root,400,160,100,100)
            GeneralDockManager={primary=ChatFrame1}
            FCFDock_GetSelectedWindow=function(dock) assert(dock==GeneralDockManager); return other end
            refresh("chat")
            expect(id.."/inactive-tab","chat",false)
            -- The native dock also exposes its selection directly when
            -- the FrameXML helper isn't available.
            FCFDock_GetSelectedWindow=false
            GeneralDockManager.selected=other
            refresh("chat")
            expect(id.."/inactive-dock","chat",false)
            GeneralDockManager.selected=ChatFrame1
            refresh("chat")
            expect(id.."/active-dock","chat",true)
            GeneralDockManager,FCFDock_GetSelectedWindow=nil,nil
            skin:SetAlpha(0)
            refresh("chat")
            expect(id,"chat",false)
            skin:SetAlpha(1)
            refresh("chat")
            expect(id,"chat",true)
            assert(weather.visible(A,"chat","fog"),id.." lost weather after fade")
            C.command("temperature auto")
            C.command("live")
            checked.chat=true
        end
        chats[id]=true
    end

    local function checkMap(id,square,p)
        local view=sim.playback("minimap")
        if not square then
            local ring=p.rotation and MinimapCompassTextureUnderlay or MinimapCompassTexture
            assert(driver:matchesAnchor("minimap","UI-HUD-Minimap-Frame",
                MinimapCluster.MinimapContainer,ring),id.." lost the stationary ring")
            return
        end
        local profile=view.profile
        local border=FlareUI.Minimap.SquareBorder()
        local top=border.none and border.crop or border.line or -3.5
        local left=border.none and border.crop or border.line or -1.5
        local right=profile.width-(border.none and border.crop or border.line or 2.5)
        if border.none then
            local side=math.min(profile.width,profile.height)-2*border.crop
            left,right,top=(profile.width-side)/2,(profile.width+side)/2,(profile.height-side)/2
        end
        edges(id,profile,top,left,right)
        -- Measure the terrain independently of its ornamental frame. The
        -- framed title pushes it down, and border styles differ in width.
        local frame=FlareUI.Minimap.Frame
        local x,y=Minimap:GetLeft()-frame:GetLeft(),frame:GetTop()-Minimap:GetTop()
        local size=Minimap:GetWidth()
        local function near(a,b) return math.abs(a-b)<.01 end
        local inside={meltwater=true,snowfall=true}
        local contacts={ice={top=true,bottom=true,left=true,right=true},
            snow={top=true,bottom=true,left=true,right=true}}
        for _,layer in ipairs(profile.immersive) do
            assert(layer.minEffect==3,id.." interior below Immersive")
            local w,h=layer.width,layer.height
            local l,t=layer.x,-layer.y
            if layer.class=="snowfall" then
                assert(near(l,x) and near(t,y) and near(w,size) and near(h,size),
                    id.." flakes do not cover the terrain")
                inside.snowfall=nil
            else
                assert(l>=x-.01 and t>=y-.01 and l+w<=x+size+.01 and t+h<=y+size+.01,
                    id.." interior extends beyond terrain")
                assert(math.min(w,h)<=size/4,id.." material or stream covers map centre")
                local missing=contacts[layer.class]
                if missing then
                    if layer.class=="ice" then assert(layer.glass,id.." lost glass frost") end
                    if near(h,size) and near(l,x) then missing.left=nil end
                    if near(h,size) and near(l+w,x+size) then missing.right=nil end
                    if near(w,size) and near(t,y) and not layer.mirrorY then missing.top=nil end
                    if near(w,size) and near(t+h,y+size) and layer.mirrorY then missing.bottom=nil end
                else
                    assert(layer.class=="meltwater" and h<=25 and near(t,y),id.." misplaced map stream")
                    inside[layer.class]=nil
                end
            end
        end
        for class,missing in pairs(contacts) do
            assert(not next(missing),id.." missing "..class.." on "..tostring(next(missing)))
        end
        assert(not next(inside),id.." missing immersive contact "..tostring(next(inside)))
    end
    local function capture(key,id,p)
        if key=="chat" then return chat(id,p) end
        assert(key=="minimap")
        local square=FlareUI.Minimap.IsSquare()
        local style=square and "square" or "round"
        -- Test every switch combination on bronze, every border at its
        -- default size and extremes, and both compass modes and title sides.
        if square then
            if not (id:match("^square%-bronze%-s100%-m100")
                or id:match("%-s100%-m100$") or id:match("%-s50%-m70$") or id:match("%-s200%-m160$")) then return end
        elseif not (id:match("%-s50$") or id:match("%-s200$") or id:match("%-drawer$")) then return end
        db.minimap.style,db.minimap.scale,db.minimap.side=style,p.scalePercent,p.mapSizePercent
        db.minimap.squareHeader,db.minimap.squareBorder,db.minimap.hideTop=p.squareHeader,p.squareBorder,p.hideTop
        if not shapes[style] then
            stop()
            if not square and not originalHook then
                function hooksecurefunc(obj,k,fn)
                    local old=obj[k]
                    obj[k]=function(...) old(...); fn(...) end
                end
                -- Texture regions use the method fallback for visibility.
                function MinimapCompassTextureUnderlay:HasScript() return false end
            end
            start()
            shapes[style]=true
        end
        refresh("minimap")
        expect(id,"minimap",true)
        checkMap(id,square,p)
        expect(id,"minimapHeader",p.headerWidth)
        expect(id,"minimapTracking",p.trackingWidth)
        expect(id,"minimapCalendar",p.calendarWidth)
        expect(id,"minimapAddons",false)
        if id=="round-fixed-top-drawer" then
            -- Switch compass modes without a manual refresh. The pointer
            -- rotates independently of the stationary weather contact.
            MinimapCompassTexture:SetAtlas("UI-HUD-Minimap-Frame-Pointer")
            C.run(.45,20)
            expect(id.."/pointer-only","minimap",false)
            MinimapCompassTextureUnderlay:SetShown(true)
            C.run(.45,20)
            checkMap(id,false,{rotation=true})
            MinimapCompassTextureUnderlay:SetAlpha(0)
            C.run(.45,20)
            expect(id.."/hidden-ring","minimap",false)
            MinimapCompassTextureUnderlay:SetAlpha(1)
            C.run(.45,20)
            checkMap(id,false,{rotation=true})
            MinimapCompassTexture:SetAtlas("UI-HUD-Minimap-Frame")
            MinimapCompassTextureUnderlay:SetShown(false)
            C.run(.45,20)
            checkMap(id,false,p)
        end
        if id=="square-bronze-s100-m100" then
            local bag,options={initialized=true},{}
            sim.block("Modules/MinimapBag.lua","function Bag.Style()","-- Drawer Button Scale:",
                {Bag=bag,GetDb=function() return options end})
            FlareUI.MinimapBag=bag
            refresh("minimap")
            expect(id.."/sundial","minimapAddons",false)
            options.drawerStyle="blizzard"
            refresh("minimap")
            expect(id.."/button-before-load","minimapAddons",false)
            options.drawerStyle="disabled"
            AddonCompartmentFrame=sim.frame(MinimapCluster,23,22,10,10)
            refresh("minimap")
            expect(id.."/native-compartment","minimapAddons",false)
            FlareUI.MinimapBag,AddonCompartmentFrame=nil,nil
            refresh("minimap")
            expect(id.."/sundial-off","minimapAddons",false)
        end
        if id=="square-bronze-s100-m100-drawer" or id=="round-rotating-bottom-drawer" then
            if square then verifySnow(id,"minimap") end
            weather.check(C,A,mapWeather)
            C.command("temperature auto")
            C.command("live")
            checked[style]=true
        end
    end
    dofile("dev/flareui/map_chat.lua")(setmetatable({capture=capture},{__index=sim}))
    assert(checked.chat and checked.square and checked.round,"missing weather replay")
    assert(chats["main-400x160-s80"] and chats["main-640x160-s100"] and chats["main-400x90-s100"])
    stop()
    hooksecurefunc=originalHook
end
