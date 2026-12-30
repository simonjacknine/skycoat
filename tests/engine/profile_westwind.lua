-- Capture the actual D01 rows, including fitted bars and both XP halves.
-- The input to the clock is observable here. REPEAT needs a Forever client.
local C=dofile("tests/client.lua")
local A=C.load()
local profiles={}
local function register(key,id,p)
    for _,row in ipairs(p.layers or {}) do
        if row.class=="sandstorm" and row.loop.reverseWest then
            local name=assert(row.phases[1]:match("(%w+)D01Light"))
            profiles[name]={key=key,width=p.width,height=p.height,layers={row}}
        end
    end
end
SkycoatWeatherProfiles.RegisterProfile,A.registerWeatherProfile=register,register
C.loadAddon("Skycoat_Palettes")
local materials={cold={}}
dofile("tests/fixtures/native_flight_fixture.lua")(nil,materials)
local poll
C_Timer={After=function(_,cb) assert(not poll); poll=cb end}
local host=C.native(UIParent,"Frame",0,0,500,500)
local s={seed=6257,dust=0}
local view,air,clock,mix
local function bind(profile,scale)
    view=A.newProfilePlayback(profile.key)
    assert(view:bind(host,host,profile,profile.width*scale,profile.height*scale))
    air=view.classes.sandstorm[1]
    clock,mix=air.repeatGroup,air.mix
    assert(clock==mix.clock and clock.looping=="REPEAT" and not clock.scripts.OnUpdate)
    for _,book in ipairs(mix.books) do
        assert(book.frames==16 and book.duration==air.loop.seconds and book.order==1)
        assert(book.columns==air.loop.columns and book.rows==air.loop.rows)
        assert(book.target==air.texture or book.target==mix.texture)
    end
    assert(mix.books[1].target~=mix.books[2].target)
end
local function draw(west,amount,gale)
    s.sandWest=west
    view:setClass("sandstorm",amount,0,gale,false,true,nil,nil,nil,s)
end
local function settle()
    assert(mix.group.playing and mix.overlap and mix.seconds==.28)
    assert(air.texture.shown and mix.texture.shown and air.texture:IsObjectLoaded() and mix.texture:IsObjectLoaded())
    assert(mix.front.start==0 and mix.back.finish==0 and mix.front.finish>0 and mix.back.start>0)
    mix.group.playing=false
    mix.group.scripts.OnFinished()
    assert(air.texture.shown and air.texture.alpha>0 and not mix.texture.shown)
end

-- Model offset in elapsed seconds at the speed in effect at Play().
-- Sample each cell centre for two full cycles; spend the time to the next
-- native boundary at the current seeded rate before notifying ProfileMotion.
local function cycles(west,rate)
    assert(clock.playing and clock:IsReverse()==west and not poll)
    local n,d=air.book.frames,air.book.duration
    local elapsed=(clock.offset or 0)*clock.playRate
    local function cell()
        local index=math.floor(elapsed*n/d)
        return west and n-1-index or index
    end
    assert(cell()==0 and (not west or d-elapsed>=.999*d/n))
    local rolls=0
    for k=0,2*n+(west and 1 or 0) do
        assert(clock.rate==rate*air.motion.rate)
        local dt=(k==0 and .5 or 1)*d/n/clock.rate
        elapsed=elapsed+dt*clock.rate
        if elapsed>=d then
            elapsed=elapsed-d
            local motif,drawIndex=air.motion.index,air.motion.draw
            clock.scripts.OnLoop()
            if k==1 then
                assert(west and air.motion.draw==drawIndex and air.motion.index==motif and not mix.group.playing)
            else
                rolls=rolls+1
                assert(k==rolls*n+(west and 1 or 0))
                assert(air.motion.draw~=drawIndex and air.motion.index~=motif)
                settle()
            end
        end
        assert(cell()==(west and -k or k)%n and clock:IsReverse()==west)
        assert(clock.starts==1 and clock.plays==1 and not air.path:find("West"))
    end
    assert(rolls==2)
