-- Shared replay for the released contour renderer and the prepared test strip.
-- Each invocation runs in a fresh VM. In the counting pass, only the outermost
-- mock method counts as a UI request (some mock APIs call other mock methods).
local rawDofile = dofile
function dofile(path)
    if path:sub(1,6) == "tests/" then return rawDofile(fixtureRoot .. "/" .. path) end
    return rawDofile(path)
end
local C = dofile("tests/client.lua")
UIParent.scale = uiScale
local native = getmetatable(UIParent)
-- SetScale on an addon frame is relative to its parent, including UIParent.
-- Native mock fixtures store absolute scales separately.
local frameAPI=getmetatable(CreateFrame("Frame",nil,UIParent))
function frameAPI:GetEffectiveScale()
    return (self.scale or 1)*(self.parent and self.parent:GetEffectiveScale() or 1)
end
function native:GetNumChildren() return #(self.children or {}) end
function native:GetNumRegions() return #(self.regions or {}) end

SkycoatDB = {enabled=true, effectSetupComplete=true, seed=1729, seedRandom=false, effekt=3,
    effectSpeed=100, simulationSpeed=100, wischen=false, reduced=false,
    minimap=false, player=false, target=false, xp=false, actionbar=false, chat=false,
    tracker=not prepared, next=false, nextbar=false}
local timer
C_Timer = {NewTimer=function(delay, callback)
    timer = {at=C.clock+delay, callback=callback, Cancel=function(self) if self == timer then timer=nil end end}
    return timer
end}
-- Keep both builds' in-frame work budgets deterministic, independent of host load.
GetTimePreciseSec=GetTime
local A = C.load()
if prepared then
    local B=C.loadAddon("Skycoat_Benchmark")
    B.mountSnowProfile()
end
C.command("test 19:30 snow heavy")
C.command("temperature cold")
local driver
for _,frame in ipairs(C.frames) do if frame.events.PLAYER_LOGIN then driver=frame end end
assert(driver,"missing addon driver")
local function step(dt)
    C.clock=C.clock+dt
    if timer and C.clock>=timer.at then
        local expired=timer
        timer=nil
        expired.callback(expired)
    end
    local update=driver.scripts.OnUpdate
    if update then update(driver,dt) end
end
local dt=1/60
for _=1,600 do step(dt) end
assert(A.runtime.sim.fall > 0, "missing heavy snow after warm-up")

local counts={geometry=0, visibility=0, writes=0, assignments=0}
local probing=false
local function wrap(owner,key,category)
    local fn=rawget(owner,key)
    if not fn then return end
    local function done(...)
        probing=false
        return ...
    end
    owner[key]=function(...)
        if probing then return fn(...) end
        counts[category]=counts[category]+1
        if key=="SetTexture" then counts.assignments=counts.assignments+1 end
        probing=true
        return done(fn(...))
    end
end
if countPass then
    local frame=getmetatable(driver)
    local texture=getmetatable(driver:CreateTexture())
    local geometry={"GetParent","GetRect","GetSize","GetWidth","GetHeight","GetLeft","GetRight","GetTop","GetBottom",
        "GetCenter","GetEffectiveScale","GetPoint","GetNumPoints","GetChildren","GetNumChildren","GetRegions","GetNumRegions"}
    local visibility={"IsVisible","IsShown","GetAlpha","GetEffectiveAlpha"}
    local writes={"SetParent","SetPoint","SetAllPoints","ClearAllPoints","SetSize","SetWidth","SetHeight","SetScale",
        "SetFrameStrata","SetFrameLevel","SetAlpha","Hide","Show","SetTexture","SetAtlas","SetColorTexture","SetVertexOffset",
        "SetRotation","SetTexCoord","SetBlendMode","SetVertexColor","AddMaskTexture","RemoveMaskTexture","CreateTexture","CreateMaskTexture"}
    for _,owner in ipairs({native,frame,texture}) do
        for _,k in ipairs(geometry) do wrap(owner,k,"geometry") end
        for _,k in ipairs(visibility) do wrap(owner,k,"visibility") end
        for _,k in ipairs(writes) do wrap(owner,k,"writes") end
    end
end

-- Sample the snow visible above the upper edge. Masked inner layers end at
-- the header boundary. Project the legacy quad corners into the header's local
-- space; the prepared textures use a fixed bottom-to-top relative anchor.
local function snapshot()
    local rows,visible={},0
    probing=true
    for _,f in ipairs(C.frames) do
        if f~=C.minimapButton and f:IsVisible() then
            for _,r in ipairs(f.textures) do
                if r.shown and r.path and r.alpha>0 then
                    visible=visible+1
                    if #r.masks==0 and (prepared or r.path:match("^Palettes/Snow/")) then
                        local w,h=r.w,r.h
                        local x,y=r.x,r.y
                        local angle=r.angle or 0
                        local v=r.vertices
                        if v and v[1] and v[2] and v[3] then
                            local dx,dy=w+v[3][1]-v[1][1],v[3][2]-v[1][2]
                            local ex,ey=v[1][1]-v[2][1],h+v[1][2]-v[2][2]
                            w,h=math.sqrt(dx*dx+dy*dy),math.sqrt(ex*ex+ey*ey)
                            angle=math.atan2(dy,dx)
                        end
                        assert(math.abs(f:GetEffectiveScale()-uiScale)<.00001,"strip scale differs from the native header")
                        y=prepared and y+h/2 or y-f.h/2
                        local uv=r.uv or {0,1,0,1}
                        rows[#rows+1]={r.path,x,y,w,h,angle,r.alpha*f:GetEffectiveAlpha(),
                            r.r,r.g,r.b,uv[1],uv[2],uv[3],uv[4],r.sub or 0}
                    end
                end
            end
        end
    end
    probing=false
    return rows,visible
end
local cpu,wall={},{}
local strength,regionTotal,samples=0,0,0
collectgarbage("collect")
for i=1,numFrames do
    local startCPU,startWall=os.clock(),wallTime()
    if i==1 and transition then C.command("weather clear") end
    step(dt)
    cpu[i],wall[i]=(os.clock()-startCPU)*1000,(wallTime()-startWall)*1000
    if countPass and (i-1)%4==0 then
        local rows,visible=snapshot()
        strength,regionTotal,samples=strength+renderSample(i,rows),regionTotal+visible,samples+1
    end
end
return cpu,wall,counts,strength/math.max(1,samples),regionTotal/math.max(1,samples)
