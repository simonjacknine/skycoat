-- Session-only integration. The host can become ready after registration.
local spec=dofile("tests/contracts/Skycoat_FlareUI_fixture.lua")
local C,A,_,ctx=spec.open("early",{measureOnly=true,saved={tracker=true,effectSetupComplete=true,
    effekt=3,seed=6257,seedRandom=false,player=false,target=false,minimap=false,xp=false,chat=false,actionbar=false}})
local driver=A.profileRenderer
local holder,header=ctx.layout.holder,ctx.layout.header
local scroll=C.native(holder,"ScrollFrame",700,492,260,296)
local parts={holder=holder,header=header,scroll=scroll,state={}}
header.title=C.native(header,"FontString",620,663.5,72,16)
header.minimize=C.native(header,"Button",815,663.5,14,14)
local db={enabled=true,frameStyle="custom",borderTexture="FlareUI Frames"}
local ready,registrations,reads=false,0,0
local owner,notify
local ot={Pad={Parts=function()
    assert(not C.combat)
    reads=reads+1
    return parts
end}}
function ot:GetFrame() if ready then return holder end end
function ot.WantedInMode() return not db.padBlizzard end
function ot:SetFadeAlpha(alpha) holder.alpha=alpha end
local pt={Opened=function() end,Closed=function() end}
FlareUI={db={profile={objectivetracker=db}},ObjectiveTracker=ot,PadTracker=pt}
FlareUI_QuestTrackerAPI={version=1,
    RegisterCallback=function(_,key,fn)
        assert(not owner)
        owner,notify,registrations=key,fn,registrations+1
    end,
    UnregisterCallback=function(_,key)
        assert(key==owner)
        owner,notify=nil,nil
    end,
    GetRows=function() error("row inspection") end,
    IsActive=function() return ready and holder:IsVisible() end}
local version="8.0.0"
local metadata=C_AddOns.GetAddOnMetadata
function C_AddOns.GetAddOnMetadata(id,key)
    if id=="FlareUI" and key=="Version" then return version end
    return metadata(id,key)
end
local interface=16001
function GetBuildInfo() return "1.60.1","71346","",interface end
function hooksecurefunc(obj,k,fn)
    local old=obj[k]
    obj[k]=function(...) old(...); fn(...) end
