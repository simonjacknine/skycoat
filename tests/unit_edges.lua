local C=dofile("tests/client.lua")
local units=dofile("tests/unit_fixture.lua")(C)
local A=C.load()
local p,t=units.player,units.target
local pm=p.PlayerFrameContent.PlayerFrameContentMain
local pc=p.PlayerFrameContent.PlayerFrameContentContextual
local tm=t.TargetFrameContent.TargetFrameContentMain
local tc=t.TargetFrameContent.TargetFrameContentContextual
local pa,ta=p.PlayerFrameContainer.FrameTexture,t.TargetFrameContainer.FrameTexture
local function edges(key) return assert(A.unitEdges(key),key.." layout missing") end
local function guards(g,obj)
    local rect=assert(A.edgeBox(obj,g.anchor))
    for _,b in ipairs(g.blocks) do
        if b.left<=rect.left and b.right>=rect.right and b.bottom<=rect.bottom and b.top>=rect.top then return true end
    end
    return false
end
local function matching(before,after)
    assert(before.anchor==after.anchor and before.owner==after.owner)
    for _,section in ipairs({"segments","blocks"}) do
        assert(#before[section]==#after[section])
        for i,row in ipairs(before[section]) do
            for k,value in pairs(row) do
                local v=after[section][i][k]
                assert(type(value)=="number" and math.abs(value-v)<.00001 or value==v)
            end
        end
    end
end

local pg,tg=edges("player"),edges("target")
assert(pg.owner==p and pg.anchor==pa and tg.owner==t and tg.anchor==ta)
for _,obj in ipairs({PlayerName,pm.HealthBarsContainer.HealthBar,
    pm.ManaBarArea.ManaBar,PlayerLevelText,pm.LevelBackgroundCircle}) do assert(guards(pg,obj)) end
for _,obj in ipairs({tm.Name,t.TargetFrameContainer.Portrait,tm.HealthBarsContainer.HealthBar,
    tm.ManaBar,tm.LevelText,tm.ReputationColor,tc.Auras}) do assert(guards(tg,obj)) end
-- Touch the actual outside of the backing and bezel. The button boundary is
-- at +/-50, well away from every one of these contact pairs.
assert(A.edgeClear(pg,34,27,0,1,7,3) and A.edgeClear(pg,34,-26,0,-1,7,3))
assert(A.edgeClear(tg,-32,28,0,1,7,3) and A.edgeClear(tg,-32,-25.5,0,-1,7,3))
assert(not A.edgeClear(pg,34,13,0,1,4,3) and not A.edgeClear(tg,61,2,0,1,4,3))
assert(not A.edgeClear(pg,-85,18,0,1,2,2) and A.edgeClear(pg,-84,26,-.66,.751,3,1))
assert(A.resolveEdges("player").groups.top.length>100 and A.resolveEdges("target").groups.bottom.length>100)
local lightSnow,light=A.newState(1729),{}
A.mixLight(light,720,true)
local bank,fall=false,false
for step=1,200 do
    A.advance(lightSnow,720,"snow",1,1,.1,true,-8)
    if step>=190 then
        local edge=A.runtime.edges.target
        edge:draw(lightSnow,light,{effekt=1,reduced=false,blitz=false},step*.1,false)
        for _,q in pairs(edge.pool.bank or {}) do if q.shown and q.h>=2 then bank=true end end
        for _,q in pairs(edge.pool.flakes or {}) do if q.shown then fall=true end end
    end
end
assert(bank and fall,"light snow must be visible on a selected target")
local ps=A.newState(831)
A.advance(ps,720,"snow",3,1,.1,true,-10)
local target=A.runtime.edges.target
local previousArea,firstWidth=0,nil
for _,mass in ipairs({.06,.22,.48,.82}) do
    for _,site in ipairs(ps.sites.snow) do site.mass=mass end
    target:draw(ps,light,{effekt=2,reduced=false,blitz=false},1,false)
    local area,width=0,0
    for _,patch in pairs(target.pool.bank) do
        if patch.shown then
            area=area+patch.w*patch.h
            width=math.max(width,patch.w)
        end
    end
    assert(area>previousArea,"increasing snow mass must grow the target banks")
    if firstWidth then assert(width>firstWidth,"the banks must spread across the ledge") end
    previousArea,firstWidth=area,firstWidth or width
end
local function snowAt(progress)
    for id,c in ipairs(ps.runoff.target) do
        c.bank,c.footSnow=.62,.38
        c.packets={{serial=id,shape=183,p=progress,snow=.19,water=0,ice=0}}
    end
    target:draw(ps,light,{effekt=2,reduced=false,blitz=false},1,false)
    local left=target.pool.sliding[1]
    assert(left and left.shown,"snow should slide along the target plate")
    return left.x,left.y
end
local startX,startY=snowAt(0)
local ledgeX,ledgeY=snowAt(.30)
local endX,endY=snowAt(1)
assert(ledgeX<startX and ledgeY==startY and endY<0 and endX>ledgeX,
    "snow must traverse the upper plate and return underneath the lower rail")
local toe=assert(target.pool.toe[2])
assert(toe.shown and math.abs(toe.x-61)<1 and math.abs(toe.y+toe.h*.5+29)<1,
    "snow leaving the portrait must collect beneath its ring")
C.command("test nacht schnee stark")
C.run(19)
assert(target.active and target.frame:IsVisible())
local outerSnow=false
for _,sprite in ipairs(target.frame.textures) do
    if sprite.shown and sprite.path:match("OverBank%d+$") and sprite.y>24 then outerSnow=true end
end
assert(outerSnow,"outer snow missing on the target")
C.unitTargetExists=false
C.event("PLAYER_TARGET_CHANGED")
assert(not target.active and not A.runtime.edges.player.active and not A.profileRenderer:isBound("player"))
C.unitTargetExists=true
C.layout("PLAYER_TARGET_CHANGED")
assert(target.active)
units.move("player",84,456)
units.scale("player",.78)
units.move("target",764,320)
units.scale("target",1.3)
matching(pg,edges("player"))
matching(tg,edges("target"))

local nameY=PlayerName.y
PlayerName.y=p.y+27
pg=edges("player")
assert(guards(pg,PlayerName) and not A.edgeClear(pg,34,27,0,1,7,3))
assert(A.edgeClear(pg,34,-26,0,-1,7,3))
PlayerName.y=nameY
tc.RaidTargetIcon.visible=true
tc.LeaderIcon.visible=true
t.totFrame.visible=true
t.spellbar.visible=true
t.spellbar.BorderShield.visible=true
tg=edges("target")
for _,obj in ipairs({tc.RaidTargetIcon,tc.LeaderIcon,t.totFrame,t.spellbar,t.spellbar.Icon,
    t.spellbar.Text,t.spellbar.BorderShield}) do assert(guards(tg,obj)) end
assert(not A.edgeClear(tg,61,33,0,1,4,3))
assert(A.edgeClear(tg,-62,28,0,1,7,3))
t.spellbar.visible=false
t.totFrame.visible=false
tc.LeaderIcon.visible=false
tc.RaidTargetIcon.visible=false
-- Unknown decorations on a native container guard only their footprint.
local badge=C.native(tc,"Texture",t.x-55,t.y+29,20,12)
tg=edges("target")
assert(guards(tg,badge) and not A.edgeClear(tg,-55,28,0,1,7,3))
assert(A.edgeClear(tg,-20,28,0,1,7,3))
badge.visible=false

local auras=tc.Auras
-- Auras are protected individually. Every query here must stop at the public
-- container. Move the two supported stock flows using the actual center and
-- anchor returned by Mainline/TargetFrame.lua:535-558.
auras.GetChildren=function() error("queried private aura children") end
auras.w,auras.h=100,21
auras.x,auras.y=t.x-92+50,t.y-25-10.5
tg=edges("target")
assert(guards(tg,auras) and not A.edgeClear(tg,-40,-29,0,-1,4,4))
assert(A.edgeClear(tg,-40,28,0,1,4,3))
auras.GetRect=function() error("restricted container layout") end
tg=edges("target")
assert(not A.edgeClear(tg,-40,-29,0,-1,4,4) and A.edgeClear(tg,-40,28,0,1,4,3))
assert(A.edgeClear(tg,59,-32,0,-1,3,2))
local secret={}
local oldSecret=issecretvalue
issecretvalue=function(v) return v==secret end
auras.GetRect=function() return secret,secret,secret,secret end
assert(not A.edgeClear(edges("target"),-40,-29,0,-1,4,4))
auras.point={"TOPLEFT",ta,"BOTTOMLEFT",secret,9}
assert(not A.unitEdges("target"))
issecretvalue=oldSecret
auras.point={"BOTTOMLEFT",ta,"TOPLEFT",5,-6}
tg=edges("target")
assert(not A.edgeClear(tg,-40,30,0,1,4,3) and A.edgeClear(tg,-40,-26,0,-1,4,3))
auras.point={"CENTER",UIParent,"CENTER",5,0}
assert(not A.unitEdges("target"))
auras.point={"TOPLEFT",ta,"BOTTOMLEFT",5,9}
auras.GetRect=nil
auras.x=auras.x+20
assert(not A.unitEdges("target"))
auras.x,auras.y,auras.w,auras.h=t.x-91.5,t.y-25.5,1,1
auras.forbidden=true
auras.IsVisible=function() error("forbidden aura visibility") end
local protected=edges("target")
assert(A.edgeClear(protected,-50,29,0,1,4,3) and not A.edgeClear(protected,-50,-30,0,-1,4,4))
t.buffsOnTop=true
assert(not A.edgeClear(edges("target"),-50,29,0,1,4,3))
t.buffsOnTop=nil
auras.IsVisible=nil
auras.forbidden=nil

local dragon=t.TargetFrameContainer.BossPortraitFrameTexture
local regular=ta.atlas
ta.atlas="UI-HUD-UnitFrame-Target-PortraitOn-C60"
assert(#A.runoffPaths("target",A.resolveEdges("target"))==2 and A.targetStandbyEdges())
ta.atlas=regular
dragon.visible=true
tg=edges("target")
assert(guards(tg,dragon) and not A.edgeClear(tg,59,-32,0,-1,3,2) and A.edgeClear(tg,-58,28,0,1,5,3))
ta.atlas="UI-HUD-UnitFrame-Target-Rare-PortraitOn"
dragon.atlas="UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged"
assert(guards(edges("target"),dragon))
dragon.atlas="unrecognized elite skin"
assert(not A.unitEdges("target"))
dragon.visible=false
ta.atlas=regular
ta.w,ta.h=192,67
auras.x,auras.y=t.x-90.5,t.y-25
assert(edges("target"))
ta.atlas="UI-HUD-UnitFrame-Target-MinusMob-PortraitOn"
assert(not A.unitEdges("target"))
ta.atlas=regular
ta.w,ta.h=194,68
auras.x,auras.y=t.x-91.5,t.y-25.5
tc.NumericalThreat.visible=true
assert(guards(edges("target"),tc.NumericalThreat))
auras.point={"BOTTOMLEFT",ta,"TOPLEFT",5,12}
auras.x,auras.y=t.x-91.5,t.y+46.5
assert(guards(edges("target"),auras))
tc.NumericalThreat.visible=false
auras.point={"TOPLEFT",ta,"BOTTOMLEFT",5,9}
auras.x,auras.y=t.x-91.5,t.y-25.5
tm.ManaBar.visible=false
assert(edges("target"),"hidden power contents must leave the target bezel available")
tm.ManaBar.visible=true
t.TargetFrameContainer.Flash.visible=true
assert(not A.unitEdges("target"))
t.TargetFrameContainer.Flash.visible=false

p.PlayerFrameContainer.AlternatePowerFrameTexture.visible=true
assert(not A.unitEdges("player"))
p.PlayerFrameContainer.AlternatePowerFrameTexture.visible=false
pa.rotation=math.pi
assert(not A.unitEdges("player"))
pa.rotation=nil
pa.uv={1,0,1,1,0,0,0,1}
assert(not A.unitEdges("player"))
pa.uv={.0006,0,.0006,1,.9994,0,.9994,1}
pa.w=198.9
assert(edges("player"),"subpixel sampling and size rounding must preserve the native rim")
pa.w=198
pa.uv=nil
pa.x=pa.x+8
assert(not A.unitEdges("player"))
pa.x=pa.x-8
pm.HealthBarsContainer.HealthBar.forbidden=true
assert(not A.unitEdges("player"))
pm.HealthBarsContainer.HealthBar.forbidden=nil
pc.LeaderIcon.visible=true
local secret={}
local prevSecret=issecretvalue
issecretvalue=function(value) return rawequal(value,secret) or (prevSecret and prevSecret(value)) end
pc.LeaderIcon.IsVisible=function() return secret end
assert(guards(edges("player"),pc.LeaderIcon),"an unreadable visibility flag can use public bounds")
pc.LeaderIcon.IsVisible=nil
pc.GroupIndicator.IsVisible=function() return secret end
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
assert(A.weatherTargets.player and not A.runtime.edges.player.active and guards(edges("player"),pc.GroupIndicator),
    "the public indicator bounds remain available to geometry consumers")
pc.GroupIndicator.IsVisible=nil
PlayerCastingBarFrame.IsVisible=function() return secret end
assert(guards(edges("player"),PlayerCastingBarFrame),"a private cast bar can reserve its public footprint")
PlayerCastingBarFrame.IsVisible=nil
issecretvalue=prevSecret
pc.LeaderIcon.GetRect=function() return 0/0,0,18,18 end
assert(not A.unitEdges("player"))
pc.LeaderIcon.visible=false
pc.LeaderIcon.GetRect=nil
C.combat=true
assert(not A.unitEdges("player") and not A.unitEdges("target"))
C.combat=false
C.unitTargetExists=false
assert(not A.unitEdges("target") and edges("player"))
C.unitTargetExists=true
t.visible=false
assert(not A.unitEdges("target"))
t.visible=true
TargetFrame=nil
assert(not A.unitEdges("target") and edges("player"))
TargetFrame=t
assert(edges("target") and not A.unitEdges("unrecognized"))
print("Forever player and target atlas edges, blocked content, movement, scale and protected aura layouts passed")
