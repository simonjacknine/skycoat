local C=dofile("tests/client.lua")
dofile("tests/native_flight_fixture.lua")()
local gamepad=false
InputUtil={IsGamepadUIEnabled=function() return gamepad end}
local A=C.load()
C.loadAddon("Skycoat_Palettes")
local P=A.profileRenderer
local function frame(parent,kind,w,h)
    local f=C.native(parent,kind or "Frame",450,300,w or 208,h or 68)
    f.signals={}
    function f:IsProtected() return true end
    function f:HookScript(event,fn)
        assert(not C.combat and not self.signals[event])
        self.signals[event]=fn
    end
    function f:emit(event) assert(self.signals[event],event)(self) end
    return f
end
local root=frame(UIParent)
GamepadMainActionBarFrame=root
GamepadActionBarEditFrame=frame(UIParent)
GamepadActionBarEditFrame.visible=false
GamepadSpellFlyout=frame(UIParent)
GamepadSpellFlyout.visible=false
GamepadPetActionFlyout=frame(UIParent)
GamepadPetActionFlyout.visible=false
GamepadPetSpellFlyout=frame(UIParent)
GamepadPetSpellFlyout.visible=false
local page=frame(root)
root.PageUnit=page
page.actionBars={}
-- Blizzard's ActionBarStyles.lua, in actionButtons order (left, top, right, bottom).
local expandedSlots={{-119,0,40},{-75,23,40},{-31,0,40},{-75,-23,40},
    {32,0,38},{70,23,38},{108,0,38},{70,-23,38}}
local compactSlots={{-92,0,32},{-58,17,32},{-24,0,32},{-58,-17,32},
    {25,0,30},{55,18,30},{85,0,30},{55,-18,30}}
local function size(bar,expanded)
    local slots=expanded and expandedSlots or compactSlots
    bar.w,bar.h=expanded and 266 or 208,expanded and 86 or 68
    for i,button in ipairs(bar.actionButtons) do
        local x,y,side=unpack(slots[i])
        for _,region in ipairs({button,button.NormalTexture,button.PushedTexture}) do
            region.x,region.y,region.w,region.h=bar.x+x,bar.y+y,side,side
        end
    end
end
local function makeBar(parent,expanded)
    local bar=frame(parent)
    bar.Left,bar.Right=frame(bar),frame(bar)
    bar.actionButtons={}
    for i=1,8 do
        local group=i<=4 and bar.Left or bar.Right
        local shape=i<=4 and "square" or "circle"
        local button=frame(group,"CheckButton")
        function button:IsPopupOpen() return self.popup end
        function button:GetPopup() return self.flyout or GamepadSpellFlyout end
        function button:GetButtonState() return self.state or "NORMAL" end
        local atlas="gamepad-actionbar-"..shape.."slot-border-"
        button.NormalTexture=C.native(button,"Texture",0,0,1,1,atlas.."normal")
        button.PushedTexture=C.native(button,"Texture",0,0,1,1,atlas.."pressed")
        button.PushedTexture.visible=false
        group["ActionButton"..((i-1)%4+1)]=button
        bar.actionButtons[i]=button
    end
    size(bar,expanded)
    return bar
end
for _,name in ipairs({"Top","Left","Right","Bottom"}) do
    local anchor=frame(page)
    page[name.."CenteredAnchor"]=anchor
    anchor.Bar=makeBar(anchor,name=="Top")
    page.actionBars[name:lower().."Bar"]=anchor.Bar
end
local top,left,right=page.actionBars.topBar,page.actionBars.leftBar,page.actionBars.rightBar
-- The native top bar hides the icons of static commands, leaving their rims.
for i=5,8 do
    local b=top.actionButtons[i]
    b.icon=C.native(b,"Texture",0,0,1,1)
    b.icon.alpha=0