end
local command=SlashCmdList.SKYCOATFLARE
ObjectiveTrackerFrame.visible=true
local function status(expected)
    local before=reads
    command("status")
    assert(reads==before and C.messages[#C.messages]:find(expected,1,true),C.messages[#C.messages])
end
local function check(mode)
    C.run(.45,60)
    if mode=="native" then
        assert(driver:isBound("tracker") and not driver:boundIntegration("tracker"))
    elseif mode=="active" then
        assert(driver:boundIntegration("tracker")=="FlareUI")
        assert(driver:matchesAnchor("tracker","FlareUI-Tracker",header,header))
    else
        assert(not driver:isBound("tracker") and driver:visibleRegionCount("tracker")==0)
    end
end
local function change(mode)
    notify(setmetatable({},{__index=function() error("unexpected quest row read") end}))
    check(mode)
end
command("start")
assert(not notify)
version="7.4.12"
C.combat=true
command("start")
assert(not notify)
C.combat=false
command("start")
assert(notify,C.messages[#C.messages])
assert(C.messages[#C.messages]:find("7.4.12",1,true))
command("start")
assert(registrations==1)
check("blocked")
status("holder")
db.enabled=false
change("native")
status("Blizzard")
db.enabled,db.padBlizzard=true,true
change("native")
db.padBlizzard=nil
ready,FlareUI_ObjectiveTracker=true,holder
change("active")
status("header accepted")
local view=driver:boundPlayback("tracker")
local function nativeRails()
    local classes=driver:boundPlayback("tracker").classes
    for id,n in pairs({ice=2,rainfilm=2,fog=2,icefringe=1,meltwater=1,runoff=1,lightning=1,storm=1}) do
        assert(classes[id] and #classes[id]>=n,id)
    end
end
nativeRails()
local matrix=dofile("tests/helpers/weather_visibility.lua")
-- Modern uses the window border. Moving it leaves all title contacts
-- in place and never creates another weather lane through the quest text.
local function checkFoot(inset)
    local rows=driver:boundPlayback("tracker").classes
    assert(#rows.icefringe==(inset and 2 or 1),"unexpected tracker fringe count")
    assert(#rows.ice==(inset and 4 or 3),"unexpected tracker frost count")
    assert(#rows.rainfilm==2 and #rows.fog==2)
    if not inset then assert(not rows.icicle or #rows.icicle==0); return end
    assert(#rows.icicle==1)
    local contact=3+inset-holder.h
    for id,index in pairs({ice=3,icefringe=2,icicle=1}) do
        local texture=rows[id][index].texture
        assert(texture.y>contact and texture.y-texture.h<contact,id)
        if id~="icicle" then assert(texture.x<0 and texture.w>header.w,id) end
    end
end
checkFoot(1.5)
matrix.check(C,A,{tracker="ice icefringe icicle"})
local original=view.profile
change("active")
assert(original==driver:boundPlayback("tracker").profile)
db.borderTexture="None"
change("active")
checkFoot()
db.borderTexture="FlareUI Thick"
change("active")
checkFoot(3)
scroll.visible=false
holder.h,holder.y=33,663.5
change("active")
for _,style in ipairs({"None","Shared Media","FlareUI Frames"}) do
    db.borderTexture=style
    change("active")
    checkFoot()
end
assert(view==driver:boundPlayback("tracker"))
nativeRails()
matrix.check(C,A,{tracker="full"})
parts.miniButton=C.native(UIParent,"Button",700,668,18,18)
FlareUI_ObjectiveTrackerButton=parts.miniButton
db.minimizeStyle="button"
holder.visible=false
notify()
C.run(.45,60)
assert(driver:matchesAnchor("tracker","FlareUI-Plus",parts.miniButton,parts.miniButton))
checkFoot()
matrix.check(C,A,{tracker="full"})
parts.miniButton.visible=false
change("blocked")
holder.visible=true
holder.h,holder.y=350,505
scroll.visible=true
change("active")
checkFoot(1.5)
local before=reads
for i=1,30 do notify() end
check("active")
assert(reads==before+1)
C.run(1,60)
assert(reads==before+1)
for _,flag in ipairs({"preview","never","editMode"}) do
    parts.state[flag]=true
    change("blocked")
    parts.state[flag]=false
    change("active")
end
for _,region in ipairs({holder,scroll,header.title,header.minimize}) do
    region.visible=false
    change("blocked")
    region.visible=true
    change("active")
end
db.frameStyle="unsupported"
change("blocked")
db.frameStyle="flareui"
change("blocked") -- missing strip
db.frameStyle="custom"
local column=C.native(UIParent,"Frame",470,668,200,60)
function column:SetScale(scale) self.scale=scale end
ForeverTrackerCompanion=column
change("blocked")
status("companion")
column:SetScale(.5)
check("active")
column:SetScale(1)
check("blocked")
column.visible=false
change("active")
pt.open="list"
pt.Opened()
check("blocked")
pt.open=nil
pt.Closed()
check("active")
ot:SetFadeAlpha(0)
check("blocked")
ot:SetFadeAlpha(.5)
check("active")
before=reads
for i=1,10 do ot:SetFadeAlpha(.5+i/20) end
check("active")
assert(reads==before,"continuous fade invalidated the layout")
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
notify()
C.run(.5,60)
assert(reads==before and driver:visibleRegionCount("tracker")==0)
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
check("active")
command("stop")
assert(not notify)
status("stopped")
check("native")
ot:SetFadeAlpha(0)
version="7.4.11"
command("start")
check("blocked")
ot:SetFadeAlpha(.4)
check("active")
command("stop")
assert(not owner and registrations==2)

local function rejected(reason)
    command("start")
    assert(not notify and C.messages[#C.messages]:find(reason,1,true),C.messages[#C.messages])
end
version="8.0.0"
rejected("8.0.0")
version=nil
rejected("version unavailable")
version="7.4.12"
interface=16002
rejected("16002")
interface=16001
local api=FlareUI_QuestTrackerAPI
FlareUI_QuestTrackerAPI=nil
rejected("QuestTrackerAPI missing")
FlareUI_QuestTrackerAPI=api
api.version=2
rejected("QuestTrackerAPI v2")
api.version=1
for _,key in ipairs({"IsActive","RegisterCallback","UnregisterCallback"}) do
    local saved=api[key]
    api[key]=nil
    rejected(key)
    api[key]=saved
end
FlareUI.ObjectiveTracker=nil
rejected("ObjectiveTracker")
FlareUI.ObjectiveTracker=ot
local partsGetter=ot.Pad.Parts
ot.Pad.Parts=nil
rejected("Pad.Parts")
ot.Pad.Parts=partsGetter
db.enabled=false
ready=false
command("start")
assert(C.messages[#C.messages]:find("disabled",1,true),C.messages[#C.messages])
check("native")
command("stop")
