local C=dofile("tests/client.lua")
dofile("tests/fixtures/native_flight_fixture.lua")()
local gamepad=false
InputUtil={IsGamepadUIEnabled=function() return gamepad end}
SkycoatDB={effectSetupComplete=true}
local A=C.load()
C.loadAddon("Skycoat_Palettes")
assert(not C.addons.Skycoat_BetterBlizzFrames,"native controls loaded an optional integration")
local P=A.profileRenderer
local hookAttempts=0
local hook=hooksecurefunc
function hooksecurefunc(object,...)
    if type(object)=="table" and object.pad then hookAttempts=hookAttempts+1; return end
    if hook then return hook(object,...) end
end
local function frame(parent,kind,w,h)
    local f=C.native(parent,kind or "Frame",450,300,w or 208,h or 68)
    f.pad=true
    function f:IsProtected() return true end
    function f:HookScript() hookAttempts=hookAttempts+1 end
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
assert(hookAttempts==0,"gamepad input path acquired Skycoat hooks: "..hookAttempts)
local function snowSlot(t,slots)
    if not t.shown or not t.path then return end
    local cap=t.path:find("HeadS02",1,true)
    local circle=t.path:find("PortraitArc/ArcS02",1,true)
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
-- Frequent focus checks must not rescan all button geometry at that rate
-- or keep asking for fresh bindings while the native layout is stable.
do
    local b=left.Left.ActionButton1
    local sizeOf,changed=b.GetSize,A.weatherProfileChanged
    local reads,changes=0,0
    function b:GetSize() reads=reads+1; return sizeOf(self) end
    function A.weatherProfileChanged(key,...)
        if A.gamepadBars[key] then changes=changes+1 end
        return changed(key,...)
    end
    C.run(1,120)
    b.GetSize,A.weatherProfileChanged=sizeOf,changed
    assert(reads>0 and reads<=5,"idle gamepad button size reads per second: "..reads)
    assert(changes==0,"stable gamepad layout kept invalidating")
    b.visible=false
    C.run(.35,30)
    assert(not P:isBound("gamepadleft"),"hidden button remained coated")
    b.visible=true
    C.run(.15,30)
    check("gamepadleft",left,false)
end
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
    C.run(.3,30)
    check("gamepadleft",left,expanded)
    assert((activePanel(left)==first)==not expanded,"focus did not reuse prepared panel")
end
C.command("status")
assert(table.concat(C.messages,"\n"):find("Gamepad Top",1,true))
stance.visible=false
right.visible=true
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
C.run(.1,30)
assert(not P:isBound("gamepadleft"),"mixed focus sizes")
bottom.h,bottom.w=38,38
size(top,false)
C.run(.4,30)
check("gamepadleft",left,true)
check("gamepadtop",top,false)
local jump=top.Right.ActionButton4
press(jump,true,true)
C.run(.1,30)
assert(P:isBound("gamepadtop"),"compact key press hid the weather")
press(jump,false,true)
C.run(.1,30)
check("gamepadtop",top,false)
circles.visible=false
C.run(.1,30)
assert(not P:isBound("gamepadleft"),"hidden round group")
circles.visible=true
C.run(.2,30)
check("gamepadleft",left,true)
-- Compact layout and override bars can reveal a group first seen hidden.
right.visible=false
stance.visible=true
C.run(.3,30)
check("gamepadstance",stance,false)
assert(not P:isBound("gamepadright"))
-- The native flyout opens before reparenting a focused button. OnHide
-- fires after restoring its parent but before clearing the popup pointer.
local function flyout(button,panel)
    button.popup,button.flyout=true,panel
    panel.visible=true
    C.run(.1,30)
    assert(not P:isBound("gamepadleft"))
    assert(P:isBound("gamepadtop"),"unrelated group lost weather")
    panel.visible=false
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
C.run(.2,30)
assert(A.nextGamepadPoll==math.huge,"gamepad checks continued in keyboard mode")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
gamepad=true
C.event("GAME_PAD_ACTIVE_CHANGED")
C.run(.4,30)
check("gamepadleft",left,true)
GamepadActionBarEditFrame.visible=true
C.run(.3,30)
assert(not P:isBound("gamepadleft"))
GamepadActionBarEditFrame.visible=false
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
-- Reproduce the reported path via the minimap, starting at Balanced. A
-- popup menu would involve Blizzard's controller binding stack. No HUD
-- binding should happen from inside the control's value-change callback.
local icon=assert(C.minimapButton)
icon.scripts.OnClick(icon,"LeftButton")
local profileSetting=assert(C.settings.variables.SKYCOAT_effekt)
assert(C.settings.visible[profileSetting] and profileSetting.widget=="slider","gamepad opened a dropdown")
local range=profileSetting.options
assert(range.low==1 and range.high==3 and range.step==1)
for i,label in ipairs({"Subtle","Balanced","Immersive"}) do assert(range.right(i)==label) end
for _,tier in ipairs({1,3,2}) do
    local work=C.observeProfiles(A)
    C.settings.select("effekt",tier)
    work.stop()
    assert(work.resolutions==0 and work.assignments==0,"profile rebuilt from inside gamepad settings")
    SettingsPanel:Close()
    C.run(.6,30)
    press(jump,true,true)
    C.run(.1,30)
    press(jump,false,true)
    C.run(.1,30)
    assert(A.profileEffectTier()==tier)
    check("gamepadtop",top,false)
    check("gamepadleft",left,true)
    expect("Immersive/Buttons/ButtonB",tier==3 and 2 or 0)
    expect("MinimapLip",tier==3 and 4 or 0)
    expect("HeadI01",4)
    expect("PortraitArc/ArcI01",4)
    expect("RailS01",1)
    icon.scripts.OnClick(icon,"LeftButton")
