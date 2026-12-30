local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local layout,metadata=dofile("tests/fixtures/tracker_fixture.lua")(C,8268353)
local function artwork(path,name)
    assert(path:find("Sand\\"..name,1,true),path)
    local file=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
    file:close()
end
local function checkSpill(view,name)
    local wind,spill=unpack(view.classes.sandstorm)
    local a,b=wind.texture,spill.texture
    assert(a.x==b.x and a.y==b.y and a.w==b.w and a.h==b.h,name)
    assert(spill.loop.gust and spill.loop.support=="sand" and not spill.loop.byAmount)
    assert(not spill.loop.reverseWest and spill.thaw==spill.phases and #spill.phases==6)
    assert(spill.book.frames==16 and spill.repeatGroup~=wind.repeatGroup)
    assert(spill.repeatGroup.scripts.OnLoop and not spill.repeatGroup.scripts.OnUpdate)
    for i,letter in ipairs({"A","B","C","D","E","F"}) do artwork(spill.phases[i],name.."D01Spill"..letter..".tga") end
    -- Reversing the wind must not mirror gravity or restart a spill.
    local s=A.newWeatherState(6257)
    s.kind,s.blow,s.dust,s.sandWest="sand",1,.375,false
    view:setClass("sand",s.dust,0,false,false,false,nil,nil,nil,s)
    view:setClass("sandstorm",1,0,true,false,true,nil,nil,nil,s)
    assert(wind.path==wind.thaw[3] and spill.shown and spill.repeatGroup.playing)
    local path,starts=spill.path,spill.repeatGroup.plays
    s.sandWest=true
    view:setClass("sandstorm",1,0,true,false,true,nil,nil,nil,s)
    assert(wind.path==wind.thaw[3] and wind.repeatGroup:IsReverse())
    assert(spill.path==path and spill.repeatGroup.plays==starts and not spill.repeatGroup:IsReverse())
end
-- Exercise the shipped palettes through the native resolvers and playback.
-- Every density shares its anchor and clock with the other two movies.
local function inspect(key,anchor,names)
    local host,region,p,w,h,id=A.resolveWeatherProfile(key)
    assert(host and region==anchor,key)
    local view=A.newProfilePlayback(key)
    for _,scale in ipairs({.75,1}) do
        assert(view:bind(host,region,p,w*scale,h*scale,nil,2))
        assert(not view.frame.mouse and not view.frame.wheel)
        local sand,air=view.classes.sand,view.classes.sandstorm
        local ledges=names[#names]=="Rail" and #names-1 or #names
        local spills=names[1]~="Sill" and names[1]~="Rail"
        assert((sand and #sand or 0)==ledges and #air==#names+(spills and 1 or 0),key)
        for i,bank in ipairs(sand or {}) do
            local b,t=bank.texture,air[i].texture
            assert(b.sublevel<t.sublevel and b.x==t.x and b.y==t.y and b.w==t.w and b.h==t.h)
            assert(#bank.phases==8 and #bank.thaw==8 and not bank.loop)
            for stage=1,8 do
                assert(bank.phases[stage]~=bank.thaw[stage])
                for _,wet in ipairs({false,true}) do
                    assert(not view:setClass("sand",stage/8,0,wet))
                    assert(bank.shown and bank.path==(wet and bank.thaw[stage] or bank.phases[stage]))
                    artwork(bank.path,names[i])
                end
            end
        end
        for i,name in ipairs(names) do
            local wind=air[i]
            assert(#wind.phases==3 and wind.loop.byAmount and not wind.frameSeconds)
            assert((wind.loop.support=="sand")==(name=="Rail"),name)
            assert(wind.book.frames==(name=="Rail" and 32 or 16))
            local book=wind.repeatGroup
            local plays=book.plays
            for stage=1,3 do
                assert(not view:setClass("sandstorm",stage/3,stage,false,false,true))
                assert(wind.shown and wind.path==wind.phases[stage])
                assert(book.playing and book.looping=="REPEAT" and not book.scripts.OnUpdate)
                assert(book.plays==plays+1,"density changes restarted the storm")
                artwork(wind.path,name)
            end
            assert(not view:setClass("sandstorm",1,4,true,false,true))
            assert(wind.path==wind.thaw[3] and wind.path~=wind.phases[3] and book.plays==plays+1)
            artwork(wind.path,name)
            if not spills then
                view:setClass("sandstorm",1,4,true,false,true,nil,nil,nil,{sandWest=true})
                assert(wind.path==wind.thaw[3] and book:IsReverse()==(name=="Sill"),key.." "..name)
            end
            view:clearClass("sandstorm")
            assert(not wind.shown and not book.playing)
            if ledges>0 then assert(sand[1].shown) end
        end
        if spills then checkSpill(view,names[1]) end
        view:bind(nil)
    end
    return id
end

inspect("player",PlayerFrame.PlayerFrameContainer.FrameTexture,{"Player"})
local target=TargetFrame.TargetFrameContainer
inspect("target",target.FrameTexture,{"Target"})
inspect("minimap",MinimapCompassTexture,{"Ring"})
inspect("minimapHeader",MinimapCluster.ZoneTextButton.StateTexture,{"Header"})
local header=ObjectiveTrackerFrame.Header.Background
assert(inspect("tracker",header,{"Tracker"})==layout.."-C60")
metadata.file=5320671
assert(inspect("tracker",header,{"Tracker"})==layout)

local function visible(panel,name)
    for _,texture in ipairs(panel.textures) do
        if texture.shown and texture.path:find("Sand/"..name,1,true) then return texture end
    end
end
-- Only falling grains reach auras, casts and the target of target. The
-- bank and the airborne FlipBook must survive changes to the lower edge.
C.command("test day sandstorm heavy")
C.run(40,30)
local panel
for _,g in ipairs(groups) do if g.texture.owner.parent==target then panel=g.texture.owner end end
local bank=assert(visible(panel,"TargetD02"))
local storm=assert(visible(panel,"TargetD01"))
local spill=assert(visible(panel,"TargetD01Spill"))
assert(storm~=spill)
local wind
for _,g in ipairs(groups) do if g.texture==storm and g.FlipBook then wind=g end end
local starts=wind.plays
local function checkFoot(busy)
    C.run(.3,60)
    assert(bank.shown and storm.shown and wind.playing and wind.plays==starts,
        "target foot hid or restarted airborne sand")
    assert(spill.shown==not busy,"falling sand crossed an occupied target foot or failed to resume")
end
local auras=TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras
auras:SetSize(87,18)
checkFoot(true)
auras:SetSize(1,1)
checkFoot(false)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
for _,region in ipairs({TargetFrame.spellbar,TargetFrame.totFrame}) do
    region:SetShown(true)
    checkFoot(true)
    region:SetShown(false)
    checkFoot(false)
end
C.combat=false
C.event("PLAYER_REGEN_ENABLED")

C,A,groups=dofile("tests/fixtures/primary_chat_fixture.lua")(6257)
inspect("chat",ChatFrame1,{"Sill","Rail"})
inspect("chat10",ChatFrame10RightTexture,{"Rail"})
C.command("test day sandstorm heavy")
C.run(40,30)
local chat,floating=C.primaryPanel(),C.chatPanel(ChatFrame10)
local settled=assert(visible(chat,"SillD02")).path
C.command("simulation 0")
local function noRailDeposit()
    for _,p in ipairs({chat,floating}) do
        assert(not visible(p,"RailD02") and not visible(p,"RailD03"),"sand stuck to an upright rail")
    end
end
local function checkFocus(focus)
    C.run(.3,60)
    noRailDeposit()
    local sill=assert(visible(chat,"SillD02"))
    assert(sill.path==settled,"focus changed the deposit")
    assert(sill.relative=="TOPLEFT" and sill.y>=sill.h and sill.x>=6 and sill.x+sill.w<=ChatFrame1.w-5)
    assert((visible(chat,"SillD01")==nil)==(chat==focus))
    for _,p in ipairs({chat,floating}) do
        local air=visible(p,"RailD01")
        assert((air~=nil)==(p==chat and p~=focus),"a falling stream needs an exposed sill and an idle rail")
        if air and p==chat then
            assert(air.relative=="TOPRIGHT" and air.x>9 and air.y<0 and air.h-air.y<ChatFrame1.h-27)
        end
    end
    for _,g in ipairs(groups) do assert(g.texture.owner~=focus or not g.playing) end
end
checkFocus()
C.focus(ChatFrame1,true)
checkFocus(chat)
C.focus(ChatFrame1,false)
C.focus(ChatFrame10,true)
checkFocus(floating)
C.focus(ChatFrame10,false)
checkFocus()

-- A settled storm must keep its native clocks running through a steady hold.
local books={}
for _,g in ipairs(groups) do
    if g.playing and g.texture.path:find("Sand/",1,true) then
        books[#books+1]={group=g,starts=g.plays}
    end
end
assert(#books==2,"only the primary chat has a sill feeding its rail")
C.run(3,60)
for _,b in ipairs(books) do assert(b.group.playing and b.group.plays==b.starts) end
C.command("simulation 100")
C.command("test day rain heavy")
C.run(8,30)
assert(visible(chat,"SillD03") and not visible(chat,"RailD01") and not visible(floating,"RailD01"))
noRailDeposit()

print("Sand settles on ledges, washes off in rain and falls from the chat sill only when unfocused.")