end
local count=0
for _,profile in pairs(profiles) do
    count=count+1
    for _,scale in ipairs({.75,1}) do
        for _,rate in ipairs({.25,1,1.5}) do
            for _,west in ipairs({false,true}) do
                bind(profile,scale)
                A.setProfileFlightRate(rate)
                draw(west,1)
                cycles(west,rate)
                view:bind(nil)
            end
        end
    end
end
assert(count==17,"missing D01 profile")

-- A first paint at zero has two matching crops, no native clock yet.
bind(profiles.Player,1)
A.setProfileFlightRate(0)
draw(true,.25)
assert(air.firstCell and clock.plays==0)
for _,book in ipairs(mix.books) do
    assert(book.target.uv[2]==.25 and book.target.uv[4]==.25)
end
A.setProfileFlightRate(.25)
assert(clock:IsReverse() and clock.offset and clock.starts==1)
A.setProfileFlightRate(0)
A.setProfileFlightRate(1.5)
assert(clock:IsReverse() and not clock.offset and clock.starts==1)
local first=air.motion.draw
clock.scripts.OnLoop()
assert(first==air.motion.draw)
A.setProfileFlightRate(0)
local paused=clock.plays
draw(false,.25)
assert(not clock.playing and clock.plays==paused)
A.setProfileFlightRate(1)
assert(clock.playing and not clock:IsReverse() and not clock.offset and clock.starts==1)

-- Turn while a density is loading, during the crossfade, and on a stable
-- variant. No turn may assign a sheet, interrupt alpha or roll a new seed.
local writes=0
local function noGeometry() error("geometry lookup or layout during a turn") end
view.frame.GetRect,view.frame.GetSize=noGeometry,noGeometry
for _,book in ipairs(mix.books) do
    local set=book.target.SetTexture
    book.target.SetPoint,book.target.SetSize=noGeometry,noGeometry
    function book.target:SetTexture(path)
        writes=writes+1
        return set(self,path)
    end
end
materials.cold["Sand/PlayerD01Medium"]=true
draw(false,.5)
local light=air.texture
assert(poll and writes==1 and light.shown and air.path==air.phases[1])
draw(true,.5)
assert(clock:IsReverse() and not clock.offset and air.texture==light and writes==1)
materials.cold={}
local ready=poll
poll=nil
ready()
assert(air.path==air.phases[2] and mix.texture==light and not poll)
local fades=mix.group.plays
draw(false,.5)
assert(not clock:IsReverse() and not clock.offset and mix.group.plays==fades and writes==1)
settle()
draw(true,1,true)
assert(air.path==air.thaw[3] and clock:IsReverse() and writes==2)
settle()
draw(true,1)
assert(air.path==air.phases[3] and clock.starts==1 and writes==3)
settle()
assert(first==air.motion.draw)
clock.scripts.OnLoop()
assert(air.motion.index>1 and writes==4)
settle()
local variant,plays=air.path,clock.plays
for i=1,20 do
    local west=i%2==0
    draw(west,1)
    draw(west,1)
    assert(clock:IsReverse()==west and not clock.offset and air.path==variant)
    assert(clock.starts==1 and clock.plays==plays+i and writes==4 and not mix.group.playing)
end
view.frame:Hide()
assert(not clock.playing)
view.frame:Show()
assert(clock:IsReverse() and clock.offset and clock.starts==2)
draw(true,0)
assert(not clock.playing and not air.shown)
draw(false,1)
assert(not clock:IsReverse() and not clock.offset and clock.starts==3)

-- Reuse the clock for a different grid, then return to the original.
view:bind(nil)
for _,book in ipairs(mix.books) do book.target.SetPoint,book.target.SetSize=nil,nil end
local half=profiles.XPLeft
assert(view:bind(host,host,half,half.width,half.height))
air=view.classes.sandstorm[1]
assert(air.repeatGroup==clock and air.book.columns==2 and air.book.rows==8)
draw(true,1)
assert(clock:IsReverse() and clock.offset and air.path==air.phases[3])
view:bind(nil)
local player=profiles.Player
assert(view:bind(host,host,player,player.width,player.height))
draw(false,1)
assert(not clock:IsReverse() and not clock.offset and clock.playing)
view:bind(nil)
print("17 D01 profiles: two cycles, turns, density blends, load guard, pause and rebind verified.")