end
gamepad=false
C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
C.run(.4,30)
assert(profileSetting.widget=="dropdown" and profileSetting.displayed==2)
gamepad=true
C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
C.run(.6,30)
assert(profileSetting.widget=="slider" and profileSetting.displayed==2)
SettingsPanel:Close()
C.command("test day clear")
C.run(5,20)
expect("HeadR05",4)
expect("ButtonR04",4)
expect("StandardRing/R04",3)
C.command("test night sandstorm heavy")
C.run(40,20)
expect("HeadD02",4)
expect("PortraitArc/ArcD02",4)
expect("GridBD01",1)
expect("TrackerW01",0)
C.command("test night rain heavy")
C.run(3,20)
expect("HeadD03",4)
expect("PortraitArc/ArcD03",4)
expect("HeadR01",3)
expect("TrackingR01",3)
expect("PadSquareR03",4)
expect("PadRoundR03",4)
expect("PadSquareR04",3)
expect("PadRoundR04",3)
expect("PadSquareUpperR04",1)
expect("PadRoundUpperR04",1)
expect("ArcR03",0)
expect("TrackingR04",0)
expect("Rain/ButtonR04",0)
expect("TrackerW01",1)
-- Check the actual layer boxes against the independent Blizzard contacts.
-- The stationary textures may mirror, a native flipbook may not.
for bar,slots in pairs({[top]=compactSlots,[left]=expandedSlots}) do
    local panel=assert(activePanel(bar))
    for i,slot in ipairs(slots) do
        local x,y,side=unpack(slot)
        local name=i<=4 and "PadSquare" or "PadRound"
        local scale=side/(i<=4 and 40 or 38)
        local film,runoff=false,false
        for _,t in ipairs(panel.textures) do
            if t.shown and t.path and t.path:find(name,1,true)
                and math.abs(t.x+24*scale-x)<.001 and math.abs(t.y-24*scale-y)<.001 then
                assert(t.point=="TOPLEFT" and t.relative=="CENTER")
                assert(math.abs(t.w-48*scale)<.001 and math.abs(t.h-60*scale)<.001)
                if t.path:find("R03",1,true) then
                    film=true
                    assert((t.uv and t.uv[1] or 0)==((i-1)%4>=2 and 1 or 0))
                else
                    runoff=true
                    assert((t.path:find("UpperR04",1,true)~=nil)==(i==2 or i==6))
                    assert(not t.uv or t.uv[1]~=1)
                end
            end
        end
        assert(film and runoff,"water at wrong contact "..i)
    end
