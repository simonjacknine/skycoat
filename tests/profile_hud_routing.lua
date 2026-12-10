local C=dofile("tests/client.lua")
local keybindEvents={}
EventRegistry={RegisterCallback=function(_,name,listener) keybindEvents[name]=listener end}
local A=C.load()
local P=A.profileRenderer
assert(A.weatherTargets.chat and A.weatherTargets.chat10 and A.moduleSettingKey("chat10")=="chat",
    "all native chat windows must share the chat weather option")
assert(A.runtime.edges==nil, "a chat window never needs procedural edge or runoff state")
local probes={}
local function register(key)
    probes[key]=0
    A.registerWeatherTarget(key,function()
        probes[key]=probes[key]+1
        return "surface",UIParent,MinimapBackdrop,215,226
    end)
    A.registerWeatherProfile(key,"surface",{width=215,height=226,layers={{
        class="snow",point="TOP",relativePoint="TOP",x=0,y=0,width=210,height=4,
        phases={"Interface\\AddOns\\Skycoat\\Media\\SnowLip1.tga"},
    }}})
end
for _,key in ipairs({"actionbar3","actionbar5","actioncapright","chat2","chat10"}) do register(key) end
C.command("test night snow heavy")
C.run(1,60)
assert(P:isBound("actionbar3") and P:isBound("actionbar5") and P:isBound("actioncapright"))
assert(P:isBound("chat2") and P:isBound("chat10"))
C.command("status")
assert(table.concat(C.messages,"\n"):find("Chat Windows active",1,true),"undocked windows must appear in module status")
assert(table.concat(C.messages,"\n"):find("Action Bars active [3, 5, RightEndCap]",1,true),"bar status should identify the active bars and the visible end cap")
local before=probes.actionbar3
for i=1,20 do
    C.event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",1)
    C.event("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",1)
    C.advance(.02)
end
assert(probes.actionbar3==before,"button procs must not rebind the continuous bar")
local enabled="QuickKeybindFrame.QuickKeybindModeEnabled"
local disabled="QuickKeybindFrame.QuickKeybindModeDisabled"
assert(keybindEvents[enabled] and keybindEvents[disabled],"track both quick-keybind frame transitions")
local chats=probes.chat2
for _,event in ipairs({enabled,disabled}) do
    keybindEvents[event]()
    C.run(.2,60)
end
assert(probes.actionbar3==before+2 and probes.actioncapright==probes.actionbar3 and probes.chat2==chats)
before=probes.actionbar3
C.event("UPDATE_FLOATING_CHAT_WINDOWS")
C.run(.2,60)
assert(probes.chat2==chats+1 and probes.actionbar3==before,"chat structure signals must be scoped to chat windows")
C.command("module chat off")
assert(not P:isBound("chat2") and not P:isBound("chat10") and P:isBound("actionbar3"))
C.command("module chat on")
C.run(.2,60)
assert(P:isBound("chat2") and P:isBound("chat10"))
C.command("module actionbar off")
assert(not P:isBound("actionbar3") and not P:isBound("actionbar5") and not P:isBound("actioncapright") and P:isBound("chat2"))
print("Chat and bar switches own all their prepared surfaces and skip content-only events.")

C.command("module actionbar on")
local gamepad=false
InputUtil={IsGamepadUIEnabled=function() return gamepad end}
A.registerWeatherTarget("actionbar5",function()
    if not A.specialActionMode() then return "surface",UIParent,MinimapBackdrop,215,226 end
end)
C.run(.3,60)
assert(P:isBound("actionbar5"))
local chatBefore=probes.chat2
gamepad=true
C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
C.run(.3,60)
assert(not P:isBound("actionbar5"),"a switch to gamepad UI must retire old keyboard bar artwork")
gamepad=false
C.event("INPUT_DEVICE_INTERFACE_TRANSITION")
C.run(.3,60)
assert(P:isBound("actionbar5") and probes.chat2==chatBefore,"returning to keyboard UI must rebind just affected HUD surfaces")
