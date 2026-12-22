-- Storyboard the five concept samples and calm air on the game adapters.
-- Lua selects the assets, placement, draw order, tint and opacity. Offline
-- presentation advances only the client's repeating FlipBook clock.
local scene,fps,samples,seed=...
local C,A,groups
local keys,panels
if scene=="action" then
    C,A,groups=dofile("tests/action_winter_fixture.lua")(seed,true,true)
    C.verticalBars(true)
    keys={"actionbar","actionbar2","actionbar3","actioncapleft","actioncapright","actionbar4","actionbar5"}
elseif scene=="chat" then
    C,A,groups=dofile("tests/primary_chat_fixture.lua")(seed)
    keys={"chat"}
else
    C,A,groups=dofile("tests/player_winter_fixture.lua")(seed,true,true)
    keys={"player","target","tracker","minimap","minimapHeader"}
    dofile("tests/tracker_fixture.lua")(C,8268353)
end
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
    if g.last~=g.plays then g.last,g.tick,g.elapsed=g.plays,tick,0 end
    local dt=(tick-g.tick)/fps
    g.tick=tick
    while dt>0 do
        local remaining=(b.duration-g.elapsed)/g.rate
        if dt<remaining then
            g.elapsed=g.elapsed+dt*g.rate
            break
        end
        dt=dt-remaining
        g.elapsed=0
        g.scripts.OnLoop(g)
        assert(g.playing and g.plays==g.last and g.rate>0)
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
        cell=math.floor(g.elapsed*b.frames/b.duration)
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
                if anim[tex] then advance(anim[tex],tick) end
                if tex.path:match("Flank") or tex.path:match("^Sand/Rail") then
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
    -- The windless movie segment continues at normal capture speed.
    tick=tick+(scene~="weather" and sample[3]~=nil and fps or 1)
end
return table.concat(frames,"\n")
