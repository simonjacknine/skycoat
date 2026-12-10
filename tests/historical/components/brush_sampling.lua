local A={}
assert(loadfile("Skycoat/BrushInput.lua"))("Skycoat",A)
A.finite=function(v) return type(v)=="number" end
A.moduleSettingKey=function(k) return k end
A.maxOverhang=22
A.edgeKeys={"tracker"}
A.effectClock=function(now) return now end
A.sourceVisibleAt=function(e) return e:sourceVisible() end
local x=0
function GetCursorPosition() return x,0 end
function InCombatLockdown() return false end
UIParent={GetEffectiveScale=function() return 1 end}
local calls,from,to=0
local e={active=true,geom={anchor={GetEffectiveScale=UIParent.GetEffectiveScale,GetCenter=function() return 0,0 end},
    width=40,height=40,owner=UIParent},frame={IsShown=function() return true end},needsLayout=function() return false end,
    sourceVisible=function() return true end,brush=function(_,s,layer,a,b,c) calls,from,to=calls+1,a,c; return true end}
local r={mode="live",surfaces={},edges={tracker=e},real={snow=1,wet=0,dust=0,fall=0,rain=0,blow=0,condensation=0,drift=0}}
local options={tracker=true}
local function poll(t,at) x=at; return A.pollBrush(r,options,t) end
assert(not poll(0,0))
assert(not poll(.03,1.7) and calls==0,"sub-two-unit jitter reached collision detection")
assert(poll(.06,2.3) and calls==1 and from==0 and to==2.3,"accumulated real travel was lost")
print("Pointer noise is coalesced from the last accepted stroke in UI units.")
