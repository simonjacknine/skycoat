-- Run the upstream header, row spacing, quest collapse and list sizing
-- paths with short, single-line synthetic quests and explicit font metrics.
local source="Modules/ObjectiveTracker.lua"
local function noop() end
local function no() return false end
local function wipe(t) for k in pairs(t) do t[k]=nil end end

local function tracker(sim)
    local ns,ot,build=sim.globals.FlareUI,{Pad={}},{PlaceLine=noop}
    ns.ObjectiveTracker=ot
    ns.BronzeIcon={Apply=function(icon) icon.FlareUI_Light=sim.frame(icon) end,Paint=noop}
    local env={ns=ns,OT=ot,Build=build,UIParent=sim.root,math_min=math.min,math_max=math.max,math_floor=math.floor,
        TEXT={quests="Quests"},ColorCode=function() return "" end,InCombatLockdown=no,
        state={fonts={},zoneCounts={},order={},seen={},pass=1},lines={},wipe=wipe,
        titleLines={},timerLines={},timerBars={},questTimers={}}
    function env.CreateFrame(kind,name,parent)
        local f=sim.frame(parent)
        f.objectType=kind
        if name then sim.globals[name]=f end
        return f
    end
    -- Atlas dimensions from docs/art/QuestTracker-PrimaryHeader-C60.
    -- UVs do not affect the measured rectangles. No pixels are sampled.
    env.C_Texture={GetAtlasInfo=function(atlas)
        assert(atlas=="ui-questtracker-primary-objective-header")
        return {file=8268353,width=300,height=40,leftTexCoord=0,rightTexCoord=1,topTexCoord=0,bottomTexCoord=1}
    end}
    local function block(start,stop,suffix,prefix)
        return sim.block(source,start,stop,env,prefix,suffix)
    end
    env.C=block("local C = {","-- Colour Scheme:","return C")
    block("function Build.LayoutHeader(","function Build.HeadingArt(")
    block("Build.GLYPHS = {","-- the sort in use,")
    block("function Build.Header(window)","function Build.StyleHeader(")
    block("function Build.ScrollBar(window)","-- A list longer than its room")
    block("function OT:GetFrame()","-- Visibility Never")
    env._G=sim.globals
    env.geterrorhandler=function() return error end
    block("local function GetDb()","-- The character's own state")
    block("OT.API = { rows = {}, callbacks = {} }","-- 9. RENDER")
    block("function OT.Pad.Parts()","-- The quest's round button")
    block("local function CreateFrames()",[=[-- the lone "+" of Minimize Style]=],"end\nCreateFrames()")
    env.header.title:SetSize(72,16)
    local pt={hints=sim.frame(sim.root)}
    pt.hints.text=sim.frame(pt.hints,160,14)
    ns.PadTracker=pt
    sim.block("Modules/PadTracker.lua","function PT.ShowHints(parts)","function PT.UpdateHints()",{ns=ns,PT=pt})
    return env,block
end

local function list(sim,env,block)
    local quests,character={}, {collapsedQuests={}}
    local objectives={{text="One"},{text="Two"},{text="Three"}}
    env.Char=function() return character end
    env.CollectQuests=function() return quests end
    env.QuestCount=function() return #quests,25 end
    env.C_SuperTrack={GetSuperTrackedQuestID=noop}
    env.C_QuestLog={IsComplete=no,IsFailed=no,GetRequiredMoney=noop,
        GetQuestObjectives=function() return objectives end}
    env.GetLine=function(i)
        if not env.lines[i] then
            env.lines[i]={text={SetAlpha=noop},SetHitRectInsets=noop,Show=noop}
        end
        return env.lines[i]
    end
    env.Build.LineLook=function(_,_,kind) return kind=="title" and 16 or 14 end
    env.TitleColor,env.TitleText,env.TitleRightRoom,env.AddTitleButtons=noop,noop,noop,noop
    env.titleRoom,env.objectiveIndent=0,env.C.INDENT
    env.OT.ListBottom=function() return env.db.anchor=="BOTTOM" end
    env.OT.AnimateLayout=noop
    env.IsCollapsed=block("local function IsCollapsed(questID)","local function SetCollapsed(","return IsCollapsed")
    -- These sections share y, n and lastBottom. Keep them in one Lua scope.
    local render=block("local count, max = QuestCount()\n    Build.LayoutHeader","local function TitleColor(",
        sim.excerpt(source,"local quests = CollectQuests(db)\n            local focused","-- forget the quests this render")
        ..sim.excerpt(source,"local contentHeight = math_max(1, -lastBottom)","-- a saved corner without edgeJudged")
        .."end","return function(self,db,questGap,minimized)\n")
    return function(db,count,collapsed,minimized)
        wipe(quests)
        for i=1,count do
            quests[i]={questID=i,ftHeader="Area",title="Test"}
            character.collapsedQuests[i]=collapsed
        end
        env.db=db
        env.state.pass=env.state.pass+1
        render(env.OT,db,db.questGap or env.C.QUEST_GAP,minimized)
    end
end