end
-- The capture has a stance override in the right socket.
local stance=makeBar(page.RightCenteredAnchor)
page.TopCenteredAnchor.StanceBar=stance
page.actionBars.stanceBar=stance
right.visible=false
C.command("test 19:30 snow heavy")
C.run(80,20)
assert(not P:isBound("gamepadtop"))
gamepad=true
C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
C.run(.5,30)
local function snowSlot(t,slots)
    if not t.shown or not t.path then return end
    local cap=t.path:find("HeadS02",1,true)
    local circle=t.path:find("BBFPortrait/ArcS02",1,true)
    if not (cap or circle) then return end
    assert(t.relative=="CENTER")
    for i,slot in ipairs(slots) do
        local x,y,side=unpack(slot)
        if t.x==x and cap and i<=4 and math.abs(t.y-y-side/2)<=2 then
            assert(t.point=="BOTTOM" and t.w<=side)
            if i==4 then
                assert(t.y+t.h<slots[2][2]-side/2,"leave the upper button clear")
            else
                assert(t.y==y+side/2-1 and t.w==4*t.h,"preserve the original cap aspect ratio")
            end
            return i
        elseif t.x==x and t.y==y and circle and i>4 then
            assert(t.point=="CENTER" and t.w==t.h)
            assert(math.abs(t.w-side*4/3)<.001,"incorrect rim scale")
            return i
        end
    end
    error("Misplaced snow texture "..t.path)
end
local function check(key,bar,wide)
    assert(P:isBound(key),key.." missing")
    assert(P:boundLayout(key)=="Blizzard-Gamepad-DPad-"..(wide and 40 or 32))
    local slots=wide and expandedSlots or compactSlots
    for _,panel in ipairs(C.frames) do
        if panel.anchor==bar and panel:IsVisible() then
            assert(panel.parent==UIParent and not panel.mouse and not panel.wheel)
            assert(panel:GetEffectiveScale()==bar:GetEffectiveScale())
            local seen={}
            for _,t in ipairs(panel.textures) do
                local index=snowSlot(t,slots)
                if index then
                    assert(not seen[index],"duplicate snow on "..key.." "..t.path)
                    seen[index]=true
                end
            end
            if seen[1] then
                for i=1,8 do assert(seen[i],key.." missing snow on button "..i) end
                return
            end
        end
    end
    error("No visible panel for "..key)
end
-- Input handling can change the border art independently of the size.
local function press(button,down,swap)
    button.state=down and "PUSHED" or "NORMAL"
    button.NormalTexture.visible=not (down and swap)
    button.PushedTexture.visible=down and swap
    local offset=down and -2 or 2
    for _,part in ipairs({button,button.NormalTexture,button.PushedTexture}) do
        part.y=part.y+offset
        if part.w<=32 then part.w,part.h=part.w+2*offset,part.h+2*offset end
    end
end
check("gamepadtop",top,true)
check("gamepadleft",left,false)
check("gamepadbottom",page.actionBars.bottomBar,false)
check("gamepadstance",stance,false)
assert(not P:isBound("gamepadright"))
-- The same modifier transitions should reuse the two prepared panels
-- outside combat as well, even with a full set of weather animations.
local function activePanel(bar)
    for _,panel in ipairs(C.frames) do
        if panel.anchor==bar and panel:IsVisible() then
            for _,t in ipairs(panel.textures) do
                if t.shown then return panel end
            end
        end
    end
end
local first=assert(activePanel(left))
for _,expanded in ipairs({true,false}) do
    size(left,expanded)
    left:emit("OnSizeChanged")
    C.run(.3,30)
    check("gamepadleft",left,expanded)
    assert((activePanel(left)==first)==not expanded,"focus did not reuse prepared panel")
