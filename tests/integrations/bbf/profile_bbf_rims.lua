-- Reconstruct the visible pixels from the shipped materials and the UVs
-- actually bound by playback. Coordinates are local to the BBF border.
local C,A=dofile("tests/fixtures/bbf_fixture.lua")(true)
local bbf=C.addons.Skycoat_BetterBlizzFrames.bbf
local tga=dofile("tests/helpers/tga.lua")
local materials={"ice","glaze","snow","rainfilm","sand"}
local function check(key,spec,w,h,cx,cy,r,bx,by)
    local parent,anchor,source=A.resolveWeatherProfile(key)
    local p=assert(bbf.fit(key,source,spec))
    local v=A.newProfilePlayback(key)
    assert(v:bind(parent,anchor,p,w,h,nil,3,1))
    local label=key.." "..spec.style.." "..tostring(spec.big)
    local covers={}
    local function inspect(row,class)
        local t=row.texture
        if not row.loop then
            local file=row.phases[#row.phases]
            local flipped=t.uv and t.uv[1]==1
            local glass=file:find("PortraitFrost",1,true)
            tga(file,function(u,y,a,width,height)
                if a<10 then return end
                local x=(u+.5)/width
                x=t.x+(flipped and 1-x or x)*t.w
                y=-t.y+(y+.5)*t.h/height
                -- On the reduced Forever bar the glyphs sit above the
                -- ledge. Covering the last two glyph rows hides descenders.
                if (spec.style=="big" or spec.style=="xl") and (class=="snow" or class=="sand") and a>=35 then
                    local dx=x-(key=="player" and 130 or 68)
                    assert(math.abs(dx)>44 or y>=(spec.style=="xl" and 10 or 18),label.." covers the floating name")
                end
                if (x-bx)^2+(y-by)^2<15.5^2 then
                    error(label.." level plate crossed by "..file)
                end
                if (x-cx)^2+(y-cy)^2<(glass and 12 or r-3.1)^2 then
                    error(label.." portrait interior crossed by "..file)
                end
                if spec.style=="retail" and not spec.big and not spec.mirrored and not spec.retailArt and not spec.noShadow then
                    local player=key=="player"
                    if x>(player and 73 or 9) and x<(player and 187 or 123)
                        and y>(player and 14 or 12) and y<(player and 24 or 21.5) then
                        error(label.." name crossed by "..file)
                    end
                end
                if not glass and math.abs(x-cx)<6 and math.abs(y-(cy-r))<1.3 then covers[class]=true end
            end)
        end
    end
    for _,class in ipairs(materials) do
        for _,row in ipairs(v.classes[class] or {}) do inspect(row,class) end
    end
    for _,id in ipairs({"snow","ice","rainfilm","sand"}) do
        assert(covers[id],label.." missing "..id.." on outer rim")
    end
    v:bind(nil)
end
for _,style in ipairs({"big","xl","noNameBg"}) do
    check("player",{style=style},198,71,36.5,35.5,33.3,15.5,59)
    check("target",{style=style},198,71,161.5,35.5,33.3,181.5,61)
end
check("target",{style="retail",retailArt="Target-MinusMob-PortraitOn"},192,67,157,31.5,30.1,179.5,57)
check("player",{style="retail",noShadow=true},198,71,37,35,31.7,15.5,59)
for _,style in ipairs({"retail","prepatch"}) do
    local pre=style=="prepatch"
    for _,big in ipairs({"big","xl",false}) do
        local spec={style=style,big=big}
        check("player",spec,198,71,37,35,pre and 32.5 or 31.7,15.5,59)
        check("target",spec,192,67,157,31.5,pre and 30.7 or 30.1,179.5,57)
        check("player",{style=style,big=big,mirrored=true},192,67,35,31.5,pre and 30.7 or 30.1,12.5,57)
    end
end
print("BBF portrait materials sit on the outer rim and clear the level plates.")
