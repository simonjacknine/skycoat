-- Inspect the footprint of the shipped R01/R03/R04 cells at the anchor
-- consumed by playback, including a reduced bar and a separate ornament.
local C,A,target,layout=dofile("tests/fixtures/bbf_fixture.lua")(true)
local bbf=C.addons.Skycoat_BetterBlizzFrames.bbf
local tga=dofile("tests/helpers/tga.lua")
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
local state=A.newWeatherState(6257)
state.kind,state.rain,state.wet="rain",1,1
-- First-lane salts recorded from Phase 1 at target salt 6257. These
-- fixtures stay fixed even if the package, art names or directories change.
local expected={
    ["v1.Rain.BBFBarR01Light"]=364880994, ["v1.Rain.BBFBarW02"]=1319270616,
    ["v1.Rain.BBFEdgeR04"]=1997164813, ["v1.Rain.BBFEdgeR03"]=1332690667,
    ["v1.Immersive.BBF.Flakes"]=1958168542, ["v1.Immersive.BBF.Streams"]=426864383,
}
local function checkStreams(rows)
    for _,layer in ipairs(rows or {}) do
        if layer.loop and not layer.loop.once and layer.class~="lightning" then
            local key=assert(layer.motionKey,layer.phases[1])
            if expected[key] then
                local m=A.profileMotion.bind({motionSalt=6257},layer,{})
                assert(m.salt==expected[key],"Phase 1 motion changed for "..key)
                expected[key]=nil
            end
        end
    end