-- Exercise the same automatic startup, API notification and layout resolver
-- used on a live install. Only the game regions and quest inputs are mocked.
local function weather(sim,env)
    local effects="snow ice icefringe snowfall rain sand sandstorm wind fog"
    dofile("tests/helpers/weather_visibility.lua").check(sim.client,sim.core,{tracker=effects})
    SlashCmdList.SKYCOATFLARE("stop")
    assert(not next(env.OT.API.callbacks))
    return effects
end

return function(sim)
    local env,block=tracker(sim)
    local render=list(sim,env,block)
    local pt=env.ns.PadTracker
    local driver=sim.core.profileRenderer
    env.ns.db={profile={}}
    sim.client.event("PLAYER_ENTERING_WORLD",false,false)
    assert(next(env.OT.API.callbacks),"Tracker did not subscribe")
    local function verifyFoot(db,open)
        local rows=driver:boundPlayback("tracker").classes
        if not open or db.frameStyle=="blizzard" then
            assert(#rows.icefringe==1 and not (rows.icicle and rows.icicle[1]),"unexpected foot")
            return
        end
        local y=env.holder:GetBottom()+1.5
        if db.frameStyle=="flareui" then
            local strip=env.header.foot.ftStrip.M
            y=strip:GetBottom()+strip:GetHeight()/2
        end
        assert(#rows.icefringe==2 and #rows.icicle==1,"missing foot")
        local tip=rows.icicle[1].texture
        assert(math.abs(env.header:GetTop()+tip.y-2-y)<.01,"detached tracker icicle")
    end
    local function pair(id,options)
        local db={width=options.width or 260,maxHeight=options.limit or 340,
            frameStyle=options.style or "flareui",anchor=options.bottom and "BOTTOM" or "TOP",
            headerFilter=options.filter~=false,headerSort=options.sort~=false,questGap=options.gap or 9,
            autoAcceptButton=options.accept==true,autoTurnInButton=options.turnIn==true}
        db.enabled,db.borderTexture=true,"FlareUI Frames"
        env.ns.db.profile.objectivetracker=db
        local count=options.count or 5
        sim.gamepad=options.pad==true
        pt.open=sim.gamepad and "list" or nil
        local anchor=db.anchor.."LEFT"
        env.holder:ClearAllPoints()
        env.holder:SetPoint(anchor,sim.root,anchor,120,options.bottom and 20 or -20)
        for _,sample in ipairs({"expanded","collapsed"}) do
            render(db,count,sample=="collapsed")
            if pt.open then pt.ShowHints({}) else pt.hints:Hide() end
            db.questCount,db.objectivesPerQuest=count,3
            db.contentHeight=env.state.contentHeight
            sim.capture(sample,id,db)
            env.OT.API.Notify()
            sim.client.run(.35,20)
            if pt.open then
                assert(not driver:isBound("tracker") and driver:visibleRegionCount("tracker")==0)
            else
                assert(driver:matchesAnchor("tracker","FlareUI-Tracker",env.header,env.header),id)
                assert(driver:boundPlayback("tracker").frame:GetWidth()==db.width-16,id)
                verifyFoot(db,true)
            end
        end
    end
    for _,style in ipairs({"flareui","blizzard","custom"}) do
        for width=180,500 do pair(style.."-"..width,{width=width,style=style}) end
    end
    -- Collapsing quest rows, keeping the title only and showing a lone
    -- plus are independent actions. Replay the host's height and show logic.
    local button=sim.frame(sim.root,env.C.LONE,env.C.LONE,120,20)
    env.miniButton,sim.globals.FlareUI_ObjectiveTrackerButton=button,button
    env.CornerOf=function() return "TOPLEFT" end
    env.OT.Side=function() return "LEFT" end
    env.state.logTracked=5
    block("-- Minimize Style \"button\": minimized, only a lone","    self:UpdateItemButtons()",
        "end","showMode=function(self,db,minimized)\n")
    for _,style in ipairs({"flareui","blizzard","custom"}) do
        for _,w in ipairs({180,260,500}) do
            local db=env.ns.db.profile.objectivetracker
            db.frameStyle,db.width=style,w
            for _,mode in ipairs({"header","button","open"}) do
                local mini=mode~="open"
                db.minimizeStyle=mode
                render(db,5,false,mini)
                env.showMode(env.OT,db,mini)
                env.OT.API.Notify()
                sim.client.run(.35,20)
                local region=mode=="button" and button or env.header
                local layout=mode=="button" and "FlareUI-Plus" or "FlareUI-Tracker"
                assert(driver:matchesAnchor("tracker",layout,region,region),style.."/"..mode)
                sim.playback("tracker")
                verifyFoot(db,not mini)
            end
        end
    end
    for limit=150,1000 do
        pair("cap-"..limit,{count=16,limit=limit})
    end
    for mask=0,15 do
        local function bit(n) return math.floor(mask/n)%2==1 end
        pair("controls-"..mask,{filter=bit(1),sort=bit(2),accept=bit(4),turnIn=bit(8)})
    end
    for gap=2,20 do pair("gap-"..gap,{gap=gap}) end
    pair("pad-above",{bottom=true,pad=true,accept=true,turnIn=true})
    pair("pad-below",{pad=true,accept=true,turnIn=true})
    pair("modern-gap-10",{style="custom",gap=10})
    pair("bottom",{bottom=true})
    return weather(sim,env)
end
