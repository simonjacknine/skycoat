-- Measurement alone never activates weather on a live host.
local spec=dofile("tests/contracts/Skycoat_FlareUI_fixture.lua")
local C,A,_,ctx=spec.open("early",{measureOnly=true,saved={tracker=true,effectSetupComplete=true}})
local holder,head=ctx.layout.holder,ctx.layout.header
local parts={holder=holder,header=head,scroll=C.native(holder,"Frame",700,492,260,296),state={}}
local version,reads="7.4.11",0
local metadata=C_AddOns.GetAddOnMetadata
function C_AddOns.GetAddOnMetadata(id,key)
    if id=="FlareUI" and key=="Version" then return version end
    return metadata(id,key)
end
function GetBuildInfo() return "1.0","71346","",16001 end
FlareUI_ObjectiveTracker=holder
FlareUI={ObjectiveTracker={GetFrame=function() return holder end,Pad={Parts=function()
    reads=reads+1
    return parts
end}},IsGamepadUI=function() return true end}
FlareUI_QuestTrackerAPI={GetRows=function() error("no row inspection") end,
    RegisterCallback=function() error("no callback") end}
head.title=C.native(head,"FontString",620,663.5,72,16)
head.title.GetEffectiveAlpha=false -- SimpleRegionAPI only has GetAlpha.
function head.title:GetText() error("never read text") end
head.minimize=C.native(head,"Button",815,663.5,14,14)
local create,edit=CreateFrame
function CreateFrame(kind,name,parent,...)
    if kind~="EditBox" then return create(kind,name,parent,...) end
    assert(not edit and not C.combat)
    edit=create("Frame",name,parent,...)
    function edit:SetAutoFocus(enabled) assert(not enabled) end
    function edit:SetFontObject() end
    function edit:SetFocus() self.focused=true end
    function edit:ClearFocus() self.focused=false end
    function edit:HighlightText() assert(self.focused) end
    return edit
end

ObjectiveTrackerFrame.visible=true
SkycoatWeatherProfiles.Invalidate("tracker")
C.run(1,60)
assert(A.profileRenderer:isBound("tracker") and not A.profileRenderer:boundIntegration("tracker"))
assert(reads==0 and C.addons[spec.package].unregister)
local capture=assert(SlashCmdList.SKYCOATFLARE,"missing /scflare")
C.combat=true
capture("expanded")
assert(not edit and reads==0)
C.combat=false
for _,invalid in ipairs({"6.99.99","7.3.100","7.4.9","7.4.10","7.4.11-rc.1","7.4","7.4.12foo",
    "7.4.13+","7.4.13\"","@project-version@","",false}) do
    version=invalid
    capture("expanded")
    assert(not edit and reads==0,"unexpected probe for "..tostring(invalid))
end
for _,supported in ipairs({"7.4.11+build.2","7.4.13","7.4.100","7.10.0","8.0.0","v8.1.0-beta.2","10.0.0"}) do
    version=supported
    capture("expanded")
    assert(edit and edit.text:find('"version":"'..version..'"',1,true),"probe rejected "..version)
    edit.scripts.OnEscapePressed(edit)
