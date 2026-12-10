local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
dofile("tests/action_fixture.lua")(C)
local modules, shells = {}, {}
DaylightUI = {GetModule=function(_, key) return modules[key] end,
    Style={GetShell=function(f) return shells[f] end}}

local function frame(parent,x,y,w,h,kind)
    return C.native(parent,kind or "Frame",x,y,w,h)
end
local function shell(parent,x,y,w,h)
    local s=frame(parent,x,y,w,h)
    local top=frame(s,x,y+h/2-1,w,2,"Texture")
    top.GetVertexColor=function() return 1,1,1,top.paintAlpha or 1 end
    s.border={TOP=top}
    shells[parent]=s
    return s
end
local A=C.load()
local function refresh() C.layout("EDIT_MODE_LAYOUTS_UPDATED") end
local function geometry(key)
    if key=="minimap" or key=="player" then
        assert(A.weatherTargets[key] and not A.runtime.edges[key].active and not A.profileRenderer:isBound(key))
        -- These claims still describe the skin to neighbouring modules.
        local claim=A.runtime.uiSnapshot[key]
        return claim and claim.geometry
    end
    local e=A.runtime.edges[key]
    return e.active and e.geom or nil
end
local function bound(key,anchor)
    local g=assert(geometry(key),key)
    assert(g.provider=="DaylightUI" and g.anchor==anchor and not g.unsafe,key)
    return g
end
local function blocked(g,x,y) return not A.edgeClear(g,x,y,0,1,1,1) end

-- Optional modules may register after Skycoat; the info panel's tracker mover
-- is created as its files load, even if it only repositions Blizzard's tracker.
DaylightUITrackerAnchor=frame(UIParent,10,10,1,1)
refresh()
assert(not next(A.inspectUI()) and geometry("tracker").provider==nil)
local panel={mapArea=frame(UIParent,250,250,198,198), dataArea=frame(UIParent,250,141,198,18)}
panel.panel=frame(UIParent,250,242,216,240)
panel.mapArea.parent=panel.panel
shell(panel.panel,250,242,216,240)
shells[panel.panel].opts={}
local map={cfg={enabled=true},MASK="Interface\\Buttons\\WHITE8X8",ROUND_MASK="media\\mask-map-round.png"}
map.maskSet=map.MASK
Minimap.parent=panel.mapArea
MinimapBackdrop.visible=false
local mapButton=frame(Minimap,350,249,18,18,"Button")
local buttonReads=0
function mapButton:GetRect() buttonReads=buttonReads+1; error("weather measured a docked button") end
modules.InfoPanel={enabled=true,ns={Panel=panel,Minimap=map}}

local hidden=frame(UIParent,0,0,1,1)
hidden.visible=false
local units={frames={},Blizzard={hiddenParent=hidden}}
modules.UnitFrames={enabled=true,ns=units,db={player={enabled=true},target={enabled=true}}}
for i,key in ipairs({"player","target"}) do
    local x=180+(i-1)*420
    local f=frame(UIParent,x,640,180,48,"Button")
    units.frames[key]=f
    f.unitToken=key
    f.ends=i==1 and "right" or nil
    f.endCut=12
    f.tab=frame(f,x-25,673,61,24)
    f.portrait=frame(f,x-86,638,47,51)
    shell(f,x,640,180,48)
    _G["DaylightUIFrame_"..key]=f
end
PlayerFrame.parent=hidden
TargetFrame.parent=hidden
DaylightUI.questsOwnTracker=true
local holder=frame(UIParent,830,325,226,160)
DaylightUIQuestTracker=holder
local view=frame(holder,830,330,190,120,"ScrollFrame")
local content=frame(view,830,330,190,120)
local header=frame(content,830,375,190,30,"Button")
header.rule=frame(header,830,365,190,1,"Texture")
header.label=frame(header,770,376,65,16,"FontString")
local t={built=true,holder=holder,view=view,content=content,box=frame(holder,830,330,206,140),
    frames={["section:quests"]=header}}
shell(t.box,830,330,206,140)
t.box.visible=false
modules.Quests={enabled=true,ns={Tracker=t}}
ObjectiveTrackerFrame.visible=false

DaylightUIBar1=frame(UIParent,450,86,124,40)
local main=DaylightUIBar1
local defs={{key="main"},{key="bar2"}}
local bars={built=true,holders={main=main,bar2=frame(UIParent,408,125,40,25)},
    backs={},buttons={main={}},DEFS=defs}
local parts={}
for i=1,3 do
    local x=main.x+(i-2)*42
    local b=frame(main,x,86,40,40,"CheckButton")
    bars.buttons.main[i]=b
    parts[b]={back=shell(b,x,86,40,40),L={borderStyle="daylight"}}
