-- Both target panels share the C60 parent and anchor. The normal target
-- must contribute its own visible poses even with an idle elite panel.
local function trace(name,...)
    return assert(loadfile("dev/previews/trace_"..name..".lua"))(...)
end
local seed=6257
local snow=trace("playerframe_winter",6,seed,false,false,"target",2)
assert(snow:find("Target/PortraitOnC60/S02Full",1,true),"missing normal snow in target movie")
local rain=trace("playerframe_winter",6,seed,false,false,"rainTarget",2)
assert(rain:find("Rain/TargetArcR03",1,true),"missing portrait rain in target movie")
local units=trace("unit_winter",seed,true)
assert(units:find("Target/PortraitOnC60/S02",1,true) and tonumber(units:match("|(%d+)$"))>0,
    "unit comparison lost static target poses or texture writes")
local sand=trace("sand","hud",30,{{.9,1,0}},seed)
assert(sand:find("target,Sand/TargetD02",1,true),"missing target deposits in sand movie")
local frost=trace("portrait_frost",6)
assert(frost:find("|PortraitFrost/Target",1,true),"missing portrait frost in target column")