end
version="7.4.12"
capture("expanded")
assert(edit and edit.text:find('"version":"7.4.12"',1,true),C.messages[#C.messages])
edit.scripts.OnEscapePressed(edit)
version="7.4.11"
capture("expanded")
assert(edit.focused and edit.text:find('"header":[8,3,244,27,1]',1,true))
assert(edit.text:find('"title":[14,8.5,72,16,1]',1,true))
assert(edit.text:find('"minimize":[238,9.5,14,14,1]',1,true))
assert(edit.text:find('"sample":"expanded"',1,true))
assert(not edit.scripts.OnUpdate)
local expanded=edit.text
holder.h,holder.y=215,572.5
parts.scroll.h,parts.scroll.y=161,559.5
capture("collapsed")
local collapsed=edit.text
C.event("PLAYER_REGEN_DISABLED")
assert(not edit:IsShown() and edit.text=="")
FlareUI.PadTracker={open="list",hints=C.native(UIParent,"Frame",700,694,180,20)}
capture("collapsed")
assert(edit.text:find('"hints":[40,-24,180,20,1]',1,true))
FlareUI.PadTracker=nil
parts.state.editMode=true
capture("collapsed")
assert(not edit:IsShown())
parts.state.editMode=false
parts.scroll.visible=false
capture("collapsed")
assert(not edit:IsShown())
parts.scroll.visible=true
holder.scale=.75
capture("collapsed")
assert(edit.text:find('"header":[8,3,244,27,0.75]',1,true))
head.forbidden=true
capture("expanded")
assert(not edit:IsShown())
head.forbidden=false
function issecretvalue(v) return v==244 end
capture("expanded")
assert(not edit:IsShown())
issecretvalue=nil

local unit=C.native(UIParent,"Frame",350,500,240,40)
unit.Health=C.native(unit,"Frame",350,504,200,32)
unit.Power=C.native(unit,"Frame",350,484,200,8)
local portrait=C.native(unit,"Frame",240,500,20,20)
local mask={}
FlareUI_UnitFramesAPI={version=1,GetFrame=function() return unit end,
    GetPortrait=function() return portrait,mask end}
for _,shape in ipairs({"round","square","none"}) do
    capture("target")
    assert(edit.text:find('"shape":"'..shape..'"',1,true))
    assert(edit.text:find('"power":[20,32,200,8,1]',1,true))
    if shape=="round" then mask=nil else portrait=nil end
end
unit.RingFrame={Centre=C.native(unit,"Frame",230,500,40,40),Boss=C.native(unit,"Texture",220,510,70,80)}
unit.PlateFrame={NameBox=C.native(unit,"Frame",350,515,180,10)}
unit.ClassIcon=C.native(unit,"Texture",229,480,14,14)
unit.RingFrame.Boss.atlas="UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged"
function UnitClassification() return "rareelite" end
capture("target")
for _,field in ipairs({"ring","boss","nameBox","classIcon"}) do
    assert(edit.text:find('"'..field..'":[',1,true),field)
end
assert(edit.text:find('"classification":"rareelite"',1,true))
assert(edit.text:find('"rankKind":"Rare"',1,true))
unit.RingFrame.Boss.visible=false
unit.ClassIcon.visible=false
function issecretvalue(value) return value=="rareelite" end
capture("target")
assert(edit.focused and not edit.text:find("classification") and not edit.text:find('"boss"'))
issecretvalue=nil
unit.RingFrame=nil
unit.FUIDragon={kind="Elite",top=C.native(unit,"Texture",235,510,20,20),seg=C.native(unit,"Texture",235,490,20,20),
    bot=C.native(unit,"Texture",235,460,20,20),run={C.native(unit,"Texture",235,475,20,10)}}
capture("focus")
assert(edit.text:find('"rankKind":"Elite"',1,true))
for _,field in ipairs({"dragonTop","dragonSegment","dragonBottom","dragonRun1"}) do
    assert(edit.text:find('"'..field..'":[',1,true),field)
end
unit.FUIDragon.run[1].visible=false
capture("target")
assert(not edit.text:find("dragonRun"))
UnitClassification=nil

FlareUI_ActionBar1=C.native(UIParent,"Frame",300,300,300,60)
FlareUI_ActionBar1Grid=C.native(FlareUI_ActionBar1,"Frame",200,200,200,40)
FlareUI_ActionBar1Grid.scale=1.5
capture("bar1")
assert(edit.text:find('"grid":[0,0,300,60,1.5]',1,true))
unit.Left=C.native(unit,"Frame",290,500,120,40)
unit.Right=C.native(unit,"Frame",410,500,120,40)
FlareUI.XPBar={GetFrame=function() return unit end}
FlareUI.Minimap={IsSquare=function() return true end,Frame=unit}
ChatFrame1={FlareUI_Skin=unit}
for _,sample in ipairs({"xp","minimap","chat"}) do
    capture(sample)
    if sample=="xp" then assert(edit.text:find('"right":[120,0,120,40,1]',1,true)) end
    assert(edit.text:find('"sample":"'..sample..'"',1,true))
end
FlareUI.Minimap.BorderAbove={Bronze=C.native(unit,"Texture",300,500,310,320)}
FlareUI.Minimap.Header=C.native(unit,"Frame",300,500,110,19)
MinimapCluster.Tracking=C.native(unit,"Button",230,500,19,19)
GameTimeFrame=C.native(unit,"Button",415,500,19,19)
GameTimeFrame.alpha=0
FlareUI_DrawerButton=C.native(unit,"Button",420,500,19,19)
capture("minimap")
assert(edit.text:find('"drawer"') and edit.text:find('"tracking"') and edit.text:find('"header"'))
assert(edit.text:find('"border"') and not edit.text:find('"calendar"') and not edit.text:find('"compass"'))
version="7.4.12"
FlareUI.Minimap.TopHidden=function() error("probe must not migrate settings") end
MinimapCluster.ZoneTextButton=C.native(unit,"Button",300,500,78,19)
TimeManagerClockButton=C.native(unit,"Button",378,500,40,19)
capture("minimap")
assert(edit.text:find('"zone"') and edit.text:find('"clock"'))
version="7.4.13"
capture("minimap")
assert(edit.text:find('"zone"') and edit.text:find('"clock"'),"newer square map lost controls")
MinimapCluster.ZoneTextButton.alpha=0
capture("minimap")
assert(not edit.text:find('"zone"') and edit.text:find('"clock"'))
version="7.4.11"
FlareUI.Minimap.IsSquare=function() return false end
MinimapCompassTextureUnderlay.visible=true
MinimapCompassTextureUnderlay.w=253
capture("minimap")
assert(edit.text:find('"compass":%[[^%]]*,253,') and edit.text:find('"shape":"round"'))
capture("unknown text")
assert(not edit:IsShown() and edit.text=="")
assert(not A.profileRenderer:boundIntegration("tracker"))
return expanded,collapsed
