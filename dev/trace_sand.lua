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

local function pose(key,tex,t)
    local x,y=tex.x,-tex.y
    if tex.relative=="TOPRIGHT" then x=x+tex.owner.w else assert(tex.relative=="TOPLEFT") end
    if tex.point=="BOTTOMLEFT" then y=y-tex.h
    elseif tex.point=="TOPRIGHT" then x=x-tex.w
    else assert(tex.point=="TOPLEFT") end
    local g=anim[tex]
    local cell,cols,rows=0,1,1
    if g then
        assert(g.playing and g.looping=="REPEAT" and not g.scripts.OnLoop)
        if g.last~=g.plays then g.last,g.started=g.plays,t end
        local b=g.FlipBook
        cell=math.floor((t-g.started)*(g.rate or 1)*b.frames/b.duration)%b.frames
        cols,rows=b.columns,b.rows
    end
    return table.concat({key,tex.path,x,y,tex.w,tex.h,tex.alpha or 1,cell,cols,rows,
        tex.r or 1,tex.g or 1,tex.b or 1},",")
end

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
    local poses={}
    for _,key in ipairs(keys) do
        -- No vertical Studio capture exists. Check both live column profiles
        -- in the trace, without drawing a fabricated UI into the movie.
        local column=key=="actionbar4" or key=="actionbar5"
        local sides=0
        for _,tex in ipairs(order[key]) do
            -- The wet proof isolates the sand layer from other water effects.
            if tex.shown and (tex.path:match("^Sand/") or tex.path:match("^Fog/")) then
                if tex.path:match("Flank") or tex.path:match("^Sand/Rail") then
                    assert(s.blow>0 and anim[tex] and anim[tex].playing,tex.path)
                    sides=sides+1
                end
                if not column then poses[#poses+1]=pose(key,tex,t) end
            end
        end
        if s.blow>0 then
            if column or key=="actionbar2" or key=="actionbar3" then assert(sides==2,key)
            elseif key=="chat" then assert(sides==1,key) end
        end
    end
    frames[#frames+1]=table.concat(poses,";")
    -- Independent wet/dry proof samples cross the material interval.
    -- The windless movie segment continues at normal capture speed.
    tick=tick+(scene~="weather" and sample[3]~=nil and fps or 1)
end
return table.concat(frames,"\n")
