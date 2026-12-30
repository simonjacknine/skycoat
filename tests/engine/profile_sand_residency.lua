-- Issue #23: SetTexture can accept the next path before its pixels are resident.
local C=dofile("tests/client.lua")
local materials={cold={}}
local groups=dofile("tests/fixtures/native_flight_fixture.lua")(nil,materials)
local A=C.load()
local palette={}
for _,file in ipairs({"PlayerFrameWinterData","WinterLayers","SandData","Sand"}) do
    assert(loadfile("Skycoat_Palettes/Blizzard/"..file..".lua"))("Skycoat_Palettes",palette)
end
local host=C.native(UIParent,"Frame",0,0,198,71)
local pending
C_Timer={After=function(seconds,callback)
    assert(not pending and seconds>0,"expected one shared loading timer")
    pending=callback
end}
local function poll()
    local update=assert(pending)
    pending=nil
    update()
end
local function cold(asset,flag)
    materials.cold[asset:match("Media\\([%w\\]+)%.tga$"):gsub("\\","/")]=flag
end
local function settle(row)
    local group=row.mix and row.mix.group
    if group and group.playing then
        group.playing=false
        group.scripts.OnFinished()
    end
end
local function loaded(row,asset)
    assert(row.shown and row.texture.shown and row.texture:IsObjectLoaded() and row.path==asset,
        "expected resident "..asset..", got "..tostring(row.path))
end
local function forbid() error("geometry or allocation during playback") end

for _,name in ipairs({"Player","Ring","Grid","Main"}) do
    local view=A.newProfilePlayback(name)
    local profile={width=198,height=71,layers=palette.sandLayers(name)}
    assert(view:bind(host,host,profile,198,71))
    local bank,air=unpack(view.pool)
    local function draw(amount,wet,above)
        view:setClass("sand",amount,0,wet>.04,false,false,nil,nil,nil,{wet=wet,sandOnTop=above})
    end
    local function check(index,wet)
        loaded(bank,wet==1 and bank.thaw[index] or bank.phases[index])
        if wet>0 and wet<1 then
            loaded(bank.wash,bank.thaw[index])
            assert(bank.wash.texture.alpha==.5 and bank.wash.texture.sublevel==bank.texture.sublevel)
            for _,texture in ipairs(C.drawOrder(view.frame)) do
                assert(texture~=bank.wash.texture,"wet finish moved under dry grains")
                if texture==bank.texture then break end
            end
        else assert(not bank.wash.shown) end
    end
    local writes=0
    for _,obj in ipairs(view.frame.textures) do
        local set=obj.SetTexture
        function obj:SetTexture(asset)
            assert(not self.shown or self.alpha==0,"overwriting a visible texture")
            writes=writes+1
            return set(self,asset)
        end
    end
    for _,method in ipairs({"CreateTexture","CreateAnimationGroup","GetRect","GetSize"}) do
        view.frame[method]=forbid
    end
    for _,wet in ipairs({0,.04,1}) do
        for _,delayed in ipairs({true,false}) do
            draw(0,0)
            for i=1,8 do
                local file=wet==0 and bank.phases[i] or bank.thaw[i]
                if delayed then cold(file,true) end
                draw(i/8,wet,i%2==0)
                if delayed then
                    for _=1,3 do
                        poll()
                        if i==1 then assert(not bank.shown and not bank.wash.shown)
                        else check(i-1,wet) end
                    end
                    cold(file,false)
                    poll()
                end
                assert(not pending)
                check(i,wet)
                assert(bank.texture.sublevel==(i%2==0 and 1 or -4))
            end
            local before=writes
            for _=1,1000 do draw(1,wet,true) end
            assert(before==writes and not pending)
            for i=7,1,-1 do draw(i/8,wet); check(i,wet) end
        end
    end

    -- The first wet target can arrive before the corresponding dry layer.
    cold(bank.phases[5],true)
    draw(.501,.04)
    poll()
    check(1,1)
    draw(.8,.04)
    check(7,.04)
    cold(bank.phases[5],false)
    poll()
    check(7,.04)
    draw(.8,1)
    check(7,1)
    draw(.8,.04)
    check(7,.04)
    draw(.8,0)
    check(7,0)
    draw(.001,0)
    assert(bank.texture.alpha>0 and bank.texture.alpha<.1)

    -- If the second file is rejected outright the first must stay hidden.
    local spare=bank.dune.wash.texture
    local assign=spare.SetTexture
    function spare:SetTexture() return false end
    draw(.5,.04)
    check(1,0)
    assert(not pending and not spare.shown and not bank.dune.texture.shown)
    spare.SetTexture=assign

    -- Exactly at P4 -> P5 the air switches from gale to dense as well.
    draw(.5,.04)
    view:setClass("sandstorm",.1,0,true,false,true)
    view:setClass("sandstorm",.25,0,true,false,true)
    assert(not air.mix.group.playing and air.texture.alpha==.25,"initial wind ramp was delayed")
    view:setClass("sandstorm",1,0,true,false,true)
    settle(air)
    local clock=air.repeatGroup
    assert(clock.playing and clock.plays==1)
    cold(bank.thaw[5],true)
    cold(air.phases[3],true)
    draw(.501,.04)
    view:setClass("sandstorm",1,0,false,false,true)
    poll()
    check(4,.04)
    loaded(air,air.thaw[3])
    cold(air.phases[3],false)
    poll()
    loaded(air,air.phases[3])
    check(4,.04)
    assert(air.mix.group.playing and air.mix.overlap and air.mix.texture.shown)
    assert(air.mix.front.smoothing=="NONE" and air.mix.back.smoothing=="NONE")
    settle(air)
    cold(bank.thaw[5],false)
    poll()
    check(5,.04)
    assert(not pending and clock.plays==1 and clock.playing)
    local before=writes
    for _=1,1000 do view:setClass("sandstorm",1,0,false,false,true) end
    assert(before==writes and clock.plays==1 and not pending)

    cold(bank.phases[6],true)
    draw(.75,0)
    for _=1,160 do poll() end
    check(5,.04)
    assert(not pending)
    draw(.75,0)
    view:clearClass("sand")
    cold(bank.phases[6],false)
    poll()
    assert(not bank.shown and not bank.wash.shown and not pending)
    draw(.5,0)
    local gale=air.thaw[3]
    cold(gale,true)
    view:setClass("sandstorm",1,0,true,false,true)
    view:bind(nil)
    cold(gale,false)
    poll()
    assert(not clock.playing and not pending)
    for _,texture in ipairs(view.frame.textures) do assert(not texture.shown) end
