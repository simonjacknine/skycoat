local C=dofile("tests/client.lua")
local A=C.load()
do
    local surface=A.newSurface("minimap")
    local host,art=MinimapBackdrop,MinimapCompassTexture
    local dry=A.newState(72)
    local light={x=0,y=0,r=1,g=1,b=1,power=1,sun=0,moon=0,dusk=0}
    local opts={effekt=2,reduced=true,wischen=true}
    assert(surface:bind(host,art,14,{open=15,blocks={}}))
    assert(#surface.frame.textures==0 and not surface.frame.mouse and not surface.frame.wheel)
    surface:draw(dry,light,opts,0,false)
    assert(#surface.frame.textures==4 and not surface.heatPatina.texture and not surface.wet[1].texture)
    assert(surface.lights[1].texture.masks[3]==surface.wideGuard)
    dry.glow=.9
    dry.sites.wet[1].mass=.25
    surface:draw(dry,light,opts,1,false)
    local patina,wet,film=surface.heatPatina.texture,surface.wet[1].texture,surface.condensate[1].texture
    assert(patina.shown and patina.all==surface.frame and patina.masks[3]==surface.wideGuard)
    assert(wet.shown and wet.masks[1]==surface.nativeMask and wet.masks[2]==surface.cutout and wet.masks[3]==surface.guard)
    assert(film and not film.shown)
    local order={}
    for i,t in ipairs(surface.frame.textures) do order[t]=i end
    assert(order[film]<order[wet] and film.sub==wet.sub)
    dry.condensation=.95
    surface:draw(dry,light,opts,2,false)
    assert(film.shown and surface.condensate[1].texture==film)
    assert(surface:bind(host,art,15))
    assert(#patina.masks==2 and #wet.masks==2 and #film.masks==2)
    assert(surface:bind(host,art,14))
    assert(patina.masks[3]==surface.guard and wet.masks[3]==surface.guard and film.masks[3]==surface.guard)
    local count=#surface.frame.textures
    dry.glow,dry.sites.wet[1].mass,dry.condensation=0,0,0
    surface:draw(dry,light,opts,3,false)
    assert(not patina.shown and not wet.shown and not film.shown)
    dry.glow,dry.sites.wet[1].mass,dry.condensation=.9,.25,.95
    surface:draw(dry,light,opts,4,false)
    assert(#surface.frame.textures==count and patina.shown and wet.shown and film.shown)
    surface:hide()
end
C.command("seed 445")
C.command("test nacht schnee stark"); C.run(19,20)
local s=A.runtime.sim
local surf=A.runtime.surfaces.minimap
local tracker=A.runtime.surfaces.tracker
local mass,shape=s.snow,s.sites.snow[1].shape
local function measure()
    local sum=0
    for _,r in ipairs(surf.frame.textures) do if r.shown then sum=sum+r.alpha end end
    return sum
end
C.command("effekt leicht"); local light=measure()
C.command("effekt mittel"); local medium=measure()
C.command("effekt stark"); local strong=measure()
assert(medium>light*1.5 and strong>medium*1.32 and s.snow==mass)
local function bandX() return tracker.snow[1].u end
local x=bandX()
local primary=ObjectiveTrackerFrame.Header
assert(tracker.art==primary.Background and A.runtime.edges.tracker.geom.owner==primary,"expanded tracker must decorate All Objectives")
QuestObjectiveTracker.Header.visible=false; C.run(1)
assert(tracker.active and tracker.art==ObjectiveTrackerFrame.Header.Background)
QuestObjectiveTracker.Header.visible=true; C.run(1)
assert(tracker.art==primary.Background and A.runtime.edges.tracker.geom.owner==primary and bandX()==x)
primary.visible=false; C.run(1)
assert(not tracker.active and not A.runtime.edges.tracker.active,"never move weather onto the quest section")
primary.visible=true; C.run(1)
local atlas=primary.Background.atlas
primary.Background.atlas=atlas.."-c60"
C.event("QUEST_LOG_UPDATE"); C.run(.6)
assert(tracker.art==primary.Background and #A.runtime.edges.tracker.routes==2)
primary.Background.atlas=atlas
C.event("QUEST_LOG_UPDATE"); C.run(.6)
assert(s.sites.snow[1].shape==shape and surf.snow[1].phase~=tracker.snow[1].phase)
local opts={effekt=2,reduced=false,blitz=true}
local lightState={}
A.mixLight(lightState,0,false)
s.glow=.85
local function reflections()
    surf:draw(s,lightState,opts,0,false)
    local edge=A.runtime.edges.minimap
    edge:draw(s,lightState,opts,0,false)
    local a={surf.heatHighlight.alpha,surf.heatPatina.alpha,surf.glints[1].alpha,surf.stars[1].alpha}
    for _,q in ipairs(edge.pool.stars or {}) do a[#a+1]=q.alpha end
    assert(surf.flash.alpha==0 and not (edge.pool.flash and edge.pool.flash[1].shown))
    return a
end
local previous=reflections()
assert(previous[1]>0 and previous[3]>0 and previous[4]>0)
local flow=s.flow
for i=1,25 do
    s.flow=flow+i*.4
    local a=reflections()
    for j,v in ipairs(a) do assert(v==previous[j],"steady material and light must not pulse") end
end
s.flow=flow
C.command("test nacht gewitter stark"); C.run(8)
local sum=0
for i=1,240 do C.advance(.05); sum=sum+surf.flash.alpha end
assert(sum==0)
C.command("blitz an")
for i=1,240 do C.advance(.05); sum=sum+surf.flash.alpha end
assert(sum>0)
C.command("bewegung weniger"); C.run(4)
local drop=surf.drops[1]; local a,b=drop.x,drop.y
for i=1,80 do C.advance(.17); assert(surf.flash.alpha==0 and drop.x==a and drop.y==b) end
C.command("modul minimap aus"); assert(not surf.frame:IsVisible())
C.command("modul minimap an"); assert(surf.frame:IsVisible())
local warning=C.native(primary,"FontString",691,primary.y+15,70,10)
C.run(1); assert(not tracker.active and not tracker.frame:IsVisible())
warning.visible=false; C.run(1); assert(tracker.active)
print("Drei Effektpegel, ruhige Bewegung, Blitz, Oberflächenidentität und native Warnungen geprüft.")
