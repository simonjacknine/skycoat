-- The inspector is opt-in. Simulate only its private edit box and mouse APIs.
local C=dofile("tests/client.lua")
local create,edit,focus,reads=CreateFrame,nil,nil,0
function CreateFrame(kind,name,parent,...)
    if kind~="EditBox" then return create(kind,name,parent,...) end
    assert(not edit and not C.combat and not name and parent==UIParent)
    edit=create("Frame",name,parent,...)
    function edit:SetAutoFocus(enabled) assert(not enabled) end
    function edit:SetFontObject(font) assert(font==ChatFontNormal) end
    function edit:SetFocus() self.focused=true end
    function edit:ClearFocus()
        if not self.focused then return end
        self.focused,self.highlighted=false,false
        self.scripts.OnEditFocusLost(self)
    end
    function edit:HighlightText() assert(self.focused); self.highlighted=true end
    return edit
end
ChatFontNormal={}
function GetMouseFoci()
    reads=reads+1
    return {focus,UIParent}
end
function GetMouseFocus() error("Modern API takes precedence") end
function UIParent:GetName() return "UIParent" end
local panel=C.native(UIParent,"Frame",0,0,320,84)
function panel:GetName() return "MyUI_HUD" end
local frame=C.native(panel,"Button",0,0,198.5,71)
function frame:GetName() return "MyUI_Player" end
frame.scale,frame.level=.75,12
focus=frame
local A=C.load()
C.command("help")
assert(table.concat(C.messages):find("/skycoat inspect",1,true))
assert(not edit and reads==0)
C.combat=true
C.command("inspect")
assert(not edit and reads==0 and C.messages[#C.messages]:find("outside combat",1,true))
C.combat=false
local before=#C.messages
C.command("inspect")
assert(edit and edit:IsVisible() and edit.focused and edit.highlighted)
assert(edit.text=='{"frame":"MyUI_Player","parents":["MyUI_HUD","UIParent"],"truncated":false,"width":198.5,"height":71,"effectiveScale":0.75,"strata":"LOW","level":12}')
assert(#C.messages==before and not SkycoatDB.inspect)
C.run(1,60)
assert(reads==1 and not edit.scripts.OnUpdate)
edit.scripts.OnEscapePressed(edit)
assert(not edit:IsShown() and edit.text=="" and not edit.focused and not next(edit.events))
-- Avoid disclosing even the first name if the list itself is restricted.
function canaccesstable(t) return t[1]~=frame end
C.command("inspect")
assert(not edit:IsShown())
canaccesstable=nil
local chain=frame
for i=1,14 do
    chain=C.native(chain,"Frame",0,0,50,12)
    function chain:GetName() return "Element"..i end
end
focus=chain
C.command("inspect")
assert(edit.text:find('"parents":["Element13"',1,true))
assert(edit.text:find('"Element2"],"truncated":true',1,true))
edit:ClearFocus()
assert(not edit:IsShown() and edit.text=="")
focus=frame

-- A private name, restricted value or bad parent chain must not leak into JSON.
function frame:GetName() return '|Hplayer:Private|h"Name"|h' end
function panel:GetName() return nil end
panel.parent=frame
function issecretvalue(value) return value==198.5 end
frame.h=0/0
C.command("inspect")
assert(edit.text=='{"frame":null,"parents":[null],"truncated":true,"width":null,"height":null,"effectiveScale":0.75,"strata":"LOW","level":12}')
issecretvalue=nil
panel.forbidden=true
function panel:GetName() error("Parent is forbidden") end
C.command("inspect")
assert(edit.text:find('"parents":[],"truncated":true',1,true))
frame.forbidden=true
C.command("inspect")
assert(not edit:IsShown() and edit.text=="")
frame.forbidden=false
function frame:GetName() error("Private failure") end
C.command("inspect")
assert(not edit:IsShown() and not table.concat(C.messages):find("Private",1,true))

-- Old clients expose a single focus. Never reopen on a different mouse target.
GetMouseFoci=nil
function GetMouseFocus() return focus end
function frame:GetName() return "LegacyFrame" end
C.command("inspect")
assert(edit:IsShown() and edit.text:find('"frame":"LegacyFrame"',1,true))
C.event("PLAYER_REGEN_DISABLED")
assert(A.runtime.combat and not edit:IsShown() and edit.text=="")
C.command("inspect")
assert(not edit:IsShown())
C.event("PLAYER_REGEN_ENABLED")
assert(not edit:IsShown())
focus=UIParent
C.command("inspect")
assert(not edit:IsShown())
GetMouseFocus=nil
C.command("inspect")
assert(not edit:IsShown())
