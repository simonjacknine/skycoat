local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local v=A.newProfilePlayback()
for _,key in ipairs({"player","target","minimap"}) do
    local host,anchor,p,w,h=A.resolveWeatherProfile(key)
    assert(#p.immersive==4)
    for _,tier in ipairs({1,2,3,2,3}) do
        assert(v:bind(host,anchor,p,w,h,nil,tier))
        assert(not v.frame.mouse and not v.frame.wheel)
        if key~="minimap" then
            local base=key=="player" and 1 or 0
            assert(v.frame:GetFrameLevel()==host:GetFrameLevel()+(tier==3 and 2 or base))
        end
        local n=0
        for _,id in ipairs({"snow","ice","snowfall","meltwater"}) do
            v:setClass(id,.5,1,false,false,true,.2,false,nil,{seed=6257})
            for _,r in ipairs(v.classes[id] or {}) do
                if r.phases[1]:find("Immersive",1,true) then
                    n=n+1
                    assert(tier==3 and r.shown)
                    if r.loop then
                        assert(r.repeatGroup.playing and r.book.frames==(id=="snowfall" and 32 or 16))
                    else
                        assert(r.path:find("Grow3"))
                        v:setClass(id,.5,1,true,false,true,.2,false,nil,{seed=6257})
                        if id=="snow" and key~="minimap" then
                            assert(r.path:find("Grow3"))
                            v:setClass(id,.31,1,true,false,true,.2,false,nil,{seed=6257})
                            assert(r.path:find("Thaw2"))
                        else
                            assert(r.path:find("Thaw3"))
                        end
                    end
                end
            end
        end
        assert(n==(tier==3 and 4 or 0))
    end
    v:bind(nil)
    for _,r in ipairs(v.pool) do assert(not r.shown and not (r.repeatGroup and r.repeatGroup.playing)) end
end

-- Wind must clear ContentMain even before Immersive adds the glass.
-- Reuse the same regions across tiers, including the swap buffers.
C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true,{materials={cold={}}})
local timer=C_Timer
C_Timer={After=function() error("warm wind scheduled a timer") end}
for _,key in ipairs({"player","target","minimap"}) do
    local host,anchor,p,w,h=A.resolveWeatherProfile(key)
    local view=A.newProfilePlayback(key)
    for _,tier in ipairs({1,3,2,1}) do
        assert(view:bind(host,anchor,p,w,h,nil,tier))
        local unit=key~="minimap"
        if unit then
            assert(view.frame:GetFrameLevel()>host:GetFrameLevel()+1,key.." wind behind unit resources")
            assert(view.frame:GetFrameStrata()==host:GetFrameStrata())
        end
        for id,level in pairs({wind=7,icewind=6,snowdrift=5}) do
            for _,row in ipairs(view.classes[id] or {}) do
                local texture=row.texture
                assert(texture.drawLayer==(unit and "OVERLAY" or "ARTWORK"),key.." "..id)
                assert(texture.sublevel==(unit and level or id=="wind" and 1 or 2))
                if row.mix then
                    assert(row.mix.texture.drawLayer==texture.drawLayer and row.mix.texture.sublevel==texture.sublevel)
                end
            end
        end
        assert(view.classes.wind and view.classes.wind[1].mix)
        assert(view.classes.snow[1].texture.drawLayer=="ARTWORK")
    end
    view:bind(nil)
end
C_Timer=timer

C,A=dofile("tests/fixtures/primary_chat_fixture.lua")(6257)
C.command("effect immersive")
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
local panel=C.primaryPanel()
assert(not panel.mouse and not panel.wheel and panel:GetFrameLevel()==0 and panel:GetFrameStrata()=="LOW")
local function inspect(motion)
    local p=select(3,A.resolveWeatherProfile("chat"))
    assert(p and p.immersive and #p.immersive==(motion and 5 or 3))
    local found=0
    for _,t in ipairs(panel.textures) do
        if t.shown and t.path:find("Immersive/Chat",1,true) then
            assert(t.y==3 and t.x>=6 and t.x+t.w<=ChatFrame1.w-5 and t.h<=50)
            assert(motion or not t.path:find("VeilS01",1,true))
            found=found+1
        end
    end
    assert(found==(motion and 4 or 3),found)
end
inspect(true)
C.focus(ChatFrame1,true)
C.run(.5,60)
inspect(false)
C.focus(ChatFrame1,false)
C.run(.5,60)
inspect(true)
C.command("effect balanced")
C.run(.5,60)
for _,t in ipairs(panel.textures) do assert(not t.shown or not t.path:find("Immersive",1,true)) end
print("Unit and map interiors follow growth, thaw and tier changes. Chat motion stops during input.")
