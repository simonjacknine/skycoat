local C,A,groups,counts=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local driver=A.profileRenderer
local host=TargetFrame.TargetFrameContainer
local parent,anchor,profile,w,h,id=A.resolveWeatherProfile("target")
assert(profile and id=="UI-HUD-UnitFrame-Target-PortraitOn-C60","missing normal C60 target palette")
assert(parent==host and anchor==host.FrameTexture and w==194 and h==68)
assert(profile.layers[1].phases[1]:find("Rain\\TargetR03",1,true))
for i,layer in ipairs(profile.layers) do
    if layer.class=="snowdrift" then
        assert(layer.phases[1]:find("Gusts\\TargetW02",1,true))
        assert(profile.layers[i+1].class=="meltwater","powder must stay behind meltwater")
    end
end
local function files(t)
    for _,v in pairs(t) do
        if type(v)=="string" and v:match("%.tga$") then
            local f=assert(io.open(v:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
            f:close()
        elseif type(v)=="table" then files(v) end
    end
end
files(profile)
local p=A.newProfilePlayback()
for _,scale in ipairs({1,.75}) do
    assert(p:bind(parent,anchor,profile,w*scale,h*scale,nil,3))
    assert(not p.frame.mouse and not p.frame.wheel)
    assert(p.frame.level==host:GetFrameLevel()+2)
    for _,row in ipairs({p.snowCovers[1],p.classes.icicle[1],p.classes.glaze[2]}) do
        local b=row.split.flipbook
        assert(row.flight.texture.x==row.texture.x+b.offsetX*scale)
        assert(row.flight.texture.y==row.texture.y+b.offsetY*scale)
        assert(row.flight.texture.w==b.width*scale and row.flight.texture.h==b.height*scale)
    end
    assert(p:bind(parent,anchor,profile,w*scale,h*scale,nil,1,nil,profile.targetFoot))
    assert(p.frame.level==host:GetFrameLevel())
    local edge=p.classes.icefringe[1]
    assert(not p.classes.icicle,"tier 1 gained the detachable tip")
    p:setClass("icefringe",.5,0,false,false,false,.1)
    assert(edge.path:find("I03CompactGrow4",1,true))
    p:setClass("icefringe",.5,0,true,false,false,.1)
    assert(edge.path:find("I03CompactThaw4",1,true))
    p:setClassMode("icefringe",nil)
    p:setClass("icefringe",.5,0,true,false,false,.1)
    assert(edge.path:find("I03Thaw4",1,true),"shape switch reset the thaw stage")
end
p:bind(nil)
C.command("module target on")
C.command("test night snow heavy")
C.command("temperature cold")
C.run(100,30)
assert(driver:isBound("target") and driver:isBound("player") and driver:isBound("minimap"))
local function visible(key)
    for _,g in ipairs(groups) do
        local panel=g.texture.owner
        if panel.parent==host then
            for _,tex in ipairs(panel.textures) do
                if tex.shown and tex.path:find("/"..key,1,true) then return tex end
            end
        end
    end
end
local function animation(key)
    local tex=assert(visible(key),key)
    for _,g in ipairs(groups) do if g.texture==tex then return g end end
    error(key)
end
local function settle() C.run(.4,30) end
assert(visible("S02Full") and visible("I03Full") and visible("S03Full") and visible("I05V01Intact"))
assert(animation("S01").playing and animation("TargetW02").playing)
local cover=A.runtime.sim.coverSeed
local initial=counts.reads
for _=1,50 do
    C.event("UNIT_AURA","target")
    C.event("UNIT_PORTRAIT_UPDATE","target")
    C.advance(.1)
end
assert(counts.reads==initial and counts.scans==0,"target contents triggered geometry polling")
local auras=TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras
local snowfall=animation("S01")
local starts=snowfall.plays
auras:SetSize(87,18)
settle()
assert(visible("S02Full") and not visible("I03Full") and not visible("I03Tip"))
assert(visible("I03CompactFull"),"occupied target lost the entire ice fringe")
for i=1,20 do
    auras:SetSize(87+i,18)
    C.advance(.15)
end
assert(counts.reads==initial and snowfall.plays==starts,"auras rebound the target or restarted snowfall")
TargetFrame.buffsOnTop=true
auras:SetSize(87,18)
settle()
assert(visible("I03Full") and not visible("I03CompactFull"),"top auras claimed the lower edge")
TargetFrame.buffsOnTop=false
auras:SetSize(87,18)
settle()
assert(visible("I03CompactFull") and not visible("I03Full"))
A.profileRenderer.intervals.material=1
A.setProfileClassEnabled("icefringe",false)
assert(not visible("I03CompactFull"))
auras:SetSize(1,1)
settle()
assert(not visible("I03Full") and not visible("I04Chips"))
A.setProfileClassEnabled("icefringe",true)
settle()
assert(visible("I03Full"))
A.profileRenderer.intervals.material=1/10
local size=auras.GetSize
function auras:GetSize() error("protected size") end
auras:SetSize(1,1)
settle()
assert(visible("S02Full") and not visible("I03Full"))
assert(visible("I03CompactFull"),"unreadable aura size lost all icicles")
auras.GetSize=size
auras:SetSize(1,1)
settle()
assert(visible("I03Full") and not visible("I03CompactFull"))
local tot=TargetFrame.totFrame
TargetFrame.totFrame=nil
auras:SetSize(1,1)
settle()
assert(visible("I03Full"),"absent optional frame must not occupy the lower edge")
TargetFrame.totFrame=tot
for _,frame in ipairs({TargetFrame.spellbar,TargetFrame.totFrame}) do
    frame:SetShown(true)
    settle()
    assert(visible("S02Full") and not visible("I03Full"))
    assert(visible("I03CompactFull") and not visible("I03Tip"))
    frame:SetShown(false)
    settle()
    assert(visible("I03Full"))
end
C.command("simulation 0")
C.command("weather wind")
settle()
assert(visible("S02Full") and not visible("S04V01Motion"))
C.command("simulation 100")
settle()
local release=animation("S04V01Motion")
assert(visible("S04V01Rest9") and release.playing)
C.command("speed 0")
assert(not release.playing and release.texture.shown)
C.command("speed 100")
C.unitTargetExists=false
C.event("PLAYER_TARGET_CHANGED")
settle()
assert(not driver:isBound("target") and not release.texture.shown)
assert(driver:isBound("player") and driver:isBound("minimap"))
C.unitTargetExists=true
auras:SetSize(102,18)
C.event("PLAYER_TARGET_CHANGED")
settle()
assert(visible("S04V01Rest9") and not visible("S04V01Motion") and A.runtime.sim.coverSeed==cover)
assert(not visible("I03Full"))
auras:SetSize(1,1)
settle()
assert(visible("I03Full"))
host.BossPortraitFrameTexture:SetShown(true)
settle()
assert(visible("Elite/goldS02") and not visible("S04V01Rest9"),"normal snow leaked onto elite ornament")
host.BossPortraitFrameTexture:SetShown(false)
settle()
assert(visible("S04V01Rest9"))
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local before=counts.reads
TargetFrame.spellbar:SetShown(true)
settle()
assert(visible("S04V01Rest9") and not visible("I03Full") and counts.reads==before)
assert(visible("I03CompactFull") and not visible("I03Tip"))
TargetFrame.spellbar:SetShown(false)
settle()
assert(visible("I03Full"))
C.event("PLAYER_TARGET_CHANGED")
settle()
assert(visible("S04V01Rest9") and counts.reads==before,"same layout must keep its snow in combat")
C.unitTargetExists=false
C.event("PLAYER_TARGET_CHANGED")
settle()
assert(not driver:isBound("target") and driver:visibleRegionCount("target")==0)
C.unitTargetExists=true
C.event("PLAYER_TARGET_CHANGED")
settle()
assert(visible("S04V01Rest9") and counts.reads==before,"resume the known target with no protected layout reads")
host.BossPortraitFrameTexture:SetShown(true)
settle()
assert(visible("Elite/goldS02") and not visible("S04V01Rest9"),"normal snow cannot cover a new boss ornament")
host.BossPortraitFrameTexture:SetShown(false)
settle()
assert(visible("S04V01Rest9") and counts.reads==before)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
settle()
assert(visible("S04V01Rest9"))
C.command("weather clear")
C.command("temperature mild")
for _=1,600 do
    C.advance(1/30)
    if visible("I05V01Motion") then break end
end
assert(visible("I05V01RestFull"))
animation("I05V01Motion").scripts.OnFinished()
C.run(10,30)
assert(visible("TargetR03") and visible("TargetArcR03") and visible("R04") and visible("S04V01Rest"))
C.command("temperature cold")
C.command("test night snow heavy")
C.run(170,30)
assert(visible("S02Full") and visible("I05V01Repair3"))
C.run(80,30)
assert(visible("S02Full") and visible("I05V01Intact") and A.runtime.sim.coverSeed==cover)
C.command("module target off")
settle()
assert(not driver:isBound("target") and driver:isBound("player") and driver:isBound("minimap"))
print("Target C60: native anchor, switches, clear, elite, combat, guarded lower edge, thaw and rebuild.")
