-- CPU per weather sample (not per rendered frame). Run the same script and
-- client fixtures against each addon's TOC from its own working directory.
local scene,withRing,withTarget=...
local _,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,withRing,withTarget)
local driver=A.profileRenderer
local targets=withRing and {"player","minimap"} or {"player"}
if withRing and A.hasWeatherProfile("minimapHeader") then targets[#targets+1]="minimapHeader" end
if withTarget and A.hasWeatherProfile("target") then targets[#targets+1]="target" end
local tracked,regions={},{}
for _,id in ipairs(targets) do
    assert(driver:isBound(id) or driver:bind(id,true))
    local parent,anchor=A.resolveWeatherProfile(id)
    tracked[parent],tracked[anchor]=true,true
    local panel
    for _,g in ipairs(groups) do
        if g.texture.owner.parent==parent then panel=g.texture.owner; break end
    end
    assert(panel,id)
    tracked[panel]=true
    for _,tex in ipairs(panel.textures) do regions[#regions+1]=tex end
end
local world=A.newWeatherState(6257)
local now=20
local total=12000
local liquid=scene=="rain" or scene=="storm"
-- The fixture has no GPU clock. Issue each native completion once, outside
-- the timed model/driver step, to avoid measuring a permanently held remnant.
local function completeFlights()
    for _,g in ipairs(groups) do
        if g.Alpha and g.texture.shown then
            if g.plays~=g.recorded then
                g.recorded,g.due=g.plays,now+g.FlipBook.duration
            end
            if now+.25>=g.due then g.scripts.OnFinished() end
        end
    end
end
local function step()
    now=now+.25
    A.advanceWeather(world,0,liquid and scene or scene=="snow" and "snow" or "clear",3,1,.25,false,liquid and 12 or -12)
    driver:update(world,now,now,true,1)
end
if not liquid then world.snow,world.frost,world.ice=1,1,1 end
if scene=="hidden" then
    for _,id in ipairs(targets) do driver:unbind(id) end
end
for i=1,600 do completeFlights(); step() end
local geo,texture,uv=0,0,0
local function monitor(region,key,kind)
    local f=region[key]
    if not f then return end
    region[key]=function(...)
        if kind=="texture" then texture=texture+1
        elseif kind=="uv" then uv=uv+1
        else geo=geo+1 end
        return f(...)
    end
end
local function geometry(region)
    for _,key in ipairs({"GetRect","GetCenter","GetPoint","GetWidth","GetHeight","GetSize","GetEffectiveScale",
        "SetPoint","SetSize","SetAllPoints","ClearAllPoints"}) do monitor(region,key) end
end
for region in pairs(tracked) do geometry(region) end
for _,region in ipairs(regions) do
    geometry(region)
    monitor(region,"SetTexture","texture")
    monitor(region,"SetTexCoord","uv")
end
local durations={}
local sum=0
local clock=os.clock
collectgarbage("collect")
for i=1,total do
    completeFlights()
    local start=clock()
    step()
    local elapsed=clock()-start
    durations[i]=elapsed
    sum=sum+elapsed
end
table.sort(durations)
local visible=driver:visibleRegionCount()
local bytes,used=0,{}
for _,region in ipairs(regions) do
    if region.shown and region.sourcePath and not used[region.sourcePath] then
        local path=assert(region.sourcePath:match("^Interface\\AddOns\\(Skycoat[%w_]*\\Media\\.+)$"))
        local f=assert(io.open((path:gsub("\\","/")),"rb"))
        bytes=bytes+f:seek("end")-(path:match("%.tga$") and 18 or 0)
        f:close()
        used[region.sourcePath]=true
    end
end
return sum*1e6/total,durations[math.ceil(total*.95)]*1e6,geo,texture,uv,visible,bytes
