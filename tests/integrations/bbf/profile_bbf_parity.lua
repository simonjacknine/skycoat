-- Native effect families must survive the swap from a single portrait
-- sheet to separate ledges and an optional ornament.
local C,A=dofile("tests/fixtures/bbf_fixture.lua")(true)
local bbf=C.addons.Skycoat_BetterBlizzFrames.bbf
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
local tga=dofile("tests/helpers/tga.lua")
for _,key in ipairs({"player","target"}) do
    local player=key=="player"
    local parent,anchor,native=A.resolveWeatherProfile(key)
    local expected=A.newProfilePlayback(key)
    assert(expected:bind(parent,anchor,native,native.width,native.height,nil,3,1))
    local function dragon(wing)
        return {style=wing and "forever" or "big",dragon=wing and "winged" or "silver",
            dragonX=(wing and (player and -30 or 115) or (player and -17 or 114))/198,
            dragonY=(wing and (player and -9.5 or -8.5) or (player and -14.5 or -13.5))/71,
            dragonW=(wing and 110 or 100)/198,dragonH=(wing and (player and 91 or 90) or 100)/71}
    end
    for _,spec in ipairs({dragon(true),dragon(false),{style="big"},{style="noNameBg"},
            {style="retail"},{style="prepatch",big="xl"},
            {style="noPortrait",left=2,top=3,right=125,bottom=43,width=128,height=46},
            {style="pixel",left=0,top=0,right=130,bottom=22,width=130,height=22}}) do
        local p=assert(bbf.fit(key,native,spec))
        local label=key.." "..spec.style.." "..(spec.dragon or "")
        local v=A.newProfilePlayback(key)
        local first=p.variants and 1 or 0
        for i=first,p.variants and #p.variants or 0 do
            assert(v:bind(parent,anchor,p,p.width,p.height,nil,3,i))
            for class in pairs(expected.classes) do assert(v.classes[class],label.." lost "..class) end
            for _,class in ipairs({"glaze","icicle","snow"}) do
                local count=0
                for _,row in ipairs(v.classes[class]) do
                    if row.split then
                        count=count+1
                        local t,f=row.texture,row.flight.texture
                        if class=="snow" then
                            assert(#row.split.stages==3 and f.w==54 and f.h==108)
                            assert(row.stageSplits[row.phases[9]])
                        else
                            assert(t.x==f.x and t.y==f.y and t.w==f.w)
                        end
                        if class=="glaze" then
                            assert(t.h==f.h)
                            if spec.bottom then
                                tga(row.phases[#row.phases],function(_,y,alpha,_,h)
                                    if alpha>10 then
                                        local contact=-t.y+(y+.5)*t.h/h
                                        assert(contact>=spec.top and contact<=spec.bottom,label.." floating side ice")
                                    end
                                end)
                            end
                        end
                    end
                end
                assert(count==1,label.." "..class.." fracture missing or duplicated")
            end
        end
        if not player then
            for _,class in ipairs({"icicle","icechips","runoff","meltwater"}) do
                assert(p.targetFoot[class]=="hide",label.." unsafe over auras")
            end
        end
        assert(#p.immersive==4)
        assert(#v.classes.wind==1 and not v.classes.wind[1].phases[1]:find("Tracker"))
        local function count()
            local total=0
            for _,class in pairs(v.classes) do total=total+#class end
            return total
        end
        local full=count()
        for i,row in ipairs(p.immersive) do
            assert(row.minEffect==3 and row.class==native.immersive[i].class)
            assert(not row.phases[1]:find("Tracker"),label.." borrowed tracker interior")
        end
        assert(v:bind(parent,anchor,p,p.width,p.height,nil,2,first))
        assert(full>=count()+4,label.." leaked Immersive into Normal")
        v:bind(nil)
    end
    expected:bind(nil)
end
print("BBF ledges retain native weather classes, tier gating and detachable ice.")
