-- Delay texture residency independently of SetTexture's return value.
local C=dofile("tests/client.lua")
local materials={cold={}}
dofile("tests/fixtures/native_flight_fixture.lua")(nil, materials)
local A=C.load()
local host=C.native(UIParent,"Frame",0,0,198,71)
local pending
C_Timer={After=function(seconds,callback)
    assert(not pending and seconds>0,"all cold layers must share one timer")
    pending=callback
end}
local function poll()
    local update=assert(pending)
    pending=nil
    update()
end
local function finish(row)
    local group=row.mix.group
    assert(group.playing)
    group.playing=false
    group.scripts.OnFinished()
end
local function name(path)
    return path:match("Media\\([%w\\]+)%.tga$"):gsub("\\","/")
end
local function cold(asset,flag)
    materials.cold[name(asset)]=flag
end

-- Use a real twelve-stage cover, including its matching fracture bank.
local env={}
for _,file in ipairs({"PlayerFrameSnow","PlayerFrameSurfaceData","PlayerFrameSurface"}) do
    assert(loadfile("Skycoat_Palettes/Blizzard/"..file..".lua"))("Skycoat_Palettes",env)
end
local layer=env.playerSnow[1]
local profile={width=198,height=71,layers={layer},snowContinuity=true}
local view=A.newProfilePlayback("player")
assert(view:bind(host,host,profile,198,71))
local row=view.pool[1]
local mix=assert(row.mix)
local function snow(amount,thaw,split)
    view:setClass("snow",amount,0,thaw,split,false,.1,split,amount,{seed=11})
end
local function forbid() error("geometry or allocation during a fade") end
for _,obj in ipairs({view.frame,row.texture,mix.texture}) do
    for _,key in ipairs({"GetSize","GetRect","CreateTexture","SetSize","SetPoint","ClearAllPoints","SetAllPoints"}) do
        obj[key]=forbid
    end
end

snow(.2)
assert(row.shown and mix.front.target==row.texture and mix.front.start==0 and mix.front.finish==1)
finish(row)
local old=row.texture
local function delayed(amount,thaw,path)
    cold(path,true)
    snow(amount,thaw)
    local plays=mix.group.plays
    for i=1,6 do
        -- Reversing direction in this bin must keep the same contact
        -- silhouette even before the next texture finishes loading.
        snow(amount,i%2==1)
        assert(mix.target==path and view.snowPoses[layer]==path)
        poll()
        assert(old.shown and old.alpha==1 and row.texture==old and old.path~=name(path))
        assert(mix.texture.alpha==0 and not mix.group.playing)
    end
    cold(path,false)
    poll()
    assert(not pending and mix.group.playing and row.path==path and mix.group.plays==plays+1)
    assert(row.texture.shown and old.shown and mix.back.target==old and mix.front.target==row.texture)
    assert(mix.back.smoothing=="IN" and mix.front.smoothing=="OUT")
    assert(mix.back.duration==mix.front.duration and mix.front.duration>=.3)
    finish(row)
    assert(row.texture.alpha==1 and not old.shown)
    old=row.texture
end
delayed(.42,false,layer.phases[6])
delayed(.28,true,layer.thaw[4])
local draws=mix.group.plays
for _=1,1000 do snow(.28,true) end
assert(mix.group.plays==draws and not pending)
-- The new target supersedes a pending file or a queued intermediate step.
cold(layer.thaw[2],true)
snow(.13,true)
snow(.6)
poll()
assert(row.path==layer.phases[8] and not pending)
snow(.7)
snow(.82)
finish(row)
assert(row.path==layer.phases[10] and mix.group.playing)
finish(row)
snow(0,true)
assert(row.shown and mix.front.finish==0)
finish(row)
assert(not row.shown and not mix.texture.shown)

