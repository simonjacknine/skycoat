-- Accelerated weather samples, real TOC, native bindings and driver. The
-- movie advances the FlipBook cell which the WoW client normally displays.
local fps,seed,left,right,columns,slides,wyvern=...
local C,A,groups=dofile("tests/fixtures/action_winter_fixture.lua")(seed,left,right)
if wyvern then
    C.setActionCap("Left","Wyvern",7948326)
    C.setActionCap("Right","Wyvern",7948326)
end
if columns then C.verticalBars(columns==2) end
C.command("test night snow heavy")
C.run(.5,60)
local panels=C.actionPanels()
assert(panels.actionbar and panels.actioncapleft and panels.actioncapright)
assert((panels.xp==nil)==(left and right))
local xpOffset=0
if panels.xp then
    assert(panels.xp.point==(left and "RIGHT" or right and "LEFT" or nil))
    -- The Studio preview uses the full rim as the origin of both XP halves.
    if panels.xp.point=="RIGHT" then xpOffset=panels.xp.anchor:GetWidth()-panels.xp.w end
end
assert((panels.actionbar2~=nil)==left and (panels.actionbar3~=nil)==right)
local keys={"actionbar","xp","actionbar2","actionbar3","actioncapleft","actioncapright"}
if wyvern then keys={"actionbar","actioncapleft","actioncapright"} end
if columns then
    assert(panels.actionbar4 and (panels.actionbar5~=nil)==(columns==2))
    if not slides then keys={} end
    keys[#keys+1]="actionbar4"
    keys[#keys+1]="actionbar5"
end
local anim={}
for _,g in ipairs(groups) do anim[g.texture]=g end
local s=A.newWeatherState(seed)
s.coverSeed=assert(A.runtime.sim.coverSeed)
local function rise(t,start,finish)
    return math.min(1,math.max(0,(t-start)/(finish-start)))
end
local function pose(key,tex,t)
    local x,y=tex.x,-tex.y
    if tex.relative=="TOPRIGHT" then x=x+tex.owner.w else assert(tex.relative=="TOPLEFT") end
    if tex.point=="BOTTOMLEFT" then y=y-tex.h
    elseif tex.point=="TOPRIGHT" then x=x-tex.w
    else assert(tex.point=="TOPLEFT") end
    if key=="xp" then x=x+xpOffset end
    local cell,cols,rows=0,1,1
    local g=anim[tex]
    if g then
        assert(g.playing)
        if g.last~=g.plays then g.last,g.started,g.cycle=g.plays,t,0 end
        local book=g.FlipBook
        local elapsed=(t-g.started)/book.duration
        if elapsed>=1 and g.looping=="NONE" then
            g.scripts.OnFinished(g)
            return nil
        end
        if math.floor(elapsed)>g.cycle and g.scripts.OnLoop then
            g.cycle=math.floor(elapsed)
            g.scripts.OnLoop(g)
        end
        cell=math.floor(elapsed*book.frames)%book.frames
        cols,rows=book.columns,book.rows
    end
    return table.concat({key,tex.path,x,y,tex.w,tex.h,tex.alpha or 1,cell,cols,rows,1,1,1},",")
end
local frames={}
for n=0,fps*20-1 do
    local t=n/fps
    local thaw=rise(t,14,19.5)
    s.kind=t<1 and "frost" or t<9 and "snow" or t<11 and "clear" or t<14 and "wind" or "clear"
    s.surfaceC=t<14 and -10 or 14
    if wyvern then s.iceWindSerial=t<.35 and 0 or 1 end
    s.frost=rise(t,0,.98)*(1-thaw)
    s.fall=rise(t,1,3)*(1-rise(t,8,9))
    s.snow=rise(t,1.8,8.5)*(1-thaw)
    s.wind=rise(t,11,11.8)*(1-rise(t,13.3,14))
    s.melt=rise(t,14,14.4)*(1-rise(t,18.5,19.5))
    if slides then
        -- Show three full 3.9s cycles at fixed mass, then a cold pause
        -- and a warm turn. Only the preview weather is accelerated.
        s.kind=t<11.7 and "wind" or "clear"
        s.wind=t<3.9 and .3 or t<7.8 and .6 or t<11.7 and 1 or 0
        s.fall=0
        s.snow=1-thaw
    end
    A.profileRenderer:update(s,10+t,t,true,1)
    local poses={}
    for _,key in ipairs(keys) do
        local panel=panels[key]
        if panel then
            for _,tex in ipairs(C.drawOrder(panel)) do
                if tex.shown then poses[#poses+1]=pose(key,tex,t) end
            end
        end
    end
    frames[#frames+1]=table.concat(poses,";")
end
return table.concat(frames,"\n")
