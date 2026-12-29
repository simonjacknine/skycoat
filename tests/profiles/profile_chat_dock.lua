local C,A,groups,reads,bounds=dofile("tests/fixtures/primary_chat_fixture.lua")(8471)
local driver=A.profileRenderer
local chat=ChatFrame1
C.command("test 19:30 snow heavy")
C.run(110,30)
local panel=C.primaryPanel()
assert(not panel.mouse and not panel.wheel)
local function edges(moving,right)
    local header,rail,flakes=false,false,false
    for _,t in ipairs(panel.textures) do
        if t.shown then
            if t.relative=="TOPLEFT" then
                assert(t.y<=32 and t.y-t.h>=0 and t.x>=6 and t.x+t.w<=chat.w-5)
                if t.path:find("Tracker/RailS02",1,true) then
                    assert(math.abs(t.y-15)<.01 and math.abs(t.h-14.4)<.01,"snow moved with chat height")
                end
                header=header or t.path:find("Tracker/RailS02",1,true)
            else
                assert(t.relative=="TOPRIGHT" and t.x>=10 and t.x+t.w<=19 and t.y<=-1)
                rail=rail or t.path:find("Chat/RailS02",1,true)
            end
        end
    end
    for _,g in ipairs(groups) do
        if g.texture.owner==panel and g.playing and g.texture.path:find("SillS01",1,true) then flakes=true end
    end
    assert(header and not not rail==right and flakes==moving,"wrong visible dock edges")
end
edges(true,true)
-- Tabs and chat controls remain above the artwork, even when the host
-- has been promoted. Never change the tabs' own level or input flags.
chat.strata="MEDIUM"
ChatFrame1Tab.strata,ChatFrame2Tab.strata="LOW","LOW"
ChatFrame1Tab.level,ChatFrame2Tab.level=3,4
C.layout("UPDATE_CHAT_WINDOWS")
C.run(.3,60)
assert(panel:GetFrameStrata()=="LOW" and panel:GetFrameLevel()<3)
assert(ChatFrame1Tab.level==3 and ChatFrame2Tab.level==4)
assert(not panel.mouse and not panel.wheel)
-- The main dock must keep its free edges even if GetID is unavailable.
local oldID=chat.GetID
chat.GetID=function() error("ID not exposed") end
assert(select(3,A.resolveWeatherProfile("chat")).docked)
chat.GetID=oldID
-- FCF_SetFullScreenFrame can reparent the native dock, chat and editor.
-- The dock's primary and selected references still identify the main chat.
local host=C.native(UIParent,"Frame",0,0,1100,700)
local edit=chat.editBox
chat.parent,GENERAL_CHAT_DOCK.parent,edit.parent=host,host,host
edit.chatFrame=UIParent
local getID=chat.GetID
chat.GetID=function() return 0 end
C.layout("UPDATE_CHAT_WINDOWS")
C.run(.3,60)
assert(driver:isBound("chat"),A.chatLayoutStatus.chat)
edges(true,true)
chat.GetID=getID
chat.parent,GENERAL_CHAT_DOCK.parent,edit.parent=UIParent,UIParent,UIParent
C.layout("UPDATE_CHAT_WINDOWS")
C.run(.3,60)
local n=reads.geometry
C.run(2,60)
assert(reads.geometry==n and reads.content==0)
C.focus(chat,true)
C.run(.3,60)
edges(false,true)
C.focus(chat,false)
-- The enlarged chat in the 4K capture keeps its messages near the bottom.
-- Leave that edge clear even with a visible stock bottom texture.
ChatFrame1BottomTexture=C.native(chat,"Texture",0,0,1,1)
function ChatFrame1BottomTexture:GetTextureFileID() return 374191 end
bounds(ChatFrame1BottomTexture,102,90,439,16)
chat:layout(100,100,430,500)
chat:fire("OnSizeChanged")
C.run(.3,60)
edges(true,true)
chat:layout(60,40,325,140)
chat:fire("OnSizeChanged")
C.run(.3,60)
edges(true,true)
bounds(chat.ScrollBar,387,40,22,140)
chat.ScrollBar:fire("OnSizeChanged")
C.run(.3,60)
edges(true,false)
GENERAL_CHAT_DOCK.selected=ChatFrame2
local logTop=C.native(ChatFrame2,"Texture",0,0,1,1)
ChatFrame2TopTexture=logTop
function logTop:GetTextureFileID() return 374191 end
bounds(logTop,102,235,439,16)
C.layout("UPDATE_CHAT_WINDOWS")
C.run(.3,60)
assert(not driver:isBound("chat") and driver:isBound("chat2"))
local _,anchor,log=A.resolveWeatherProfile("chat2")
assert(anchor==ChatFrame2 and log.chatHeader and log.base.offset==24)
for _,row in ipairs(log.layers) do
    if row.relativePoint=="TOPLEFT" then assert(row.y-row.height>=24,"painted on a log filter") end
end
GENERAL_CHAT_DOCK.selected=chat
chat.minimized=true
assert(not A.resolveWeatherProfile("chat"))
chat.minimized=false
chat.visible=false
assert(not A.resolveWeatherProfile("chat"))
assert(reads.content==0)
print("Default dock uses the message frame even with no visible chat border textures.")
