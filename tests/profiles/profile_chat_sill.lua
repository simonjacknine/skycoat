local C,A,groups,reads,bounds=dofile("tests/fixtures/chat_winter_fixture.lua")(8471)
local chat=ChatFrame1
local rim=C.native(chat,"Texture",0,0,1,1)
ChatFrame1TopTexture=rim
function rim:GetTextureFileID() return 374191 end
function rim:GetAtlas() end
bounds(rim,102,261,439,16)
local function resolve()
    local owner,anchor,p,w,h,id=A.resolveWeatherProfile("chat")
    assert(owner==chat and anchor==chat and w==430 and h==170 and p.detached and id:find("Top"),"native upper chat edge missing")
    local found={}
    for _,r in ipairs(p.layers) do
        if r.relativePoint=="TOPLEFT" then
            assert(r.x>=6 and r.x+r.width<=w-5 and r.y<=32 and r.y-r.height>=0)
            found[r.class]=true
        else found.side=true end
    end
    assert(found.snow and found.ice and found.snowfall and found.icefringe and found.rain and found.fog)
    return found
end
assert(resolve().side,"both exposed edges should draw together")
chat:layout(100,100,250,120)
bounds(rim,102,211,259,16)
local narrow=select(3,A.resolveWeatherProfile("chat"))
assert(narrow and narrow.layers[1].width==239)
chat:layout(100,100,430,170)
bounds(rim,102,261,439,16)
ChatFrame1RightTexture.visible=false
assert(not resolve().side,"hiding the vertical trim must leave the separate upper edge")
ChatFrame1RightTexture.GetVertTile=nil
GENERAL_CHAT_DOCK.overflowButton.list=nil
local scroll=chat.ScrollToBottomButton
scroll.visible=false
assert(not resolve().side,"hidden controls should not prevent a free upper edge")
chat.ScrollToBottomButton=nil
assert(not resolve().side,"the upper edge should survive an absent scroll control")
chat.ScrollToBottomButton=scroll
scroll.visible=true
scroll.forbidden=true
assert(not A.resolveWeatherProfile("chat"),"a protected control is not an absent control")
scroll.forbidden=false
C.layout("UPDATE_CHAT_WINDOWS")
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
local panel
for _,f in ipairs(C.frames) do if f.anchor==chat then panel=f end end
assert(panel and panel.parent==UIParent and not panel.mouse)
local found={}
for _,t in ipairs(panel.textures) do if t.shown then found[t.path:match("/([^/]+)$")]=true end end
assert(found.SillS01 and found.SillH02 and found.RailI01Full and found.RailS02Full,"weather did not reach independent rim")
local n=reads.geometry
C.run(3,60)
assert(reads.content==0 and reads.geometry==n)
C.focus(chat,true)
C.run(.3,60)
assert(A.profileRenderer:isBound("chat"),"the upper rim can stay with the editor below")
for _,g in ipairs(groups) do assert(g.texture.owner~=panel or not g.playing) end
C.focus(chat,false)
C.run(.3,60)
assert(A.profileRenderer:isBound("chat"))
bounds(chat.ResizeButton,300,270,16,16)
assert(not A.resolveWeatherProfile("chat"),"never draw through the grip")
bounds(chat.ResizeButton,529,94,16,16)
GENERAL_CHAT_DOCK.selected=ChatFrame2
assert(not A.resolveWeatherProfile("chat"),"hidden tab")
GENERAL_CHAT_DOCK.selected=chat
rim.forbidden=true
assert(not A.resolveWeatherProfile("chat"),"inaccessible rim")
print("Independent stock chat rim follows dock selection and protects typing.")
