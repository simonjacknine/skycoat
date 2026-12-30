-- The policy applies to future classes without a list of supported IDs.
local C=dofile("tests/client.lua")
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
local A=C.load()
C_Timer={After=function() error("warm motion scheduled a timer") end}
local host=C.native(UIParent,"Frame",0,0,100,30)
local function layer(id,file)
    return {class=id,phases={"Interface\\AddOns\\Skycoat\\Media\\"..file..".tga"},
        point="TOP",relativePoint="TOP",x=0,y=0,width=100,height=30}
end
local book=layer("example","Example")
book.loop={columns=4,rows=4,frames=16,seconds=2}
local flakes=layer("snowfall","Flakes")
flakes.loop={columns=4,rows=4,frames=16,seconds=2,fallHeight=30}
local strip=layer("strip","First")
strip.frameSeconds=.125
for k=2,8 do strip.phases[k]=layer("strip","Cell"..k).phases[1] end

local function run(seed,extra)
    local layers={book,book,flakes,strip}
    if extra then table.insert(layers,1,layer("unrelated","Static")) end
    local view=A.newProfilePlayback("test")
    assert(view:bind(host,host,{width=100,height=30,layers=layers},100,30))
    if extra then assert(not view.pool[1].motion) end
    local state={seed=seed}
    local function draw(id,t)
        view:setClass(id,1,t or 0,false,false,true,.01,false,nil,state)
    end
    local function stream()
        draw("example")
        draw("snowfall")
        local a,b=view.classes.example[1],view.classes.example[2]
        local snow=view.classes.snowfall[1]
        local history,elapsed={},0
        for pass=1,128 do
            local ga,gb,gs=a.repeatGroup,b.repeatGroup,snow.repeatGroup
            assert(ga.rate~=gb.rate and ga.rate>0 and gb.rate>0)
            assert(gs.rate>0 and snow.texture.alpha==1 and gs.FlipBook.duration==2)
            elapsed=elapsed+1/gs.rate
            assert(math.abs(elapsed-pass)<=.020001,"calibrated snowfall drifted")
            history[pass]=table.concat({ga.rate,gb.rate,gs.rate},"/")
            for _,g in ipairs({ga,gb,gs}) do
                local previous=g.rate
                assert(g.playing and not g.scripts.OnUpdate)
                g.scripts.OnLoop(g)
                assert(previous~=g.rate and g.playing)
            end
        end
        return table.concat(history,"|")
    end
    local native=stream()
    local old=view.classes.example[1]
    local retired=old.repeatGroup.scripts.OnLoop
    local lastDraw=old.motion.draw
    view:bind(nil)
    assert(view:bind(host,host,{width=100,height=30,layers=layers},100,30))
    draw("example")
    local fresh=view.classes.example[1]
    local continued=fresh.motion.draw
    assert(continued~=lastDraw,"did not activate the new clock")
    retired(fresh.repeatGroup)
    assert(fresh.motion.draw==continued,"a retired callback advanced a reused slot")
    assert(stream()~=native,"rebinding a lane replayed its opening sequence")
    view:resetMotion()
    view:clearClass("example")
    view:clearClass("snowfall")
    assert(native==stream(),"same-seed scene failed to reset the event stream")

    local frames={}
    local row=view.classes.strip[1]
    local last=-1
    for i=0,3200 do
        draw("strip",i/100)
        assert(row.loopStep==last or row.loopStep==last+1,"skipped or reversed a cell")
        last=row.loopStep
        frames[i+1]=row.path
    end
    for i=3200,0,-13 do
        draw("strip",i/100)
        assert(row.path==frames[i+1],"file strip depended on sampling history")
    end
    view:bind(nil)
    return native,table.concat(frames,"|")
end
local first,strip1=run(6257)
local same,strip2=run(6257,true)
local other,strip3=run(6258)
assert(first==same and strip1==strip2 and first~=other and strip1~=strip3)
print("Automatic native and file-strip timing, scene reset, duplicate lanes and bounded S01 drift verified.")