-- A plate cannot leave a hole while its fragment is still loading.
A.runtime.mode="test"
snow(1)
local split=layer.fracture.stages[4]
cold(split.texture,true)
snow(1,false,true)
assert(row.holding and row.flight.pending and mix.group.playing)
finish(row)
poll()
assert(row.path==layer.phases[12] and row.texture.alpha==1 and row.flight.group.plays==0)
cold(split.texture,false)
poll()
assert(row.path==split.rest and row.flight.group.plays==1 and row.flight.texture.alpha==1)
row.flight.group.scripts.OnFinished()
assert(not row.holding and not row.flight.shown and row.path==split.rest)

snow(.61)
A.setProfileFlightRate(0)
assert(not mix.group.playing and not mix.texture.shown and row.texture.alpha==1)
cold(layer.phases[4],true)
snow(.3)
assert(pending and row.path==layer.phases[8])
cold(layer.phases[4],false)
poll()
assert(not mix.group.playing and row.path==layer.phases[4])
A.setProfileFlightRate(.01)
snow(.6)
assert(mix.group.playing and (mix.group.rate or 1)==1)
finish(row)
-- Timeout, disabling and a late timer cannot publish stale art.
snow(.13,true)
for _=1,160 do poll() end
assert(not pending and row.path==layer.phases[8] and row.texture.shown and not mix.texture.shown)
snow(.13,true)
view:clearClass("snow")
poll()
assert(not row.shown and not mix.texture.shown and not pending)
snow(.4)
view:bind(nil)
assert(not row.shown and not mix.group.playing and not mix.texture.shown)

-- A cold rim and a bank use one timer. Attenuation can change while the
-- first ice texture is loading. Clearing snow must then reveal the rim.
local frost={class="ice",point="TOP",relativePoint="TOP",x=0,y=0,width=128,height=12,
    phases={"Interface\\AddOns\\Skycoat\\Media\\ColdRim.tga"}}
local panel=A.newProfilePlayback("player")
assert(panel:bind(host,host,{width=198,height=71,layers={layer,frost}},198,71))
local bank,rim=unpack(panel.pool)
cold(frost.phases[1],true)
cold(layer.phases[12],true)
panel:setClass("ice",1)
panel:setClass("snow",1)
poll()
assert(not bank.shown and not rim.shown)
cold(frost.phases[1],false)
cold(layer.phases[12],false)
poll()
assert(not pending and rim.mix.front.finish<.5)
finish(bank)
finish(rim)
panel:clearClass("snow")
assert(not bank.shown and rim.mix.front.start<.5 and rim.mix.front.finish==1)
finish(rim)
assert(rim.texture.alpha==1)
-- The last ice pixels must keep fading as the overlying bank disappears.
panel:setClass("snow",.06,0,true)
finish(bank)
finish(rim)
panel:setClass("ice",.04,0,true)
finish(rim)
local thin=rim.texture.alpha
assert(thin>0 and thin<.5 and bank.texture.alpha==.5)
panel:setClass("snow",0,0,true)
finish(bank)
finish(rim)
assert(not bank.shown and rim.texture.alpha>thin and rim.texture.alpha<.5)
panel:setClass("ice",0,0,true)
finish(rim)
assert(not rim.shown and not rim.mix.texture.shown)
panel:bind(nil)
assert(panel:bind(host,host,profile,99,35.5))
assert(bank.texture==bank.mix.original and bank.mix.texture.all==bank.texture)
panel:setClass("snow",1)
finish(bank)
panel:setClass("snow",.3,true)
panel.frame:Hide()
assert(not bank.mix.group.playing and not bank.mix.texture.shown)
panel:bind(nil)

local world=A.newWeatherState(79)
local sample
for _,class in ipairs(A.profileClasses) do if class.id=="snow" then sample=class.sample end end
A.advanceWeather(world,1170,"snow",3,1,.1,false,10)
assert(world.snow>0 and world.melt>0 and not select(2,sample(world)))
A.advanceWeather(world,1170,"clear",nil,1,.1,false,10)
assert(select(2,sample(world)),"net thaw must select the thaw bank")
print("Cold snow and thaw stages keep a visible predecessor and blend without geometry writes.")
