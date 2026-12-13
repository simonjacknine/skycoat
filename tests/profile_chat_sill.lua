local C,A,groups,reads,bounds=dofile("tests/chat_winter_fixture.lua")(8471)
local chat=ChatFrame1
local sill=C.native(chat,"Texture",0,0,1,1)
ChatFrame1BottomTexture=sill
function sill:GetTextureFileID() return 374191 end
function sill:GetAtlas() end
bounds(sill,102,90,439,16)
local function resolve()
    local owner,anchor,p,w,h,id=A.resolveWeatherProfile("chat")
    assert(owner==chat and anchor==sill and w==439 and h==16 and p.detached and id:find("Sill"),"native lower chat edge missing")
    local found={}
    for _,r in ipairs(p.layers) do
        if r.y<0 then
            assert(r.x>=4 and r.x+r.width<=w-16 and r.y<=-6 and r.height-r.y<16)
            found[r.class]=true
        else found.side=true end
    end
    assert(found.snow and found.ice and found.snowfall and found.icefringe and found.rain)
    return found
end
assert(resolve().side,"both exposed edges should draw together")
chat:layout(100,100,250,120)
bounds(sill,102,90,259,16)
local narrow=select(3,A.resolveWeatherProfile("chat"))
assert(narrow and narrow.layers[1].width==239)
chat:layout(100,100,430,170)
bounds(sill,102,90,439,16)
ChatFrame1RightTexture.visible=false
assert(not resolve().side,"hiding the vertical trim must leave the separate lower edge")
ChatFrame1RightTexture.GetVertTile=nil
GENERAL_CHAT_DOCK.overflowButton.list=nil
local scroll=chat.ScrollToBottomButton
scroll.visible=false
assert(not resolve().side,"hidden controls should not prevent a free lower edge")
chat.ScrollToBottomButton=nil
assert(not resolve().side,"the lower edge should survive an absent scroll control")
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
for _,f in ipairs(C.frames) do if f.anchor==sill then panel=f end end
assert(panel and panel.parent==UIParent and not panel.mouse)
local found={}
for _,t in ipairs(panel.textures) do if t.shown then found[t.path:match("/([^/]+)$")]=true end end
assert(found.SillS01 and found.RailI01Full and found.RailS02Full,"weather did not reach independent sill")
local n=reads.geometry
C.run(3,60)
assert(reads.content==0 and reads.geometry==n)
C.focus(chat,true)
C.run(.3,60)
assert(not A.profileRenderer:isBound("chat"),"sill must leave the input clear when no side is available")
C.focus(chat,false)
C.run(.3,60)
assert(A.profileRenderer:isBound("chat"))
bounds(chat.ResizeButton,300,90,16,16)
assert(not A.resolveWeatherProfile("chat"),"never draw through the grip")
bounds(chat.ResizeButton,529,94,16,16)
GENERAL_CHAT_DOCK.selected=ChatFrame2
assert(not A.resolveWeatherProfile("chat"),"hidden tab")
GENERAL_CHAT_DOCK.selected=chat
sill.forbidden=true
assert(not A.resolveWeatherProfile("chat"),"inaccessible sill")
print("Independent stock chat sill follows dock selection and protects typing.")
