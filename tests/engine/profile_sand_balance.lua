local _,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257)
local parent,anchor,profile,w,h=A.resolveWeatherProfile("player")
local p=A.newProfilePlayback("player")
assert(p:bind(parent,anchor,profile,w,h,nil,3))
local bank=p.classes.sand[1]
local s=A.newWeatherState(6257)
local function advance(kind,temp,time)
    A.advanceWeather(s,720,kind,3,1,time,true,temp)
end
local function draw()
    p:setClass("sand",s.dust,0,math.max(s.wet,s.thawFilm)>.04,false,false,nil,nil,nil,s)
end
advance("snow",-12,60)
advance("sand",38,0)
assert(not s.sandOnTop)
advance("sand",38,5)
draw()
assert(s.snow>0 and s.sandOnTop and bank.level>p.classes.snow[1].level)
s=A.restoreWeatherState(A.saveWeatherState(s),6257)
assert(s.sandOnTop)
s.surfaceC=-12
advance("clear",-12,.1)
assert(s.sandOnTop,"passive frost moved older snow over fresh sand")
advance("snow",-12,40)
draw()
assert(s.dust>0 and not s.sandOnTop and bank.level<p.classes.snow[1].level)
s.dust,s.thawFilm=.6,0
local last=0
for i=0,8 do
    s.wet=i/100
    draw()
    if i==0 then assert(bank.path:match("D02P5") and not bank.wash.shown)
    elseif i==8 then assert(bank.path:match("D03P5") and not bank.wash.shown)
    else
        assert(bank.path:match("D02P5") and bank.wash.path:match("D03P5") and bank.wash.shown)
        assert(bank.wash.opacity>last and bank.wash.opacity<1)
        last=bank.wash.opacity
    end
end
s.wet,s.thawFilm=0,.04
draw()
assert(bank.wash.shown and bank.wash.opacity==.5)
p:clearClass("sand")
assert(not bank.shown and not bank.wash.shown)
s.thawFilm=0
local alpha=1
for _,mass in ipairs({.0672,.01,.001,.000254}) do
    s.dust=mass
    draw()
    assert(bank.path:match("D02P1") and bank.opacity<alpha and bank.opacity>0)
    alpha=bank.opacity
end
assert(alpha<=.0625)
s.dust=0
draw()
assert(not bank.shown and not bank.wash.shown)

local air=p.classes.sandstorm[1]
local seen={}
for seed=1,36 do
    s=A.newWeatherState(seed)
    advance("sand",30,60)
    p:setClass("sandstorm",s.blow,0,false,false,true,nil,nil,nil,s)
    local west=air.repeatGroup:IsReverse()
    assert(west==(s.windX<0) and air.path==air.phases[3])
    seen[west]=true
    advance("clear",30,.2)
    s=A.restoreWeatherState(A.saveWeatherState(s),6257)
    p:setClass("sandstorm",s.blow,0,false,false,true,nil,nil,nil,s)
    assert(air.repeatGroup:IsReverse()==west and air.path==air.phases[3],"gust reversed while fading")
end
assert(seen[true] and seen[false])
for _,kind in ipairs({"unknown","misc"}) do
    s=A.newWeatherState(6257)
    A.advanceWeather(s,720,kind,3,1,60,true,38,{sand=.96})
    assert(s.dust==0 and s.blow==0)
end

-- The driver must invalidate the finish even when the mass bin never moves.
A.setProfileClassEnabled("rainfilm",false)
local driver=A.profileRenderer
assert(driver:isBound("player") or driver:bind("player",true))
s=A.newWeatherState(6257)
s.dust=.6
for i=0,8 do
    s.wet=i/100
    driver:update(s,120+i,120+i,true,1)
    assert(driver:visibleRegionCount("player")==((i==0 or i==8) and 1 or 2))
end
s.dust=0
driver:update(s,150,150,true,1)
assert(driver:visibleRegionCount("player")==0)

-- A turn alone must invalidate a settled weather sample even though both
-- directions now use the same path. Speed 0 hides airborne sand entirely.
s.kind,s.blow,s.sandWest="sand",1,true
driver:update(s,151,151,true,1)
local gale
for _,g in ipairs(groups) do
    if g.playing and g.texture.path=="Sand/PlayerD01Gale" then gale=g end
end
assert(gale and gale:IsReverse() and gale.offset)
local starts=gale.starts
s.sandWest=false
driver:update(s,152,152,true,1)
assert(not gale:IsReverse() and gale.starts==starts and not gale.offset)
s.sandWest=true
driver:update(s,153,153,true,1)
assert(gale:IsReverse() and gale.starts==starts and not gale.offset)
driver:update(s,154,154,true,0)
assert(not gale.playing and not gale.texture.shown)
driver:update(s,155,155,true,1.5)
assert(gale:IsReverse() and gale.starts==starts+1 and gale.offset)
A.setProfileClassEnabled("sandstorm",false)
assert(not gale.playing and not gale.texture.shown)
A.setProfileClassEnabled("sandstorm",true)
driver:update(s,156,156,true,1)
assert(gale:IsReverse() and gale.starts==starts+2 and gale.offset)