end
A.setProfileClassEnabled("rain",false)
C.run(1,20)
expect("HeadR01",0)
expect("TrackingR01",0)
expect("PadSquareR03",4)
expect("PadRoundR03",4)
A.setProfileClassEnabled("rain",true)
A.setProfileClassEnabled("runoff",false)
C.run(.5,20)
expect("PadSquareR04",0)
expect("PadRoundR04",0)
expect("PadSquareUpperR04",0)
expect("PadRoundUpperR04",0)
expect("PadRoundR03",4)
A.setProfileClassEnabled("runoff",true)
A.setProfileClassEnabled("rainfilm",false)
C.run(.5,20)
expect("PadRoundR03",0)
expect("PadSquareR03",0)
expect("PadRoundR04",3)
expect("PadRoundUpperR04",1)
A.setProfileClassEnabled("rainfilm",true)
-- Select Manual test, close Settings, then press a native action button.
-- The fixture checks the addon side only. Blizzard focus requires the client.
C.command("live")
C.run(.5,30)
Settings.OpenToCategory(C.settings.variables.SKYCOAT_mode.category:GetID())
local demoWork=C.observeProfiles(A)
C.settings.select("modePad",2)
demoWork.stop()
assert(demoWork.resolutions==0 and demoWork.assignments==0 and demoWork.updates==0)
SettingsPanel:Close()
press(jump,true,true)
C.run(.1,30)
press(jump,false,true)
C.run(3,30)
assert(A.runtime.mode=="test" and A.runtime.manual.kind=="rain" and A.runtime.manual.level==2)
assert(P:isBound("gamepadtop") and P:isBound("gamepadleft") and hookAttempts==0)
expect("PadSquareR03",4)
expect("PadRoundR03",4)
C.command("test night storm heavy")
C.run(4,20)
expect("HeadW02",3)
expect("TrackingW02",3)
C.command("test day fog heavy")
C.run(12,20)
expect("TrackerH02",1)
-- The stance override and the right group share one socket. Only the
-- active owner may contribute weather as the input layout changes.
local matrix=dofile("tests/helpers/weather_visibility.lua")
matrix.check(C,A,{gamepadtop="full",gamepadleft="full",gamepadbottom="full",gamepadstance="full"})
assert(P:visibleRegionCount("gamepadright")==0)
stance.visible,right.visible=false,true
matrix.check(C,A,{gamepadright="full"})
assert(P:visibleRegionCount("gamepadstance")==0)
-- Exercise real variant swaps as well as the single-texture fallback
-- above. A loop boundary may change the take, never the slot geometry.
local function runoffSequence(seed)
    local key="gamepadtop"
    local parent,anchor,profile,w,h=A.resolveWeatherProfile(key)
    local view=A.newProfilePlayback(key)
    assert(view:bind(parent,anchor,profile,w,h,nil,2))
    view:setClass("runoff",1,0,false,false,true,.05,false,nil,{seed=seed})
    local streams,seen={},{}
    for i,row in ipairs(view.classes.runoff) do
        local events,previous={},nil
        local group=row.repeatGroup
        assert(row.mix and #row.motion.bank==6 and group.playing)
        for n=1,36 do
            for _,g in ipairs({row.mix.group,row.envelope}) do
                if g.playing then
                    g.playing=false
                    g.scripts.OnFinished(g)
                end
            end
            local take=row.motion.rest and 0 or assert(row.motion.index)
            if take~=0 then
                assert(take~=previous,"repeated the same visible drop")
                previous=take
            end
            events[n]=take
            group.scripts.OnLoop(group)
        end
        streams[i]=table.concat(events)
        assert(not seen[streams[i]],"two buttons share a runoff sequence")
        seen[streams[i]]=true
    end
    assert(#streams==8)
    view:hide()
    return table.concat(streams,"/")
end
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
C_Timer={After=function() error("warm runoff scheduled a timer") end}
local sequence=runoffSequence(6257)
assert(sequence==runoffSequence(6257) and sequence~=runoffSequence(6258))
C.command("module actionbar off")
expect("TrackerH02",0)
C.run(.2,30)
assert(A.nextGamepadPoll==math.huge,"disabled module kept checking buttons")
assert(not P:isBound("gamepadleft") and not P:isBound("gamepadright"))
assert(hookAttempts==0,"native buttons, flyouts and bars must remain hook-free")
print("Native gamepad square and round slots, stance replacement, flyouts, focus and keyboard transitions passed.")