end
C.command("status")
assert(table.concat(C.messages,"\n"):find("Gamepad Top",1,true))
stance.visible=false
stance:emit("OnHide")
right.visible=true
right:emit("OnShow")
C.run(.3,30)
check("gamepadright",right,false)
assert(not P:isBound("gamepadstance"))
local art=left.Left.ActionButton1.NormalTexture
art.x=art.x+4
assert(not A.resolveWeatherProfile("gamepadleft"),"moved border must not bind")
art.x=art.x-4
local atlas=art.atlas
art.atlas="gamepad-actionbar-circleslot-border-normal"
assert(not A.resolveWeatherProfile("gamepadleft"),"wrong shape")
art.atlas=atlas
left.Left.ActionButton2.forbidden=true
assert(not A.resolveWeatherProfile("gamepadleft"))
left.Left.ActionButton2.forbidden=false
left.Left.ActionButton1.popup=true
GamepadSpellFlyout.visible=true
assert(not A.resolveWeatherProfile("gamepadleft"),"open flyout")
left.Left.ActionButton1.popup=false
GamepadSpellFlyout.visible=false
local circles=left.Right
left.Right=nil
assert(not A.resolveWeatherProfile("gamepadleft"),"missing round group")
left.Right=circles
local bottom=circles.ActionButton4
left.actionButtons[8]=circles.ActionButton2
assert(not A.resolveWeatherProfile("gamepadleft"),"round button order")
left.actionButtons[8]=bottom
bottom.parent=GamepadPetSpellFlyout
assert(not A.resolveWeatherProfile("gamepadleft"),"detached round button")
bottom.parent=circles
local rim=bottom.NormalTexture
rim.y=rim.y-2
assert(not A.resolveWeatherProfile("gamepadleft"),"shifted lower circle")
rim.y=rim.y+2
local roundAtlas=rim.atlas
rim.atlas=atlas
assert(not A.resolveWeatherProfile("gamepadleft"),"square border on right")
rim.atlas=roundAtlas
rim.GetTexCoord=function() return 0,0,0,1,.5,0,.5,1 end
assert(not A.resolveWeatherProfile("gamepadleft"),"cropped circle")
rim.GetTexCoord=nil
rim.alpha=0
assert(not A.resolveWeatherProfile("gamepadleft"),"invisible round border")
rim.alpha=1
assert(A.resolveWeatherProfile("gamepadleft"),"restored circle")
press(top.Right.ActionButton1,true,true)
assert(A.resolveWeatherProfile("gamepadtop"),"pressed static command")
press(top.Right.ActionButton1,false,true)
press(top.Left.ActionButton1,true,false)
assert(A.resolveWeatherProfile("gamepadtop"),"pressed focused D-pad")
press(top.Left.ActionButton1,false,false)
press(bottom,true,false)
assert(A.resolveWeatherProfile("gamepadleft"),"compact press retaining normal border")
press(bottom,false,false)
press(left.Left.ActionButton1,true,true)
assert(A.resolveWeatherProfile("gamepadleft"),"compact press replacing normal border")
press(left.Left.ActionButton1,false,true)
OverrideActionBar=frame(UIParent)
assert(not A.resolveWeatherProfile("gamepadleft"),"override bar")
OverrideActionBar=nil
left.parent=UIParent
assert(not A.resolveWeatherProfile("gamepadleft"),"detached socket")
left.parent=page.LeftCenteredAnchor
left.scale=1.25
C.event("UI_SCALE_CHANGED")
C.run(.5,30)
check("gamepadleft",left,false)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local count=#C.frames
size(left,true)
-- The native bar can announce its own size before the last button updates.
bottom.h,bottom.w=30,30
left:emit("OnSizeChanged")
assert(not P:isBound("gamepadleft"),"mixed focus sizes")
bottom.h,bottom.w=38,38
bottom:emit("OnSizeChanged")
size(top,false)
top:emit("OnSizeChanged")
C.run(.4,30)
check("gamepadleft",left,true)
check("gamepadtop",top,false)
local jump=top.Right.ActionButton4
press(jump,true,true)
jump:emit("OnSizeChanged")
assert(P:isBound("gamepadtop"),"compact key press hid the weather")
press(jump,false,true)
jump:emit("OnSizeChanged")
check("gamepadtop",top,false)
circles.visible=false
circles:emit("OnHide")
assert(not P:isBound("gamepadleft"),"hidden round group")
circles.visible=true
circles:emit("OnShow")
C.run(.2,30)
check("gamepadleft",left,true)
-- Compact layout and override bars can reveal a group first seen hidden.
right.visible=false
right:emit("OnHide")
stance.visible=true
stance:emit("OnShow")
C.run(.3,30)
check("gamepadstance",stance,false)
assert(not P:isBound("gamepadright"))
-- The native flyout opens before reparenting a focused button. OnHide
-- fires after restoring its parent but before clearing the popup pointer.
local function flyout(button,panel)
    button.popup,button.flyout=true,panel
    panel.visible=true
    panel:emit("OnShow")
    assert(not P:isBound("gamepadleft"))
    assert(P:isBound("gamepadtop"),"unrelated group lost weather")
    panel.visible=false
    panel:emit("OnHide")
    button.popup,button.flyout=false,nil
    C.run(.2,30)
    check("gamepadleft",left,true)