end

-- Neither a late deposit nor a pending contact may replay the previous spill.
do
    local view=A.newProfilePlayback("player")
    assert(view:bind(host,host,{width=198,height=71,layers=palette.sandLayers("Player")},198,71))
    local bank,air,spill=unpack(view.pool)
    local state={dust=1,seed=6257}
    cold(bank.phases[8],true)
    view:setClass("sand",1,0,false,false,false,nil,nil,nil,state)
    view:setClass("sandstorm",1,0,false,false,true,nil,nil,nil,state)
    local wrap=spill.repeatGroup.scripts.OnLoop
    local first=spill.path
    wrap()
    assert(air.texture.alpha>0 and spill.motion.leading and spill.texture.alpha==0)
    cold(bank.phases[8],false)
    poll()
    wrap()
    loaded(spill,first)
    assert(spill.texture.alpha>0 and not spill.motion.leading)
    local nextFile=assert(spill.mix.staged)
    assert(nextFile~=first)
    cold(nextFile,true)
    wrap() -- normal pause
    wrap() -- new file is still cold
    assert(spill.motion.rest and spill.texture.alpha==0 and spill.path==first)
    cold(nextFile,false)
    wrap()
    wrap()
    loaded(spill,nextFile)
    assert(spill.texture.alpha>0 and not pending)
    view:bind(nil)
end

-- A changing layout may put a conventional loop in a former D01 slot.
local view=A.newProfilePlayback("reuse")
local wind=palette.sandLayers("Player")[2]
local storm={width=198,height=71,layers={wind}}
local rain={width=198,height=71,layers={{class="rain",point="TOP",relativePoint="TOP",
    x=0,y=0,width=100,height=15,phases={wind.phases[1]},loop={columns=4,rows=4,frames=16,seconds=1}}}}
local count
for _=1,5 do
    for _,profile in ipairs({rain,storm}) do
        assert(view:bind(host,host,profile,198,71))
        view:setClass(profile.layers[1].class,1,0,false,false,true)
        assert(view.pool[1].repeatGroup.playing)
    end
    count=count or #groups
    assert(count==#groups,"repeated binding leaked an animation group")
end
view:bind(nil)
print("Sand stages survive cold loads, changes of finish and the simultaneous P5 gust.")