end
local cells={}
local function pixels(row,scale,visit)
    local file=row.phases[#row.phases]
    local list=cells[file]
    if not list then
        list={}
        tga(file,function(x,y,alpha,w,h)
            if alpha<30 then return end
            local cw,ch=w/row.loop.columns,h/row.loop.rows
            list[#list+1]={(x%cw+.5)/cw,(y%ch+.5)/ch}
        end)
        cells[file]=list
    end
    local b=row.texture.all or row.texture
    for _,p in ipairs(list) do visit((b.x+p[1]*b.w)/scale,(-b.y+p[2]*b.h)/scale) end
end
for _,key in ipairs({"player","target"}) do
    local player=key=="player"
    local parent,anchor,source=A.resolveWeatherProfile(key)
    local v=A.newProfilePlayback(key)
    local function draw()
        for _,id in ipairs({"rain","rainfilm","runoff"}) do
            v:setClass(id,1,1,false,false,true,.05,false,nil,state)
        end
    end
    local function check(spec,top,bottom,edge,scale)
        local label=key.." "..spec.style.." "..(spec.dragon or "")
        local p=assert(bbf.fit(key,source,spec))
        checkStreams(p.layers)
        checkStreams(p.immersive)
        assert(v:bind(parent,anchor,p,p.width*scale,p.height*scale,nil,3,1))
        draw()
        local yMax=-100
        for _,row in ipairs(v.classes.rain) do
            if row.repeatGroup.playing then
                pixels(row,scale,function(x,y)
                    local d=player and edge-x or x-edge
                    if d>10 and d<90 then yMax=math.max(yMax,y) end
                end)
            end
        end
        assert(math.abs(yMax-top)<2.5,label.." splash ends at "..yMax.." instead of "..top)
        local high,low,crown,fall
        for _,row in ipairs(v.classes.rainfilm) do
            if row.loop and row.repeatGroup.playing then
                pixels(row,scale,function(x,y)
                    if math.abs(x-edge)<2 then
                        if y<top+14 then high=true end
                        if y>bottom-14 then low=true end
                    elseif (player and x<40 or not player and x>p.width-40) then crown=true end
                    if not spec.dragon then
                        local bx=p.contour and (player and 54 or 178) or (player and 15.5 or p.width-16.5)
                        local by=p.contour and 65 or 59
                        assert((x-bx)^2+(y-by)^2>10^2,label.." flow crosses level badge")
                    end
                end)
            end
        end
        assert(high and low and crown,label.." missing side or portrait flow")
        for _,row in ipairs(v.classes.runoff) do
            if row.repeatGroup.playing then
                local xMin,xMax=math.huge,-math.huge
                pixels(row,scale,function(x,y)
                    if y>bottom+11 then
                        fall=true
                        xMin,xMax=math.min(xMin,x),math.max(xMax,x)
                    end
                end)
                if xMin<=xMax then
                    assert(xMax-xMin>=1.8 and xMax-xMin<=6,label.." detached drop width "..(xMax-xMin))
                end
            end
        end
        assert(fall,label.." bottom droplets lost their fall")
        if p.contour then
            local steady={}
            for _,id in ipairs({"rain","rainfilm","runoff"}) do
                for _,row in ipairs(v.classes[id]) do
                    if row.loop and not v.contourMotions[row] and row.repeatGroup.playing then
                        steady[row]=row.repeatGroup.starts
                    end
                end
            end
            for _,shape in ipairs({"rare","elite","classic"}) do
                assert(v:setContour(shape))
                draw()
                for row,starts in pairs(steady) do
                    assert(row.repeatGroup.playing and row.repeatGroup.starts==starts,
                        label.." restarted unchanged "..row.phases[1])
                end
                local n=0
                for _,row in ipairs(v.classes.rain) do
                    if row.repeatGroup.playing then n=n+1 end
                end
                assert(n==3,label.." overlapping portrait showers")
            end
        end
        v:bind(nil)
    end
    for _,scale in ipairs({1,.75}) do
        check({style="classic"},21,66,player and 228.6 or 3.4,scale)
        check({style="classicBig",big=true},21,66,player and 228.6 or 3.4,scale)
        check({style="big"},19.5,60,player and 195.5 or 2.5,scale)
        check({style="retail"},player and 11.5 or 9,player and 59.5 or 56.5,player and 194 or 1.5,scale)
        for _,shape in ipairs({"winged","silver","gold"}) do
            local wing=shape=="winged"
            local x=player and (wing and -30 or -17) or (wing and 115 or 114)
            local y=player and (wing and -9.5 or -14.5) or (wing and -8.5 or -13.5)
            check({style=wing and "forever" or "big",dragon=shape,dragonX=x/198,dragonY=y/71,
                dragonW=(wing and 110 or 100)/198,dragonH=(wing and player and 91 or wing and 90 or 100)/71},
                wing and 11.5 or 19.5,60,player and 195.5 or 2.5,scale)
        end
    end
end

assert(not next(expected),"missing compatibility fixture "..tostring(next(expected)))
-- Check the actual driver, including the aura gate and return to Starter.
local auras=TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras
local function shown(fragment)
    for _,panel in ipairs(C.frames) do
        if panel.parent==target then
            for _,t in ipairs(panel.textures) do
                if t.shown and t.path and t.path:find(fragment,1,true) then return true end
            end
        end
    end
    return false
end
C.command("test night rain heavy")
C.run(10,30)
assert(shown("TargetR01") and shown("TargetArcR03") and not shown("BBFBarR01"))
layout("-BigHealthbar-Reduced")
auras.w,auras.h=87,18
C.event("PLAYER_TARGET_CHANGED")
C.run(5,30)
assert(shown("BBFBarR01") and shown("BBFRimR03") and shown("BBFEdgeR03"))
assert(not shown("BBFEdgeR04") and not shown("PlayerR04") and not shown("TargetR01"))
auras.w,auras.h=0,0
C.event("PLAYER_TARGET_CHANGED")
C.run(5,30)
assert(shown("BBFEdgeR04") and shown("PlayerR04") and shown("BBFEdgeR03"))
layout("stock")
C.event("PLAYER_TARGET_CHANGED")
C.run(2,30)
assert(shown("TargetR01") and shown("TargetArcR03") and not shown("BBFEdgeR03"))
print("BBF rain strikes each ledge and drains along the frame at both scales.")