end
flyout(left.Left.ActionButton2,GamepadSpellFlyout)
flyout(circles.ActionButton1,GamepadSpellFlyout)
flyout(circles.ActionButton3,GamepadPetActionFlyout)
flyout(bottom,GamepadPetSpellFlyout)
assert(#C.frames==count,"a focus change built frames during combat")
gamepad=false
C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
assert(not P:isBound("gamepadtop") and not P:isBound("gamepadleft"))
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
gamepad=true
C.event("GAME_PAD_ACTIVE_CHANGED")
C.run(.4,30)
check("gamepadleft",left,true)
GamepadActionBarEditFrame.visible=true
GamepadActionBarEditFrame:emit("OnShow")
C.run(.3,30)
assert(not P:isBound("gamepadleft"))
GamepadActionBarEditFrame.visible=false
GamepadActionBarEditFrame:emit("OnHide")
C.run(.3,30)
check("gamepadleft",left,true)
-- Use the actual simulated weather with both focus sizes on screen.
local function visible(bar,pattern)
    local n=0
    for _,panel in ipairs(C.frames) do
        if panel.anchor==bar and panel:IsVisible() then
            for _,t in ipairs(panel.textures) do
                if t.shown and t.path and t.path:find(pattern,1,true) then n=n+1 end
            end
        end
    end
    return n
end
local function expect(pattern,n)
    for _,bar in ipairs({top,left}) do
        local actual=visible(bar,pattern)
        assert(actual==n,("%s at %d expected %d got %d"):format(pattern,bar.w,n,actual))
    end
end
for _,tier in ipairs({1,3,2}) do
    C.command("effect "..tier)
    C.run(.6,30)
    assert(A.profileEffectTier()==tier)
    check("gamepadtop",top,false)
    check("gamepadleft",left,true)
    expect("Immersive/Buttons/ButtonB",tier==3 and 2 or 0)
    expect("MinimapLip",tier==3 and 4 or 0)
    expect("HeadI01",4)
    expect("ArcI01",4)
    expect("RailS01",1)
end
C.command("test day clear")
C.run(5,20)
expect("HeadR05",4)
expect("ButtonR04",4)
expect("StandardRing/R04",3)
C.command("test night sandstorm heavy")
C.run(40,20)
expect("HeadD02",4)
expect("ArcD02",4)
expect("GridBD01",1)
expect("TrackerW01",0)
C.command("test night rain heavy")
C.run(3,20)
expect("HeadD03",4)
expect("ArcD03",4)
expect("HeadR01",3)
expect("TrackingR01",3)
expect("ButtonR03",4)
expect("ArcR03",4)
expect("TrackingR04",3)
expect("TrackerW01",1)
A.setProfileClassEnabled("rain",false)
C.run(1,20)
expect("HeadR01",0)
expect("TrackingR01",0)
expect("ButtonR03",4)
A.setProfileClassEnabled("rain",true)
C.command("test night storm heavy")
C.run(4,20)
expect("HeadW02",3)
expect("TrackingW02",3)
C.command("test day fog heavy")
C.run(12,20)
expect("TrackerH02",1)
C.command("module actionbar off")
expect("TrackerH02",0)
assert(not P:isBound("gamepadleft") and not P:isBound("gamepadright"))
print("Native gamepad square and round slots, stance replacement, flyouts, focus and keyboard transitions passed.")
