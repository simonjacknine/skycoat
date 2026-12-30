-- Both profiles share the same accelerated material input. Isolate only the
-- new I01 layer so the existing frame weather is identical in each column.
local fps=...
local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,false,true)
local panels,frames={},{}
local driver=A.profileRenderer
for _,key in ipairs({"player","target"}) do
    C.command("module "..key.." on")
    assert(driver:isBound(key) or driver:bind(key,true))
    local parent,anchor=A.resolveWeatherProfile(key)
    for _,g in ipairs(groups) do
        local panel=g.texture.owner
        if panel.parent==parent and panel.anchor==anchor then panels[key]=panel; break end
    end
    assert(panels[key])
end
local s=A.newWeatherState(6257)
local function pose(panel)
    for _,t in ipairs(panel.textures) do
        if t.shown and t.path:find("PortraitFrost/",1,true) then
            return table.concat({t.path,t.x,-t.y,t.w,t.h,t.alpha or 1,0,1,1,1,1,1},",")
        end
    end
    return ""
end
for n=0,fps*10-1 do
    local time=n/fps
    local thaw=time>=5.5
    s.kind,s.surfaceC,s.melt="clear",thaw and 14 or -12,thaw and .6 or 0
    s.frost=math.max(0,math.min(1,(time-1)/3,(8.5-time)/3))
    driver:update(s,time+1,time+1,true,1)
    frames[n+1]=pose(panels.player).."|"..pose(panels.target)
end
return table.concat(frames,"\n")
