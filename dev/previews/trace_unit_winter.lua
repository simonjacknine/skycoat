-- Snapshot the static, visible palette poses from the two actual bindings.
-- Excluding moving FlipBooks keeps one drifting flake from skewing a delta.
local seed,full=...
local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(seed,false,true)
C.command("effect immersive")
C.command("fractures off")
C.command("test night snow heavy")
C.run(.5,60)
local driver=A.profileRenderer
assert(driver:isBound("player") and driver:isBound("target"))
local panels,moving={},{}
for _,group in ipairs(groups) do
    local panel=group.texture.owner
    moving[group.texture]=true
    if panel.parent==PlayerFrame.PlayerFrameContainer then panels.player=panel end
    if panel.parent==TargetFrame.TargetFrameContainer then panels.target=panel end
end
-- Count actual calls on bound static regions, including a write of the
-- same path. Do not infer this from differences between the visible poses.
local writes={player=0,target=0}
local function countWrites(key,panel)
    for _,tex in ipairs(panel.textures) do
        if not moving[tex] then
            local set=tex.SetTexture
            function tex:SetTexture(...)
                writes[key]=writes[key]+1
                return set(self,...)
            end
        end
    end
end
for key,panel in pairs(panels) do countWrites(key,panel) end
local function capture(which)
    local poses={}
    for _,tex in ipairs(C.drawOrder(assert(panels[which]))) do
        if tex.shown and not moving[tex] then
            poses[#poses+1]=table.concat({tex.path,tex.x,-tex.y,tex.w,tex.h,tex.alpha or 1,
                0,1,1,tex.r or 1,tex.g or 1,tex.b or 1},",")
        end
    end
    return table.concat(poses,";")
end

local s=A.newWeatherState(seed)
-- The full sequence keeps a few poses on either side of peak accumulation.
local stages={[45]=true,[95]=true,[1500]=true,[1638]=true,[1716]=true,[1852]=true}
local t,frames,previous=0,{}
for tick=1,full and 1852 or 1510 do
    local cold=tick<=(full and 1500 or 95)
    A.advanceWeather(s,0,cold and "snow" or "indoors",3,1,.1,false,cold and -12 or 20)
    t=t+.1
    driver:update(s,t+10,t,true,1)
    if full and stages[tick] or not full and tick>=114 then
        local pose=capture("player").."|"..capture("target")
        -- Always include the two ends of the first measurement even if identical.
        if full or pose~=previous or tick==115 or tick==1510 then
            frames[#frames+1]=table.concat({tick,s.snow,pose,writes.player,writes.target},"|")
            previous=pose
        end
    end
end
return table.concat(frames,"\n")
