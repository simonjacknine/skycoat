-- Storyboard the five concept samples and calm air on the game adapters.
-- Lua selects the assets, placement, draw order, tint and opacity. Offline
-- presentation advances only the client's repeating FlipBook clock.
local scene,fps,samples,seed=...
local C,A,groups
local keys,panels
if scene=="action" then
    C,A,groups=dofile("tests/fixtures/action_winter_fixture.lua")(seed,true,true)
    C.verticalBars(true)
    keys={"actionbar","actionbar2","actionbar3","actioncapleft","actioncapright","actionbar4","actionbar5"}
elseif scene=="chat" then
    C,A,groups=dofile("tests/fixtures/primary_chat_fixture.lua")(seed)
    keys={"chat"}
else
    C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(seed,true,true)
    keys={"player","target","tracker","minimap","minimapHeader"}
    dofile("tests/fixtures/tracker_fixture.lua")(C,8268353)
end
-- The transition ramps change support on individual captured frames.
-- Sample the fast category on the same ticks as those inputs.
local transitions=samples[1][4]~=nil
if transitions then A.profileRenderer.intervals.fast=1/fps end
C.command("test night sandstorm heavy")
C.run(.5,60)
if scene=="action" then panels=C.actionPanels()
elseif scene=="chat" then panels={chat=C.primaryPanel()}
else
    panels={}
    for _,key in ipairs(keys) do
        local parent,anchor=A.resolveWeatherProfile(key)
        for _,frame in ipairs(C.frames) do
            if parent and frame.parent==parent and frame.anchor==anchor then panels[key]=frame end
        end
    end
end
local anim,order={},{}
for _,group in ipairs(groups) do anim[group.texture]=group end
for _,key in ipairs(keys) do order[key]=C.drawOrder(assert(panels[key],key)) end

-- A native wrap can change speed, sheet and opacity. Spend only the time
-- left after the boundary at the new speed, including silent side passes.
local function advance(g,tick)
    local b=g.FlipBook
    assert(g.playing and g.looping=="REPEAT" and g.scripts.OnLoop)
    assert(b.duration>0 and g.rate>0)
    if g.last~=g.starts then
        g.last,g.tick,g.elapsed=g.starts,tick,(g.offset or 0)*g.playRate
        g.backwards=g:IsReverse()
    end
    local dt=(tick-g.tick)/fps
    g.tick=tick
    while dt>0 do
        local elapsed=g.elapsed+dt*g.rate
        if elapsed<b.duration then
            g.elapsed=elapsed
            break
        end
        dt=(elapsed-b.duration)/g.rate
        g.elapsed=0
        local plays=g.plays
        g.scripts.OnLoop(g)
        assert(g.playing and g.plays==plays and g.rate>0)
    end
    -- Sample the completed interval in its original direction. A turn at
    -- this tick keeps the visible cell and reflects the time to the seam.
    g.cell=math.floor(g.elapsed*b.frames/b.duration)
    if g.backwards then g.cell=b.frames-1-g.cell end
    if g.backwards~=g:IsReverse() then
        g.backwards=g:IsReverse()
        g.elapsed=b.duration-g.elapsed
    end
end

local function pose(key,tex)
    local x,y=tex.x,-tex.y
    if tex.relative=="TOPRIGHT" then x=x+tex.owner.w else assert(tex.relative=="TOPLEFT") end
    if tex.point=="BOTTOMLEFT" then y=y-tex.h
    elseif tex.point=="TOPRIGHT" then x=x-tex.w
    else assert(tex.point=="TOPLEFT") end
    local g=anim[tex]
    local cell,cols,rows=0,1,1
    if g then
        local b=g.FlipBook
        cell=g.cell
        assert(cell>=0 and cell<b.frames)
        cols,rows=b.columns,b.rows
    end
    return table.concat({key,tex.path,x,y,tex.w,tex.h,tex.alpha or 1,cell,cols,rows,
        tex.r or 1,tex.g or 1,tex.b or 1},",")
end

local sideLanes={actionbar2=2,actionbar3=2,actionbar4=2,actionbar5=2,chat=1}
local frames={}
local s=A.newWeatherState(seed)
s.surfaceC=28
local tick=0
for _,sample in ipairs(samples) do
    local t=tick/fps
    s.dust,s.blow,s.wet=sample[1],sample[2],sample[3] or 0
    s.mist=sample[4] or 0
    s.sandWest=sample[5]
    s.kind=s.blow>0 and "sand" or "clear"
    A.profileRenderer:update(s,5+t,t,true,1)
    local supported=s.blow>0 and A.sandSlideReady(s)
    local poses={}
    for _,key in ipairs(keys) do
        -- No vertical Studio capture exists. Check both live column profiles
        -- in the trace, without drawing a fabricated UI into the movie.
        local column=key=="actionbar4" or key=="actionbar5"
        local sides=0
        for _,tex in ipairs(order[key]) do
            -- The wet proof isolates the sand layer from other water effects.
            if tex.shown and (tex.path:match("^Sand/") or tex.path:match("^Fog/")) then
                local side=tex.path:match("^Sand/%a*Flank") or tex.path:match("^Sand/Rail")
                if anim[tex] then
                    advance(anim[tex],tick)
                    -- D01 on a column head turns too. Its flanks and all
                    -- other falling grains continue downwards.
                    local wind=tex.path:match("D01") and not side and not tex.path:match("Spill")
                    assert(anim[tex]:IsReverse()==(wind and s.sandWest==true or false),tex.path)
                end
                if side then
                    assert(s.blow>0 and anim[tex] and anim[tex].playing,tex.path)
                    sides=sides+1
                end
                if not column then poses[#poses+1]=pose(key,tex) end
            end
        end
        assert(sides==(supported and sideLanes[key] or 0),key)
    end
    frames[#frames+1]=table.concat(poses,";")
    -- Independent wet/dry proof samples cross the material interval.
    -- Every adapter in the transition reel runs at the capture rate.
    tick=tick+(not transitions and sample[3]~=nil and fps or 1)
end
return table.concat(frames,"\n")
