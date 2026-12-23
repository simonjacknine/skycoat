local C,A,groups,reads,bounds=dofile("tests/chat_winter_fixture.lua")(8471)
function ChatFrame10:DoesClipChildren() return self.clip==true end
function ChatFrame10:SetClipsChildren(value) self.clip=value end
local docked,floating="Blizzard-Chat-Docked","Blizzard-Chat-Undocked"
for i,key in ipairs(A.chatWindowKeys) do
    for _,id in ipairs({docked,floating}) do
        assert(A.hasWeatherProfile(key,id) and A.hasWeatherProfile(key,id.."-Typing"),
            "missing winter rail for ChatFrame"..i.." "..id)
    end
end
local function check(key,owner,id,height,typing)
    local host,anchor,p,w,h,layout=A.resolveWeatherProfile(key)
    assert(host==owner and anchor==_G[owner:GetName().."RightTexture"] and layout==id,key.." "..id)
    assert(w==16 and h==height and p.width==16 and p.height==171)
    assert(#p.layers==(typing and 3 or 17)) -- Only the three winter deposits stay on this vertical edge.
    for _,row in ipairs(p.layers) do
        assert(row.point=="TOPLEFT" and row.relativePoint=="TOPLEFT")
        assert(row.x>6 and row.x+row.width<=16 and row.y<0 and (row.height-row.y)*h/171<h-27)
        assert(row.class~="sand","an upright chat rail cannot collect sand")
        if row.class=="snow" then
            assert(#row.phases==9 and #row.thaw==9 and row.thaw[9]==row.phases[9])
        elseif row.class=="ice" then assert(#row.phases==4)
        elseif row.class=="icefringe" then assert(#row.phases==7)
        else
            assert(not typing and row.loop and not row.frameSeconds and not row.fall)
            if row.class=="snowslide" then assert(row.loop.byAmount and #row.phases==3) end
            if row.class=="snowdrift" then
                assert(#row.phases==3 and row.phases[1]:find("Gusts\\ChatW02",1,true))
            end
        end
    end
    return p
end
local base=check("chat",ChatFrame1,docked,171)
-- FCF_SetWindowAlpha can fade the entire stock border while the selected
-- scrolling message frame is still fully visible. Keep the outside rail.
ChatFrame1Background:SetAlpha(0)
ChatFrame1RightTexture:SetAlpha(0)
assert(A.resolveWeatherProfile("chat"),"the chat background opacity must not disable weather")
ChatFrame1RightTexture:SetAlpha(.4)
ChatFrame1Background:SetAlpha(.4)
-- Studio exports file IDs. A stock texture may have no path in the client.
for region,id in pairs({[ChatFrame1Background]=130937,[ChatFrame1RightTexture]=374190,
    [ChatFrame1TopRightTexture]=374189,[ChatFrame1BottomRightTexture]=374189}) do
    region.path=nil
    region.fileID=id
    function region:GetTextureFileID() return self.fileID end
end
assert(A.resolveWeatherProfile("chat"),"the measured stock texture IDs must bind without a file path")
ChatFrame1RightTexture.path=""
assert(A.resolveWeatherProfile("chat"),"empty texture path should fall back to the measured file ID")
ChatFrame1RightTexture.path="interface/chatframe/ui-chatframe-borderleft.blp"
assert(A.resolveWeatherProfile("chat"),"stock texture path separators")
ChatFrame1RightTexture.path=nil
ChatFrame1RightTexture.fileID=374189
assert(not A.resolveWeatherProfile("chat"),"a corner file cannot be used as a right border")
ChatFrame1RightTexture.fileID=374190
check("chat10",ChatFrame10,floating,241)
assert(not A.resolveWeatherProfile("chat2"))
for _,s in ipairs({.75,1}) do
    UIParent.scale=s
    for _,size in ipairs({{250,120},{800,800},{310,240}}) do
        ChatFrame10:layout(610,160,size[1],size[2])
        check("chat10",ChatFrame10,floating,size[2]+1)
    end
end
local view=A.newProfilePlayback()
local probe=C.native(UIParent,"Frame",90,90,16,171)
assert(view:bind(probe,probe,base,16,171,nil,1))
assert(view.classes.snow and view.classes.ice and view.classes.snowfall)
assert(not view.classes.snowslide and not view.classes.snowdrift)
view:bind(nil)
local driver=A.profileRenderer
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
local function painted(owner,id)
    for _,t in ipairs(C.chatPanel(owner).textures) do
        if t.shown and t.path:find(id,1,true) then return t end
    end
end
local function loops(owner,expected)
    local n=0
    for _,g in ipairs(groups) do
        if g.texture.owner.parent==owner and g.playing and g.looping=="NONE" then
            assert(g.texture.path=="IceWind/Chat" and g.FlipBook.frames==32)
        elseif g.texture.owner.parent==owner and g.playing then
            assert(g.FlipBook and g.looping=="REPEAT")
            n=n+1
        end
    end
    assert(n==expected,owner:GetName().." running books "..n.." expected "..expected)
end
for _,owner in ipairs({ChatFrame1,ChatFrame10}) do
    local panel=C.chatPanel(owner)
    assert(not panel.mouse and not panel.wheel and panel.ignoreInLayout)
    assert(painted(owner,"S02Full") and painted(owner,"I01Full"))
    assert(painted(owner,"Fog/ChatH02"))
    loops(owner,4)
end
ChatFrame1RightTexture:SetAlpha(0)
ChatFrame1Background:SetAlpha(0)
C.run(.3,60)
assert(driver:isBound("chat") and painted(ChatFrame1,"S02Full"))
local dry=A.newWeatherState(38)
dry.surfaceC,dry.kind,dry.frost=-12,"clear",1
driver:update(dry,240,240,true,1)
assert(painted(ChatFrame1,"I01Full") and painted(ChatFrame1,"I03Full") and not painted(ChatFrame1,"S02"))
local geometry,writes,was=reads.geometry,0,A.countBenchmark
A.countBenchmark=function(name)
    if name=="Profile playback updates" or name=="Profile texture assignments" then writes=writes+1 end
end
for i=1,1200 do driver:update(dry,240+i/60,240+i/60,true,1) end
A.countBenchmark=was
assert(writes==0 and reads.geometry==geometry and reads.content==0,"stable chat frost performed work")
ChatFrame1:SetAlpha(0)
C.run(.3,60)
assert(not driver:isBound("chat"),"a hidden chat window must release the rail")
ChatFrame1:SetAlpha(1)
C.run(.3,60)
assert(driver:isBound("chat") and painted(ChatFrame1,"S02Full"))
ChatFrame1Background:SetAlpha(.4)
ChatFrame1RightTexture:SetAlpha(.4)
C.run(.3,60)
local count=reads.geometry
C.run(20,60)
assert(reads.geometry==count and reads.content==0,"no layout queries or private content reads in playback")
for i,owner in ipairs({ChatFrame1,ChatFrame10}) do
    local key,id=i==1 and "chat" or "chat10",i==1 and docked or floating
    C.focus(owner,true)
    C.run(.25,60)
    assert(driver:boundLayout(key)==id.."-Typing")
    check(key,owner,id.."-Typing",i==1 and 171 or 241,true)
    assert(painted(owner,"S02Full") and painted(owner,"I01Full"))
    loops(owner,0)
    loops(i==1 and ChatFrame10 or ChatFrame1,4)
    C.focus(owner,false)
    C.run(.25,60)
    assert(driver:boundLayout(key)==id)
    loops(owner,4)
end
C.command("speed 0")
loops(ChatFrame1,0)
C.command("speed 100")
loops(ChatFrame1,4)
GENERAL_CHAT_DOCK.selected=ChatFrame2
C.layout("UPDATE_CHAT_WINDOWS")
C.run(.25,60)
assert(not driver:isBound("chat") and driver:isBound("chat2"))
check("chat2",ChatFrame2,docked,145)
assert(painted(ChatFrame2,"S02Full"))
loops(ChatFrame1,0)
-- Scroll controls that leave their normal position must suppress the entire rail.
bounds(ChatFrame10.ScrollBar,920,186,16,214)
ChatFrame10.ScrollBar:fire("OnSizeChanged")
C.run(.25,60)
assert(not driver:isBound("chat10") and driver:isBound("chat2"))
ChatFrame10:layout(610,160,250,120)
ChatFrame10:fire("OnSizeChanged")
C.run(.25,60)
assert(math.abs(painted(ChatFrame10,"S02Full").h-base.layers[2].height*121/171)<.001)
ChatFrame10RightTexture:SetAlpha(0)
C.run(.25,60)
assert(not driver:isBound("chat10"))
ChatFrame10RightTexture:SetAlpha(.4)
C.run(.25,60)
assert(driver:isBound("chat10"))
A.setProfileClassEnabled("snow",false)
C.run(.25,60)
assert(not painted(ChatFrame10,"S02") and painted(ChatFrame10,"I01"))
loops(ChatFrame10,2)
A.setProfileClassEnabled("snow",true)
C.command("weather clear")
C.run(65,30)
loops(ChatFrame10,0)
C.focus(ChatFrame10,true)
C.command("simulation 0")
C.command("temperature mild")
C.run(10,30)
assert(painted(ChatFrame10,"S02Full"))
C.command("simulation 100")
local thaw=false
for i=1,240 do
    C.run(.5,30)
    if painted(ChatFrame10,"R05Thaw") then thaw=true end
    if A.runtime.sim.snow==0 then break end
end
C.run(.25,60)
assert(thaw and not painted(ChatFrame10,"R05") and not painted(ChatFrame10,"S02"))
-- The outside of a clipping scrolling frame must draw in UIParent space.
local panel=C.chatPanel(ChatFrame10)
ChatFrame10:SetClipsChildren(true)
C.run(.3,60)
assert(panel.parent==UIParent and panel.anchor==ChatFrame10RightTexture,"chat clips its own exterior weather")
check("chat10",ChatFrame10,floating.."-Typing-Exterior",121,true)
local liquid=A.newWeatherState(37)
liquid.kind,liquid.wet,liquid.rain,liquid.surfaceC="rain",1,1,16
driver:update(liquid,400,400,true,1)
local film,stream=false,false
for _,t in ipairs(panel.textures) do
    if t.shown then
        film=film or t.path:find("RailR03",1,true)
        stream=stream or t.path:find("RailR01",1,true)
    end
end
assert(not film and not stream,"typing must clear all water on the vertical rail")
ChatFrame10:SetAlpha(.6)
assert(panel:GetAlpha()==.6)
ChatFrame10:SetAlpha(1)
ChatFrame10:SetClipsChildren(false)
C.focus(ChatFrame10,false)
C.run(.3,60)
assert(panel.parent==ChatFrame10)
driver:update(liquid,401,401,true,1)
assert(painted(ChatFrame10,"Rain/RailR01") and painted(ChatFrame10,"Rain/RailR03"))
assert(painted(ChatFrame10,"Rain/RailR04") and not painted(ChatFrame10,"Rain/RailW02"))
liquid.kind,liquid.charge="storm",1
driver:update(liquid,402,402,true,1)
assert(painted(ChatFrame10,"Rain/RailW02"))
C.command("module chat off")
C.run(.25,60)
assert(not driver:isBound("chat2") and not driver:isBound("chat10") and reads.content==0)
