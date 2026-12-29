-- The primary dock uses a locked frame, a separate edit box and the
-- MinimalScrollBar from FloatingChatFrame_UpdateBackgroundAnchors.
local C,A,groups,reads,bounds=dofile("tests/fixtures/chat_winter_fixture.lua")(8471)
local chat,bar=ChatFrame1,ChatFrame1.ScrollBar
chat.AddMessage=DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME=chat
GENERAL_CHAT_DOCK.primary=chat
chat.isStaticDocked=true
chat.ResizeButton.visible=false
UIParent.scale=.64
local rim=C.native(chat,"Texture",0,0,1,1)
ChatFrame1TopTexture=rim
function rim:GetTextureFileID() return 374191 end
bounds(rim,102,261,439,16)
chat.Background.alpha,ChatFrame1RightTexture.alpha,rim.alpha=0,0,0
local rect=bar.GetRect
function bar:GetRect() return nil,nil,nil,nil end
function bar:GetNumPoints() return 2 end
local offset=0
function bar:GetPoint(i)
    if i==1 then return "TOPLEFT",chat,"TOPRIGHT",offset,0 end
    return "BOTTOMLEFT",chat.ScrollToBottomButton,"TOPLEFT",0,2
end
local function both()
    local owner,anchor,profile,w,h,id=A.resolveWeatherProfile("chat")
    assert(owner==chat and anchor==chat and profile.detached and id:find("Top%-Right"),
        "missing weather on the stock dock: "..tostring(A.chatLayoutStatus.chat))
end
both()
-- A width alone can be missing while the other coordinates have settled.
function bar:GetRect() return 530,126,nil,144 end
both()
function bar:GetRect() return 300,126,nil,144 end
assert(not A.resolveWeatherProfile("chat"),"contradictory position must block the fallback")
function bar:GetRect() return nil,nil,nil,nil end
offset=-45
assert(not A.resolveWeatherProfile("chat"),"unmeasured moved scrollbar is not stock")
offset=0
bar.forbidden=true
assert(not A.resolveWeatherProfile("chat"),"forbidden scrollbar is not an absent rectangle")
bar.forbidden=false
local secret={}
issecretvalue=function(value) return rawequal(value,secret) end
function bar:GetRect() return secret,nil,nil,nil end
assert(not A.resolveWeatherProfile("chat"),"restricted bounds must not trigger the stock fallback")
bar.GetRect=rect
bounds(bar,200,265,12,40)
assert(not select(3,A.resolveWeatherProfile("chat")).chatHeader,"a measured obstruction must block the rim")
chat:layout(100,100,430,170)
function bar:GetRect() return nil,nil,nil,nil end
rim.atlas=""
both()
rim.atlas="Custom-Skin"
assert(not select(3,A.resolveWeatherProfile("chat")).chatHeader,"a custom top atlas is not a stock rim")
rim.atlas=nil
-- Same fallback as the native Studio export when the ID getter is empty.
function rim:GetTextureFileID() return 0 end
function rim:GetTexture() return 374191 end
both()
-- A faded decoration can lose its file and bounds before the message
-- frame or the scroll controls disappear.
local getTopRect=rim.GetRect
function rim:GetTexture() return nil end
function rim:GetRect() return nil,nil,nil,nil end
both()
function rim:GetTexture() return 374191 end
rim.GetRect=getTopRect
-- FloatingChatFrame_UpdateBackgroundAnchors reserves 7 instead of 15
-- units on the right when no scroll bar was created.
chat.ScrollBar=nil
bounds(rim,102,261,431,16)
local owner,anchor,profile=A.resolveWeatherProfile("chat")
assert(owner==chat and anchor==chat and profile.base.width==431)
chat.ScrollBar=bar
assert(not select(3,A.resolveWeatherProfile("chat")).chatHeader,"the wrong border width must fail")
bounds(rim,102,261,439,16)
chat.editBox.chatFrame=ChatFrame2
assert(not A.resolveWeatherProfile("chat"),"never use another window's edit box")
chat.editBox.chatFrame=UIParent
both()
-- A closed input does not expose a focus state on every client.
local focus=chat.editBox.HasFocus
function chat.editBox:HasFocus() error("focus queried for hidden input") end
both()
chat.editBox.HasFocus=focus
-- A texture may reject the frame-only OnSizeChanged script altogether.
function rim:HookScript() error("script unsupported") end
function rim:HasScript(event)
    if event=="OnSizeChanged" then error("unknown script") end
    return false
end
both()
C.layout("UPDATE_CHAT_WINDOWS")
C.command("test 19:30 snow heavy")
C.run(110,30)
local driver=A.profileRenderer
assert(driver:isBound("chat") and driver:visibleRegionCount("chat")>0)
local seen={}
for _,g in ipairs(groups) do
    local panel=g.texture.owner
    if panel.anchor==chat and g.playing then
        assert(panel.parent==UIParent and not panel.mouse and not panel.wheel)
        seen[g.texture.path:match("/([^/]+)$")]=true
    end
end
assert(seen.SillS01 and seen.RailS01,"snowfall must be running on both free edges")
local geometry=reads.geometry
C.run(3,60)
assert(geometry==reads.geometry and reads.content==0)
C.command("status")
assert(table.concat(C.messages,"\n"):find("ChatFrame1 · Blizzard-Chat-Docked-Top-Right",1,true))
C.focus(chat,true)
assert(driver:boundLayout("chat"):find("Typing%-Top"))
C.focus(chat,false)
assert(driver:boundLayout("chat"):find("Top"))
GENERAL_CHAT_DOCK.selected=ChatFrame2
C.layout("UPDATE_CHAT_WINDOWS")
C.run(.3,60)
assert(not driver:isBound("chat"))
C.command("status")
assert(table.concat(C.messages,"\n"):find("ChatFrame1 · inactive dock tab",1,true))
GENERAL_CHAT_DOCK.selected=chat
bar.forbidden=true
C.layout("UPDATE_CHAT_WINDOWS")
C.run(.3,60)
C.command("status")
assert(table.concat(C.messages,"\n"):find("ChatFrame1 · ScrollBar unavailable",1,true))
print("Locked Forever dock plays both edges even while MinimalScrollBar has no layout rectangle.")
