-- Each scale gets a fresh Lua 5.1 client. FlareUI is external, pinned source.
-- Load Skycoat, the actual palettes and the bundled integration from their TOCs.
local input,scale,emit,trace,version=...
local client=dofile("tests/client.lua")
local frame=dofile("dev/flareui/regions.lua")()
UIParent.w,UIParent.h=1920/scale,1080/scale
UIParent.x,UIParent.y=UIParent.w/2,UIParent.h/2
UIParent.scale=scale
dofile("tests/fixtures/native_flight_fixture.lua")()
dofile("tests/fixtures/tracker_fixture.lua")(client,8268353)
SkycoatDB={effectSetupComplete=true,effekt=3,seed=6257,seedRandom=false,
    player=false,target=false,minimap=false,tracker=true,xp=false,chat=false,actionbar=false}
FlareUI={}
local sim={version=version,root=UIParent,uiScale=scale,globals=_G,frame=frame,client=client}
function FlareUI.IsGamepadUI() return sim.gamepad==true end
local metadata=C_AddOns.GetAddOnMetadata
function C_AddOns.GetAddOnMetadata(name,field)
    if name=="FlareUI" and field=="Version" then return version end
    return metadata(name,field)
end
-- Zero is reserved for offline data. Never claim that a real build ran.
function GetBuildInfo() return "offline","0","",16001 end
sim.skycoatVersion=assert(metadata("Skycoat_FlareUI","Version"),"missing FlareUI integration version")
assert(sim.skycoatVersion==metadata("Skycoat","Version"),"Skycoat and integration versions differ")
client.event("ADDON_LOADED","FlareUI")
sim.core=client.load()
client.loadAddon("Skycoat_Palettes")
sim.adapter=assert(client.addons.Skycoat_FlareUI)
assert(sim.adapter.unregister,sim.adapter.failure)
-- Playback silently skips invalid rows. Checking a single visible lane
-- can miss invalid siblings, including the Immersive button interiors.
function sim.playback(key)
    local view=assert(sim.core.profileRenderer:boundPlayback(key),key.." missing playback")
    for _,layers in ipairs({view.profile.layers,view.profile.immersive}) do
        for _,row in ipairs(layers) do
            assert(sim.core.validWeatherLayer(row),key.." invalid layer "..row.class)
        end
    end
    return view
end
local create,edit=CreateFrame
function CreateFrame(kind,name,parent,...)
    if kind~="EditBox" then return create(kind,name,parent,...) end
    edit=create("Frame",name,parent,...)
    function edit:SetAutoFocus() end
    function edit:SetFontObject() end
    function edit:SetFocus() self.focused=true end
    function edit:ClearFocus() self.focused=false end
    function edit:HighlightText() assert(self.focused) end
    return edit
end

local classification
function UnitClassification() return classification end
function sim.capture(sample,id,parameters)
    classification=parameters.classification
    SlashCmdList.SKYCOATFLARE(sample)
    assert(edit and edit.focused and edit:IsVisible() and edit.text~="",
        sample.."/"..id.." failed: "..tostring(client.messages[#client.messages]))
    emit(sample,id,parameters,edit.text)
    edit.scripts.OnEscapePressed(edit)
end

-- Extract by literal delimiters only from files whose complete contents
-- passed the runner's digest check. Record the line spans for auditability.
local standard={assert=assert,error=error,pcall=pcall,select=select,tonumber=tonumber,
    tostring=tostring,type=type,unpack=unpack,pairs=pairs,ipairs=ipairs,next=next,
    setmetatable=setmetatable,rawget=rawget,math=math,string=string,table=table}
function sim.excerpt(path,start,stop)
    local text=assert(input[path],path)
    local first=assert(text:find(start,1,true),path.." missing "..start)
    local last=#text+1
    if stop then last=assert(text:find(stop,first+#start,true),path.." missing "..stop) end
    local _,before=text:sub(1,first-1):gsub("\n","")
    local excerpt=text:sub(first,last-1)
    local _,count=excerpt:gsub("\n%s*$",""):gsub("\n","")
    trace(path,before+1,before+count+1)
    return excerpt,before
end
function sim.block(path,start,stop,environment,prefix,suffix)
    local excerpt,before=sim.excerpt(path,start,stop)
    local chunk=assert(loadstring((prefix or "")..excerpt..(suffix or ""),
        "@"..path..":"..(before+1)))
    setfenv(chunk,setmetatable(environment,{__index=standard}))
    return chunk()
end
return sim
