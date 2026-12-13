-- Offline storyboard. Supply controlled model samples, record real driver poses.
-- Only native animation progress and completion are emulated here.
local fps,seed,earlyThaw,withRing,scene=...
local sampleSurface,duration
local target=scene=="target"
if scene=="icewind" then
    duration=17
    sampleSurface=function(s,t,rise)
        local snow=t>=8
        s.kind,s.episode=snow and "snow" or "clear",snow and 2 or 1
        s.surfaceC,s.frost=-12,1
        s.snow,s.fall=rise(t,8,13),rise(t,8,9)
        if t==0 then s.icicle=.995 end
    end
elseif scene=="minimap" or target then
    sampleSurface,duration=dofile("dev/winter_release_scene.lua"),28
elseif scene=="surface" then
    sampleSurface,duration=dofile("dev/playerframe_surface_scene.lua"),24
else
    duration=20
end
local C,A,groups=dofile("tests/player_winter_fixture.lua")(seed,withRing,target)
local buttons={}
if withRing then
    local owners=dofile("tests/minimap_controls_fixture.lua")(C)
    for i,key in ipairs(A.minimapControls) do
        buttons[owners[key]]=i+3
        A.weatherProfileChanged(key)
    end
end
C.command("test night snow heavy")
C.run(.5,60)
local driver=A.profileRenderer
assert(driver:isBound(target and "target" or "player"))
local state=A.newWeatherState(seed)
-- The release scenes use the same first snow draw as /skycoat seed.
state.coverSeed=(scene=="minimap" or target) and assert(A.runtime.sim.coverSeed) or A.hash(seed,1)
local frames={}
local animations={}
local panels={}
for _,g in ipairs(groups) do
    animations[g.texture]=g
    local panel=g.texture.owner
    local header=withRing and panel.parent==MinimapCluster.ZoneTextButton
    if target then
        if panel.parent==TargetFrame.TargetFrameContainer then panels[1]=panel end
    else
        panels[buttons[panel.parent] or header and 3 or panel.parent==MinimapBackdrop and 2 or 1]=panel
    end
end
assert(panels[1] and (not withRing or panels[2] and panels[3]))
local offsets={}
if withRing then
    local x,y,_,h=MinimapCompassTexture:GetRect()
    for i=3,6 do
        local hx,hy,_,hh=panels[i].parent.StateTexture:GetRect()
        offsets[panels[i]]={hx-x,(y+h)-(hy+hh)}
    end
end
local function rise(t,start,finish)
    return math.min(1,math.max(0,(t-start)/(finish-start)))
end
local function pose(tex,t)
    if not tex.shown then return end
    local g=animations[tex]
    local index,columns,rows,alpha=0,1,1,tex.alpha or 1
    if g then
        if g.last~=g.plays then g.last,g.started=g.plays,t end
        local book=g.FlipBook
        local age=t-g.started
        if g.Alpha then alpha=alpha*(1-rise(age,g.Alpha.delay,book.duration)) end
        index=math.floor(age/book.duration*book.frames)%book.frames
        columns,rows=book.columns,book.rows
    end
    local x,y=tex.x,-tex.y
    local offset=offsets[tex.owner]
    if offset then x,y=x+offset[1],y+offset[2] end
    return table.concat({tex.path,x,y,tex.w,tex.h,alpha,index,columns,rows,tex.r or 1,tex.g or 1,tex.b or 1},",")
end
local function sampleWinter(t)
    local thaw=rise(t,13.4,19.5)
    state.kind=t<10 and "snow" or t<13.4 and "wind" or "clear"
    state.surfaceC=t<13.4 and -12 or 12
    state.fall=rise(t,.1,2)*(1-rise(t,9.8,11))
    state.wind=(.60*rise(t,5.5,8)+.40*rise(t,10,11))*(1-rise(t,12.3,13.4))
    state.snow=rise(t,1.3,7.5)*(1-thaw)
    state.frost=rise(t,0,6.5)*(1-thaw)
    state.melt=rise(t,13.4,14)*(1-rise(t,17.1,19.9))
    state.icicle=t<8.5 and .999*rise(t,1.8,8.2) or .76*rise(t,8.5,13.4)*(1-thaw)
    if earlyThaw and t>=9.3 then
        local remaining=1-rise(t,9.3,14)
        state.kind,state.surfaceC="clear",12
        state.fall,state.wind,state.melt=0,0,remaining
        state.frost,state.snow,state.icicle=remaining,remaining,.124*remaining
    end
    state.icicleBreaks=t<8.5 and 0 or 1
end
for n=0,fps*duration-1 do
    local t=n/fps
    for _,g in ipairs(groups) do
        if g.started and (g.Alpha or g.looping=="NONE") and g.texture.shown and t-g.started>=g.FlipBook.duration then
            g.scripts.OnFinished()
            g.started=nil
        end
    end
    if sampleSurface then sampleSurface(state,t,rise,earlyThaw) else sampleWinter(t) end
    if scene=="icewind" then state.pattern=A.hash(seed,state.episode) end
    A.advanceProfileEvents(state,scene=="icewind" and 1/fps or 0)
    driver:update(state,t+10,t,true,1)
    local poses={{},{}}
    for i,panel in ipairs(panels) do
        local surface=poses[i>=2 and 2 or i]
        for _,tex in ipairs(C.drawOrder(panel)) do surface[#surface+1]=pose(tex,t) end
    end
    frames[n+1]=table.concat(poses[1],";")..(withRing and "|"..table.concat(poses[2],";") or "")
end
return table.concat(frames,"\n")
