-- Replay the pinned layouts through the running adapter, independently of
-- the quest tracker. Keep this pass separate from the measurement export.
local matrix=dofile("tests/helpers/weather_visibility.lua")
local file="Modules/ActionBarsOwn.lua"
local variants={"new-player","h-1x1","h-1x12","v-1x12","h-2x11","v-3x10","horizontal","vertical"}

local function makeCaps(sim,env,store)
    local ob=env.OB
    ob.built,ob.swapped=true,true
    function ob.Store() return store end
    env.L={}
    function env.UnitFactionGroup() return "Alliance" end
    sim.block(file,"function OB.Active()","-- 2. SETTINGS",env)
    sim.block(file,"function OB.Settings(","-- the point of a rect",env)
    sim.block(file,"OB.CAPS = {","function OB.ReadCap(",env)
    local make=sim.block(file,"OB.CAP_ART = 7948326","-- 9. EDIT MODE",env,"","\nreturn MakeCap")
    for _,def in ipairs(ob.CAPS) do
        store[def.key]={}
        for field,value in pairs(ob.NEW_LAYOUT[def.key]) do store[def.key][field]=value end
        local texture=make(def).Texture
        -- Mirror WoW's four-argument setter and eight-value getter.
        function texture:GetTextureFileID() return ob.CAP_ART end
        function texture:SetTexCoord(l,r,t,b) self.uv={l,t,l,b,r,t,r,b} end
        function texture:GetTexCoord() return unpack(self.uv) end
    end
    ob.LayoutCaps()
end

