-- Profile inheritance is independent of the selected frame's effect switches.
local C=dofile("tests/client.lua")
local pad=false
InputUtil={IsGamepadUIEnabled=function() return pad end}
SkycoatDB={effectSetupComplete=true,effekt=3}
local A=C.load()
local ui=C.settings
local function get(key) return assert(ui.variables["SKYCOAT_"..key],key) end
local page=get("actionbar").category
Settings.OpenToCategory(page:GetID())
local bars=get("actionBarProfile")
assert(bars.displayed==0 and bars.name=="Action bar profile")
assert(not ui.variables.SKYCOAT_surfaceProfile)
C.loadAddon("Skycoat_Palettes")
C.run(.5,30)
local frame=get("surfaceProfile")
assert(frame.name=="Frame profile" and frame.displayed==0)
local function check(control,first)
    assert(ui.visible[control] and control.category==page)
    local options=control.options
    if pad then
        assert(control.widget=="slider" and options.low==0 and options.high==3 and options.step==1)
    else
        assert(control.widget=="dropdown")
        options=options()
        assert(#options==4)
    end
    for i,name in ipairs({first,"Subtle","Balanced","Immersive"}) do
        if pad then assert(options.right(i-1)==name)
        else assert(options[i].value==i-1 and options[i].name==name) end
    end
end
-- RepairDisplay retains the same control in Forever. Its inheritance option
-- must update even if both frames have the same configured profile.
local notify,updates=frame.NotifyUpdate,0
function frame:NotifyUpdate()
    updates=updates+1
    notify(self)
end
local function selectFrame(key)
    updates=0
    if pad then
        for i,item in ipairs(A.surfaceEffectOptions()) do
            if item.key==key then ui.select("surfacePad",i); break end
        end
    else ui.select("surface",key) end
    assert(updates==1,"expected one profile update on switching inheritance source")
    C.run(.2,30)
    assert(get("surface").displayed==key)
end
local function reset()
    for _,row in ipairs(page.frame.initializers) do
        if row.button=="Reset this frame" then return row.onClick() end
    end
    error("missing surface reset")
end

check(bars,"Follow global preset")
check(frame,"Follow global preset")
ui.select("actionBarProfile",1)
assert(A.profileEffectTier("player")==3 and A.profileEffectTier("actionbar")==1)
selectFrame("actionbar2")
check(frame,"Follow Action Bars")
assert(frame.displayed==0 and bars.displayed==1)
ui.select("surface_fog",false)
ui.select("surfaceProfile",2)
assert(A.profileEffectTier("actionbar2")==2 and A.profileEffectTier("actionbar3")==1)
assert(not A.surfaceEffectEnabled("actionbar2","fog"))
selectFrame("player")
assert(frame.displayed==0 and bars.displayed==1)
ui.select("surfaceProfile",1)
assert(A.profileEffectTier("player")==1 and SkycoatDB.effekt==3)
selectFrame("actionbar2")
assert(frame.displayed==2)
ui.select("surfaceProfile",0)
assert(not A.surfaceEffectEnabled("actionbar2","fog") and A.profileEffectTier("actionbar2")==1)
ui.select("surfaceProfile",3)
reset()
assert(frame.displayed==0 and A.profileEffectTier("actionbar2")==1 and A.surfaceEffectEnabled("actionbar2","fog"))
assert(A.surfaceProfile("player")==1 and bars.displayed==1)

pad=true
C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
C.run(.2,30)
check(bars,"Follow global preset")
check(frame,"Follow Action Bars")
ui.select("actionBarProfile",0)
assert(A.profileEffectTier("actionbar2")==3)
selectFrame("xp")
check(frame,"Follow global preset")
ui.select("surfaceProfile",2)
selectFrame("actionbar")
ui.select("actionBarProfile",1)
ui.select("surfaceProfile",3)
assert(A.profileEffectTier("actionbar")==3 and A.profileEffectTier("actionbar2")==1)
assert(A.profileEffectTier("xp")==2)
local accept
function StaticPopup_Show(dialog,_,_,data)
    accept=function() StaticPopupDialogs[dialog].OnAccept({},data) end
end
page.frame.Header.DefaultsButton.scripts.OnClick()
assert(accept and frame.displayed==3 and bars.displayed==1)
accept()
assert(frame.displayed==0 and bars.displayed==0 and SkycoatDB.effekt==3)
assert(A.profileEffectTier("player")==3 and A.profileEffectTier("xp")==3)
print("Frame and action bar profiles inherit, override and reset on desktop and gamepad.")
