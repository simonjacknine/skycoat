-- Only the outer contact geometry is under test. No secure handlers, action
-- assignments, pager, dividers or state drivers run in the offline client.
local function noop() end
local function no() return false end

local function actionBars(sim)
    local file="Modules/ActionBarsOwn.lua"
    local OB={holders={},buttons={},Pin=no,FlyoutDirection=noop,RefreshMouse=noop,UpdateVisibility=noop}
    local env={OB=OB,UIParent=sim.root,ns={},InCombatLockdown=no}
    function env.CreateFrame(_,name,parent)
        local f=sim.frame(parent,1,1)
        if name then sim.globals[name]=f end
        return f
    end
    -- Supply one enabled, unpinned bar at a time. Empty button tables
    -- follow FlareUI's lazy slot path. The source still positions all slots.
    function OB.Settings(_,settings) return settings end
    sim.block(file,"OB.SIZE = 45","-- other action bar addons own the bars",env)
    sim.block(file,"local function NewBar(","function OB.NewPlayer()",env)
    sim.block(file,"function OB.ClampArtScale(","function OB.ArtScale(",env)
    sim.block(file,"function OB.PadFloor(","-- where a flyout opens",env)
    sim.block(file,"function OB.MainArt(","-- dividers: one before",env,"","\nend")
    local make=sim.block(file,'local holder = CreateFrame("Frame", "FlareUI_ActionBar"',
        "-- A bar the game had switched off",env,"return function(def)\n","\nreturn holder end")

    local function capture(def,name,s)
        OB.buttons[def.key]={}
        local holder=make(def)
        OB.Layout(def,s)
        local _,_,stride,pad,count=OB.GridSize(s)
        local k=holder.grid:GetEffectiveScale()/holder:GetEffectiveScale()
        local params={layout="OB.Layout",assumption="Visible unpinned bar with empty slots, no pager or dividers",
            icons=count,rows=s.rows,horizontal=s.horizontal,fill=OB.FillCorner(s),
            padding=pad,stride=stride,iconSize=s.size,frameArt=not s.hideArt,
            slotSide=OB.SIZE*k,slotStep=(OB.SIZE+pad)*k}
        if not s.hideArt then
            -- Widget bounds include the transparent edges of the atlas.
            params.artScale=OB.ClampArtScale(s.artScale)
            local x,y,w,h=holder:GetRect()
            local bx,by,bw,bh=holder.borderArt:GetRect()
            params.borderLeft,params.borderTop=bx*k-x,y+h-(by+bh)*k
            params.borderWidth,params.borderHeight=bw*k,bh*k
            assert(math.abs(params.borderLeft+6*k)<.001 and math.abs(params.borderTop+6*k)<.001)
            assert(math.abs(bw*k-w-10*k)<.001 and math.abs(bh*k-h-11*k)<.001)
        end
        sim.capture(def.key,name,params)
    end
    local corners={"BOTTOMLEFT","BOTTOMRIGHT","TOPLEFT","TOPRIGHT"}
    for i,def in ipairs(OB.BARS) do
        capture(def,"new-player",OB.NEW_LAYOUT[def.key])
        for _,horizontal in ipairs({true,false}) do
            -- All eight holders can have art, partial rows and any fill corner.
            for row=1,4 do
                for icons=1,12 do
                    local direction=horizontal and "h" or "v"
                    capture(def,direction.."-"..row.."x"..icons,{
                        horizontal=horizontal,rows=row,icons=icons,fill=corners[row],
                        hideArt=icons%2==0,padding=2,size=100,artScale=100,
                    })
                end
            end
            local art=i>4
            local n=(i-1)%4+1
            capture(def,horizontal and "horizontal" or "vertical",{
                horizontal=horizontal,rows=n,icons=({12,10,11,7})[n],
                fill=corners[n],hideArt=not art,padding=({-10,2,6,10})[n],
                size=({50,100,130,200})[n],artScale=({70,100,112.5,150})[n],
            })
        end
    end
end

local function experience(sim)
    local file="Modules/XPBar.lua"
    local env=sim.block(file,"local FLARE_INSET","-- each reaction's colour key",{},"",
        "\nreturn {FLARE_INSET=FLARE_INSET,DOUBLE_GAP=DOUBLE_GAP,PIP_OVERHANG=PIP_OVERHANG,PIP_RATIO=PIP_RATIO}")
    local bar=sim.frame(sim.root,1,1,0,0)
    bar.Left,bar.Right,bar.Pip=sim.frame(bar,1,1,0,0),sim.frame(bar,1,1,0,0),sim.frame(bar,1,1,0,0)
    local settings={}
    env.GetDb=function() return settings end
    env.XPB={GetFrame=function() return bar end}
    sim.globals.FlareUI.XPBar=env.XPB
    -- Provide synthetic XP and optional reputation. Only visibility is
    -- needed from FillSection, which otherwise paints status bars and text.
    env.GameRulesUtil={CanShowExperienceBar=function() return true end}
    env.ns={EditPreviewing=no}
    env.TrackXP,env.TracksHonor,env.LayoutBubbles=no,no,noop
    env.WatchedReputation=function() return settings.reputation end
    env.Read={xp=function() return {kind="xp"} end,rep=function() return {kind="rep"} end}
    env.FillSection=function(section,info) section:SetShown(info~=nil) end
    sim.block(file,"function XPB.Style()","-- The reward XP of the quests",env)
    env.PickSections=sim.block(file,"local function PickSections()","-- XP per hour this session",env,
        "","\nreturn PickSections")
    local update=sim.block(file,"local function UpdateFlare(target)","local function LayoutFlare(target)",env,
        "","\nreturn UpdateFlare")
    local function capture(style,w,h,rep)
        settings.style,settings.width,settings.height,settings.reputation=style,w,h,rep
        update(bar)
        assert(bar.Right:IsShown()==(rep and style~="single"))
        local name=style.."-"..w.."x"..h..(rep and "" or "-xp-only")
        sim.capture("xp",name,{layout="UpdateFlare",assumption="Synthetic XP with optional reputation",
            style=style,width=w,height=h,reputation=rep})
    end
    for _,style in ipairs({"single","split","double"}) do
        for w=200,1200 do capture(style,w,14,true) end
        for h=6,30 do
            if h~=14 then capture(style,560,h,true) end
        end
        if style~="single" then capture(style,560,14,false) end
    end
end

return function(sim)
    actionBars(sim)
    experience(sim)
end