return function(sim)
    local oldHook=hooksecurefunc
    function hooksecurefunc(obj,k,fn)
        local original=obj[k]
        obj[k]=function(...) original(...); fn(...) end
    end
    local C,driver=sim.client,sim.core.profileRenderer
    local layouts,xpCases,store={},{},{}
    local function snow()
        C.command("test night snow heavy")
        C.command("temperature cold")
        C.run(10,20)
    end
    for _,id in ipairs(variants) do layouts[id]={} end
    for _,style in ipairs({"single","split","double"}) do
        for _,size in ipairs({"200x14","560x6","560x14","560x30","1200x14"}) do
            xpCases[style.."-"..size]=true
        end
        if style~="single" then xpCases[style.."-560x14-xp-only"]=true end
    end
    -- Retain the same OB table and frame factory as the geometry replay.
    -- Each bar sample builds a fresh holder, whereas XP resizes one frame.
    local env,ob
    local function block(path,start,stop,scope,...)
        if path==file then env,ob=scope,scope.OB end
        return sim.block(path,start,stop,scope,...)
    end
    local expected={xp="full",actioncapleft="rim",actioncapright="rim"}
    local function key(n) return n==1 and "actionbar" or "actionbar"..n end
    local function ledges(cover)
        local n=0
        for _,row in ipairs(cover.single) do if not row.slotHidden then n=n+1 end end
        return n
    end
    local function mount(id)
        for n=1,8 do
            local name="FlareUI_ActionBar"..n
            local holder=assert(layouts[id][n],name.."/"..id)
            -- Test each free-standing contour separately before stacking
            -- the actual holders. Default layouts purposely overlap.
            holder:ClearAllPoints()
            holder:SetPoint("BOTTOMLEFT",sim.root,"BOTTOMLEFT",0,n*800)
            ob.holders["bar"..n]=holder
            store["bar"..n]=holder.layoutSettings
            sim.globals[name],sim.globals[name.."Grid"]=holder,holder.grid
            expected[key(n)]="full"
            if sim.adapter.running then SkycoatWeatherProfiles.Invalidate(key(n)) end
        end
    end
    local function bound(k,id,host,anchor)
        local label=k.."/"..id
        assert(driver:boundIntegration(k)=="FlareUI",label.." lost its owner")
        local layout=assert(driver:boundLayout(k),label.." did not bind")
        assert(driver:matchesAnchor(k,layout,host,anchor or host),label.." stale anchor")
        local frame=sim.playback(k).frame
        assert(math.abs(frame:GetWidth()-host:GetWidth())<.01 and
            math.abs(frame:GetHeight()-host:GetHeight())<.01,label.." mismatched frame extent")
        local fade=anchor and anchor.box==host and anchor:GetParent() or host
        fade:SetAlpha(.38)
        assert(math.abs(frame:GetEffectiveAlpha()-.38)<.001,label.." did not inherit opacity")
        fade:SetAlpha(1)
        assert(matrix.visible(sim.core,k,"snow"),label.." missing visible snow")
    end
    local function noop() end
    local data={PlaceClicks=noop,PlaceHandles=noop}
    local bar=sim.frame(sim.root,900,32,8,7)
    local menu={}
    for i=1,10 do
        local cell=sim.frame(bar,24,32)
        cell.item,cell.width,cell.used,cell.unit="micro",24,true,{}
        menu[i]=cell
    end
    bar.sides={left=menu,center={},right={}}
    FlareUI.DataBar,FlareUI_DataBar=data,bar
    function data:GetFrame() return bar end
    data.cells=menu
    sim.block("Modules/DataBar.lua","local function Put(cell, x)","local function Listens(",
        {DB=data,bar=bar,math_max=math.max,math_min=math.min,GetDb=function() return {} end,C={PAD=6}})
    data.Place()
    local function capture(sample,id,p)
        if sample~="xp" then
            local n=tonumber(sample:sub(4))
            if layouts[id] then layouts[id][n]=sim.globals["FlareUI_ActionBar"..n] end
            return
        end
        if not xpCases[id] then return end
        xpCases[id]=nil
        p.enabled=true
        FlareUI.db.profile.actionbars.xpbar=p
        if not sim.adapter.running then
            mount("new-player")
            makeCaps(sim,env,store)
            FlareUI.OwnBars=ob
            FlareUI.XPBar.initialized=true
            FlareUI_XPBar=FlareUI.XPBar:GetFrame()
            sim.block("Modules/XPBar.lua","function XPB:ShouldLoad()","-- Bar Texture and Border",
                {ns=FlareUI,XPB=FlareUI.XPBar})
            assert(not FlareUI_QuestTrackerAPI and not FlareUI.ObjectiveTracker)
            C.event("PLAYER_ENTERING_WORLD",false,false)
            assert(sim.adapter.running,sim.adapter.failure or C.messages[#C.messages])
            snow()
        end
        SkycoatWeatherProfiles.Invalidate("xp")
        C.run(.35,20)
        bound("xp",id,FlareUI_XPBar)
        local covers=driver:boundPlayback("xp").snowCovers
        assert(#covers==4,id.." independent XP draws")
        for _,cover in ipairs(covers) do
            assert(#cover.single==(p.style=="split" and p.reputation and 2 or 1),id.." missing XP segment")
        end
    end
    C.command("module tracker off")
    C.command("module actionbar on")
    C.command("module xp on")
    FlareUI.db={profile={actionbars={enabled=true}}}
    dofile("dev/flareui/bars.lua")(setmetatable({block=block,capture=capture},{__index=sim}))
    assert(not next(xpCases),"missing XP sample "..tostring(next(xpCases)))
    for _,id in ipairs(variants) do
        mount(id)
        C.run(.35,20)
        for n=1,8 do
            local holder=ob.Holder("bar"..n)
            local grid=holder.grid
            local k=key(n)
            bound(k,id,grid.box,grid)
            local view=driver:boundPlayback(k)
            if holder.borderArt:IsShown() then
                local cap=view.classes.snow[1]
                local edge=cap.texture
                local vertical=holder.layoutSettings.horizontal==false
                if not vertical and grid:GetWidth()<562 then
                    assert(cap.cropped and edge.w==grid:GetWidth(),k.." compact frame squeezed a full cap")
                    if grid:GetWidth()==45 then
                        assert(view.classes.rain[1].texture.w==51,k.." missing narrow head")
                    end
                else
                    assert(edge.x<=-5.99 and edge.w>=grid:GetWidth()+9.99,k.." missed frame art")
                end
                assert(driver:boundLayout(k)=="UI-HUD-ActionBar-Frame-"..(vertical and "Vertical" or "Horizontal"),
                    k.." used a bare grid over frame art")
                if not vertical then
                    local bare=sim.core.profileForLayout(k,"Blizzard-ActionBar-Horizontal")
                    assert(view.profile.snowCoverSalt==bare.snowCoverSalt,k.." shared another bar's cover salt")
                    for _,layer in ipairs(view.profile.layers) do
                        if layer.snowCover then
                            assert(layer.height==18 and math.abs(layer.y-2.5)<.01,k.." squashed exposed shelf")
                        end
                    end
                end
            elseif id=="h-2x11" then
                assert(#view.snowCovers==4,id.." independent draws")
                for _,cover in ipairs(view.snowCovers) do assert(ledges(cover)==2,id.." missing ledge") end
            end
        end
    end
    -- A bare strip of mostly empty slots just above the framed main bar.
    -- Sheltering the top must not remove visible button interiors.
    do
        mount("h-1x12")
        local lower,upper=ob.Holder("bar1"),ob.Holder("bar2")
        lower.layoutSettings.hideArt=false
        lower.borderArt:Show()
        upper:ClearAllPoints()
        upper:SetPoint("BOTTOMLEFT",lower,"TOPLEFT",0,6)
        upper.layoutSettings.alwaysShow=true
        local buttons=ob.buttons.bar2
        for i=1,12 do
            local b=sim.frame(upper.grid,45,45,(i-1)*47,0)
            b.icon=b:CreateTexture()
            function b.icon:GetTexture() return self.iconFile end
            buttons[i]=b
        end
        buttons[12].icon.iconFile=123
        C.run(.35,20)
        local function checkFaces(key,width)
            local view=sim.playback(key)
            local faceCount=0
            for _,layer in ipairs(view.profile.immersive) do
                assert(layer.width==562 and layer.x==0,key.." lost the full interior")
                if layer.class=="snow" then faceCount=faceCount+1 end
            end
            assert(faceCount==1,key.." missing interior snow")
            if not width then
                assert(#view.profile.layers==0,"sheltered row still has an exposed edge")
                return
            end
            for _,cover in ipairs(view.snowCovers) do
                assert(#cover.single==1 and cover.single[1].texture.w==width,"split the visible ledge")
            end
        end
        checkFaces("actionbar")
        checkFaces("actionbar2",562)
        buttons[12].icon.iconFile=nil
        buttons[2].icon.iconFile=456
        C.event("ACTIONBAR_SLOT_CHANGED",12)
        C.run(.35,20)
        checkFaces("actionbar2",562)
        -- A hidden icon can keep its old file, and a restricted one may
        -- refuse reads. Neither should paint a stale face or drop the bar.
        buttons[12].icon.iconFile=123
        buttons[12].icon:Hide()
        buttons[3].icon.GetTexture=function() error("restricted") end
        C.event("ACTIONBAR_PAGE_CHANGED")
        C.run(.35,20)
        checkFaces("actionbar2",562)
        -- Native projection of the two empty runs beside one socket.
        upper.layoutSettings.alwaysShow=false
        C.event("ACTIONBAR_HIDEGRID")
        C.run(.35,20)
        local only=sim.playback("actionbar2")
        assert(only.slotLayout.bits==2)
        assert(#only.profile.immersive>0,"lost the occupied button face")
        for _,layer in ipairs(only.profile.immersive) do
            assert(layer.width==45 and layer.x==47,"painted a hidden slot")
        end
        for _,cover in ipairs(only.snowCovers) do
            assert(ledges(cover)==1 and cover.single[1].texture.w==45 and cover.single[1].cropped)
        end
        local lowerView=sim.playback("actionbar")
        assert(lowerView.slotLayout.bits==4093)
        for _,cover in ipairs(lowerView.snowCovers) do assert(ledges(cover)==2) end
        -- Replay FlareUI's own frame switch without changing the icon mask.
        upper.layoutSettings.hideArt=false
        ob.MainArt(upper,upper.layoutSettings,1)
        C.run(.35,20)
        checkFaces("actionbar2",572)
        checkFaces("actionbar")
        upper.layoutSettings.alwaysShow=true
        ob.MainArt(upper,upper.layoutSettings,1)
        C.run(.35,20)
        checkFaces("actionbar2",572)
        upper.layoutSettings.alwaysShow=false
        upper.layoutSettings.hideArt=true
        ob.MainArt(upper,upper.layoutSettings,1)
        C.run(.35,20)
        assert(sim.playback("actionbar2").slotLayout.bits==2,"bare button mask not restored")
        assert(sim.playback("actionbar").slotLayout.bits==4093,"covered ledge did not reopen")
        upper.layoutSettings.alwaysShow=true
        ob.buttons.bar2={}
        lower.layoutSettings.hideArt=true
        lower.borderArt:Hide()
        C.event("ACTIONBAR_SHOWGRID")
        C.run(.35,20)
        checkFaces("actionbar")
        checkFaces("actionbar2",562)
        upper:ClearAllPoints()
        upper:SetPoint("BOTTOMLEFT",lower,"TOPLEFT",0,30)
        C.run(.35,20)
        local view=sim.playback("actionbar")
        assert(#view.snowCovers==4,"moving neighbour did not uncover lower bar")
    end
    -- Expose a short second row from both ends of a bare grid.
    for _,corner in ipairs({"BOTTOMLEFT","BOTTOMRIGHT"}) do
        mount("h-2x11")
        local holder=ob.Holder("bar1")
        holder.layoutSettings.hideArt=true
        holder.layoutSettings.fill=corner
        holder.borderArt:Hide()
        C.run(.35,20)
        local covers=driver:boundPlayback("actionbar").snowCovers
        assert(#covers==4,corner.." independent draws")
        for _,cover in ipairs(covers) do assert(ledges(cover)==2,corner.." missing ledge") end
    end
    for _,side in ipairs({"left","center","right"}) do
        bar.sides={left={},center={},right={}}
        bar.sides[side]=menu
        data.Place()
        SkycoatWeatherProfiles.Invalidate("actionmenu")
        C.run(.35,20)
        bound("actionmenu",side,menu[1])
        local row=driver:boundPlayback("actionmenu").classes.snow[1]
        assert(math.abs(row.texture.w-240)<.01,"misplaced micro menu contact")
    end
    -- A layout pass can run while Visibility has faded the Data Bar to
    -- zero. Waking it need not change a text width or call Place again.
    bar:SetAlpha(0)
    data.Place()
    C.run(.35,20)
    assert(not driver:isBound("actionmenu"),"transparent Data Bar kept its menu")
    bar:SetAlpha(1)
    C.run(.35,20)
    bound("actionmenu","fade recovery",menu[1])
    expected.actionmenu="utility"
    for _,art in ipairs({"alliance","horde","none"}) do
        mount(art=="alliance" and "new-player" or "vertical")
        store.capLeft.art,store.capRight.art=art,art
        ob.LayoutCaps()
        for _,k in ipairs({"actioncapleft","actioncapright"}) do SkycoatWeatherProfiles.Invalidate(k) end
        if art=="horde" then snow() end
        C.run(.35,20)
        for _,side in ipairs({"Left","Right"}) do
            local k="actioncap"..side:lower()
            if art=="none" then
                assert(not driver:isBound(k) and driver:visibleRegionCount(k)==0,k.." still visible without artwork")
            else
                local cap=ob.Cap("cap"..side)
                bound(k,art,cap,cap.Texture)
                local name=(art=="horde" and "Wyvern" or "")..side.."S02"
                local found=false
                for _,row in ipairs(driver:boundPlayback(k).classes.snow) do
                    local path=row.texture.sourcePath
                    if row.shown and path and path:find("ActionBar[\\/]"..name) then found=true end
                end
                assert(found,k.." missing "..name.." artwork")
            end
        end
        if art~="none" then matrix.check(C,sim.core,expected) end
    end
    SlashCmdList.SKYCOATFLARE("stop")
    C.run(.35,20)
    for k in pairs(expected) do assert(not driver:boundIntegration(k),k.." still owned after stop") end
    hooksecurefunc=oldHook
end