end
parts[bars.buttons.main[2]].back.alpha=0
local rightButton=bars.buttons.main[3]
parts[rightButton].key=frame(rightButton,492,112,20,12,"FontString")
rightButton.Name=frame(rightButton,492,139,28,12,"FontString")
modules.ActionBars={enabled=true,ns={Bars=bars,Skin={GetParts=function(b) return parts[b] end}}}
MainActionBar.visible=false

C.command("test nacht schnee stark")
refresh()
local square=bound("minimap",shells[panel.panel])
assert(square.uiShape=="rect" and buttonReads==0 and blocked(square,0,-101))
local p=bound("player",shells[units.frames.player])
assert(p.uiShape=="segments" and #p.segments==3 and blocked(p,-24,36))
for _,s in ipairs(p.segments) do assert(s.x1<90 and (s.ny==0 or s.x2<=77)) end
bound("target",shells[units.frames.target])
local unboxed=bound("tracker",header)
assert(unboxed.uiShape=="segments" and #unboxed.segments==2 and unboxed.segments[1].y1==-9.5)
local bare=bound("actionbar",main)
assert(bare.uiShape=="segments" and #bare.segments==6 and blocked(bare,-42,39))
assert(blocked(bare,42,26),"offset keybind on bare buttons")
local publishesKey=false
for _,obj in ipairs(A.inspectUI().actionbar.obstacles) do
    if obj==parts[rightButton].key then publishesKey=true end
end
assert(publishesKey,"offset keybind must protect neighboring modules")
for _,s in ipairs(bare.segments) do
    if s.ny~=0 then assert(s.x1*s.x2>0,"empty middle button") end
end

-- Runtime changes in the painted mask, tracker box and grouped bar panel.
local ring=frame(Minimap,250,250,198,198)
ring.tex=frame(ring,250,250,198,198,"Texture")
ring.north=frame(ring,250,344,12,12,"FontString")
map.maskSet,map.ring=map.ROUND_MASK,ring
t.box.visible=true
bars.backs.main=frame(main,450,99,136,68)
bars.backs.main.shell=shell(bars.backs.main,450,99,136,68)
refresh()
assert(bound("minimap",shells[panel.panel]).uiShape=="rect","round terrain inside boxed panel")
panel.bare=true
refresh()
assert(not geometry("minimap"),"box fading around bare ring")
shells[panel.panel].visible=false
refresh()
local round=bound("minimap",ring)
assert(round.uiShape=="round" and blocked(round,0,94))
bound("tracker",t.box)
assert(blocked(bound("actionbar",bars.backs.main),42,40),"macro across the panel edge")
DaylightUIBar2=bars.holders.bar2
local secondary=DaylightUIBar2
bars.backs.bar2=frame(secondary,secondary.x,secondary.y,secondary.w,secondary.h)
bars.backs.bar2.shell=shell(bars.backs.bar2,secondary.x,secondary.y,secondary.w,secondary.h)
refresh()
bound("actionbar2",bars.backs.bar2)
secondary.visible=false
refresh()
assert(not geometry("actionbar2") and geometry("actionbar"))
C.run(1)
assert(not A.runtime.surfaces.minimap.active)
assert(A.runtime.edges.tracker.frame.mouse==false and A.runtime.edges.tracker.frame.wheel==false)

map.areasAway=true
ring.visible=false
C.unitTargetExists=false
bars.backs.main.visible=false
for _,b in ipairs(bars.buttons.main) do parts[b].shape="diamond" end
refresh()
assert(not geometry("minimap") and not geometry("target") and not geometry("actionbar"))
local claims=A.inspectUI()
assert(claims.minimap and not claims.minimap.geometry and claims.actionbar and not claims.actionbar.geometry)
panel.bare=false
map.areasAway=false
map.maskSet=map.MASK
shells[panel.panel].visible=true
shells[panel.panel].border.TOP.paintAlpha=0
refresh()
assert(not geometry("minimap"),"transparent panel border")
units.frames.player.tab.forbidden=true
refresh()
local restricted=geometry("player")
assert(not restricted or restricted.unsafe,"a forbidden tab must invalidate the player geometry")
units.frames.player.tab.forbidden=false

-- InfoPanel-only tracker and a unit explicitly left native on login.
DaylightUI.questsOwnTracker=false
ObjectiveTrackerFrame.visible=true
modules.UnitFrames.db.target.enabled=false
TargetFrame.parent=UIParent
C.unitTargetExists=true
refresh()
assert(geometry("tracker").provider==nil and geometry("target").provider==nil)
modules.UnitFrames.db.player.enabled=false
assert(A.inspectUI().player and not A.inspectUI().player.geometry)
print("DaylightUI: optionale Module, effektive Kartenmaske, Tracker, Rahmen und Aktionsleisten geprüft.")
