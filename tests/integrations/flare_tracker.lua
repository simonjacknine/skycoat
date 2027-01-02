local spec=dofile("tests/contracts/Skycoat_FlareUI_fixture.lua")
local C,A,_,ctx=spec.open("early",{saved={tracker=true,player=false,target=false,minimap=false,actionbar=false,
    chat=false,xp=false,effekt=3,effectSetupComplete=true,seed=6257,seedRandom=false}})
local driver=A.profileRenderer
local layout=ctx.layout
local holder,header=layout.holder,layout.header
local function refresh(expected)
    ctx.notify()
    C.run(.35,60)
    if expected=="native" then
        assert(not driver:boundIntegration("tracker") and driver:isBound("tracker"))
    elseif expected then
        assert(driver:boundIntegration("tracker")=="FlareUI")
        assert(driver:matchesAnchor("tracker","FlareUI-Tracker",layout.header,layout.header))
    else
        assert(not driver:isBound("tracker") and driver:visibleRegionCount("tracker")==0)
    end
end

-- A bottom-anchored list moves its header as quests collapse. No uniform scaling.
local function resize(w,h,scale)
    holder.scale=scale
    holder.w,holder.h,holder.y=w,h,330+h/2
    header.w,header.y=w-16,330+h-16.5
end
for _,w in ipairs({180,260,500}) do
    for _,h in ipairs({95,204,1054}) do
        for _,s in ipairs({.75,1,1.25}) do
            resize(w,h,s)
            refresh(true)
        end
    end
    dofile("tests/helpers/weather_visibility.lua").check(C,A,{tracker="snow ice icefringe snowfall rain sand sandstorm wind fog"})
    local classes=driver:boundPlayback("tracker").classes
    assert(#classes.ice>=2 and #classes.rainfilm==2 and #classes.fog==2)
    assert(#classes.meltwater>=1 and #classes.runoff>=1 and #classes.storm>=1 and #classes.lightning>=1)
    assert(not classes.icicle and not classes.snowslide)
    local grains=false
    for _,row in ipairs(classes.sandstorm) do if row.loop and row.loop.support=="sand" then grains=true end end
    assert(grains)
end
-- Cover every 7.4.11 width slider step. Top stays fixed as the list grows.
C.command("test night snow heavy")
C.command("temperature cold")
for w=180,500 do
    local h=100+(w%81)
    holder.scale,holder.w,holder.h,holder.y=1,w,h,680-h/2
    header.w,header.y=w-16,663.5
    refresh(true)
    local frame=driver:boundPlayback("tracker").frame
    assert(frame:GetWidth()==w-16 and frame:GetHeight()==27,"unexpected fit at width "..w)
end
A.setSurfaceProfile("tracker",1)
A.setSurfaceEffectEnabled("tracker","snowfall",false)
refresh(true)
assert(driver:boundPlayback("tracker").tier==1)
assert(not dofile("tests/helpers/weather_visibility.lua").visible(A,"tracker","snowfall"))
local before=ctx.reads
C.run(2,60)
assert(ctx.reads==before,"idle adapter polled the tracker")
resize(501,204,1)
refresh(false)
resize(260,204,1)
refresh(true)
-- Keep the stock frame apparently visible (e.g. alpha animation on gamepad).
ObjectiveTrackerFrame.visible=true
local function reject(t,field,bad)
    local old=t[field]
    t[field]=bad
    refresh(false)
    t[field]=old
    refresh(true)
end
for _,state in ipairs({"preview","hidden","button","minimized","edit"}) do reject(layout,"state",state) end
reject(layout,"style","unknown")
reject(layout,"owner",nil)
reject(layout,"clear",false)
reject(layout,"leftSpace",24)
reject(layout,"rightSpace",nil)
reject(header,"scale",.75)
reject(header,"h",26)
reject(header,"y",header.y+1)
reject(header,"x",header.x+1)
reject(header,"visible",false)
reject(header,"forbidden",true)
reject(header,"parent",UIParent)
reject(holder,"h",0/0)
layout.owner="native"
refresh("native")
layout.owner="flareui"
refresh(true)
local old=driver:boundPlayback("tracker").frame
layout.header=C.native(holder,"Frame",header.x,header.y,244,27)
refresh(true)
assert(not old:IsVisible() or old:GetParent()==layout.header)
before=ctx.reads
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
for i=1,30 do ctx.notify() end
C.run(1,60)
assert(ctx.reads==before and driver:visibleRegionCount("tracker")==0)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.run(.6,60)
assert(ctx.reads==before+1 and driver:boundIntegration("tracker")=="FlareUI")
spec.remove(C)
assert(not ctx.notify)
C.run(.5,60)
assert(not driver:boundIntegration("tracker") and driver:isBound("tracker"))
