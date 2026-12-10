local C=dofile("tests/client.lua")
SkycoatDB={snowfallBackend="native",profileClasses={snow=false,snowfall=false}}
local A=C.load()
assert(SkycoatDB.snowfallBackend==nil,"saved renderer preferences must be retired on load")
C.command("benchmark 5")
assert(C.messages[#C.messages]:find("optional Skycoat Benchmark",1,true))
assert(not A.measureBenchmarkRoot and not SlashCmdList.SKYCOATBENCHMARK)
local B=C.loadAddon("Skycoat_Benchmark")
GetTimePreciseSec=GetTime
local priorLayout="benchmark restoration"
A.registerWeatherTarget("priorScene",function() return priorLayout,MinimapBackdrop,MinimapCompassTexture,215,226 end)
A.registerWeatherProfile("priorScene",priorLayout,{width=215,height=226,layers={{class="rain",point="TOP",relativePoint="TOP",
    x=0,y=0,width=32,height=8,phases={"Interface\\AddOns\\Skycoat_Benchmark\\Media\\OverBank1.tga"}}}})
C.command("test day rain light")
C.command("motion reduced")
C.command("simulation 50")
C.run(1,20)
C.command("simulation 0")
C.command("off")
local priorSim,priorManual=A.runtime.sim,A.runtime.manual
local priorPlay,priorModelPlay=A.runtime.play,A.runtime.modelPlay
assert(priorModelPlay>0 and priorModelPlay<priorPlay)
local function restored()
    assert(not B.running and not A.measureBenchmarkRoot)
    assert(A.runtime.sim==priorSim and A.runtime.manual==priorManual and A.runtime.mode=="test")
    assert(A.runtime.play==priorPlay and A.runtime.modelPlay==priorModelPlay and SkycoatDB.simulationSpeed==0)
    assert(SkycoatDB.reduced and not SkycoatDB.enabled)
    assert(SkycoatDB.snowfallBackend==nil and not SkycoatDB.profileClasses.snow and not SkycoatDB.profileClasses.snowfall)
    assert(not A.profileRenderer:isBound("SkycoatBenchmarkSnow"))
    assert(not A.hasWeatherProfile("SkycoatBenchmarkSnow") and not A.weatherTargets.SkycoatBenchmarkSnow)
end

-- Drive the window through its real click handlers; mock only the client widgets.
local controls={}
local methods={}
local function widget(kind)
    local w={kind=kind,scripts={},shown=true,lines={}}
    controls[#controls+1]=w
    return setmetatable(w,{__index=methods})
end
for _,name in ipairs({"SetSize","SetPoint","SetScale","SetFrameStrata","SetClampedToScreen",
    "SetMovable","EnableMouse","RegisterForDrag","SetAllPoints","SetColorTexture","SetAutoFocus",
    "SetNumeric","SetMaxLetters","ClearFocus","SetWidth","SetJustifyH","SetFontObject","SetFading",
    "SetMaxLines","EnableMouseWheel","ScrollToTop","ScrollUp","ScrollDown","StartMoving","StopMovingOrSizing"}) do
    methods[name]=function() end
end
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:SetText(text) self.text=text end
function methods:GetText() return self.text end
function methods:SetEnabled(enabled) self.enabled=enabled end
function methods:CreateFontString() return widget("font") end
function methods:CreateTexture() return widget("texture") end
function methods:IsShown() return self.shown end
function methods:Show() self.shown=true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide() self.shown=false end
function methods:Clear() self.lines={} end
function methods:AddMessage(line) table.insert(self.lines,line) end
local function find(kind,text)
    for _,control in ipairs(controls) do
        if control.kind==kind and (not text or control.text==text) then return control end
    end
    error("Missing control: "..tostring(text or kind))
end
local function click(text)
    local control=find("Button",text)
    assert(control.enabled~=false,text)
    control.scripts.OnClick(control)
end
local gameCreateFrame=CreateFrame
UISpecialFrames={}
CreateFrame=widget
SlashCmdList.SKYCOATBENCHMARK()
CreateFrame=gameCreateFrame

find("EditBox"):SetText("4")
click("Test snow strip")
assert(not B.running and B.status:find("5 to 120"))
find("EditBox"):SetText("5")
click("Mode: Lightweight")
click("Test snow strip")
assert(B.running and not find("Button","Test snow strip").enabled)
assert(B.status:find("Warming up test snow",1,true))
assert(A.runtime.sim.seed==1729 and A.runtime.manual.kind=="snow")
C.run(10,20)
assert(A.measureBenchmarkRoot and A.runtime.sim.fall>0 and B.snowVisible())
local modelTime=A.runtime.modelPlay
C.run(2,20)
assert(A.runtime.modelPlay>modelTime and SkycoatDB.simulationSpeed==0,"benchmark rates must override the preview only")
C.run(3,20)
restored()
assert(#B.history==1 and B.selected==1)
local output=find("ScrollingMessageFrame")
assert(B.history[1].title:find("Test snow strip",1,true))
assert(output.lines[1]:find("prepared palettes",1,true))
assert(output.lines[1]:find("simulation 100%",1,true))
assert(table.concat(output.lines,"\n"):match("Visible effect regions · peak 2"))
click("Current scene")
click("Stop")
assert(#B.history==2 and B.history[2].title:find("stopped early"))
click("Previous")
assert(B.selected==1 and output.lines[1]:find("prepared palettes",1,true))
click("Next")
assert(B.selected==2)
click("Test snow strip")
click("Disable benchmark")
restored()
assert(not B.enabled() and not find("Button","Test snow strip").enabled)
C.command("benchmark 5")
assert(not A.measureBenchmarkRoot)
click("Enable benchmark")
click("Test snow strip")
C.event("PLAYER_LEAVING_WORLD")
restored()
assert(#B.history==2)
C.event("PLAYER_ENTERING_WORLD")
click("Test snow strip")
C.run(11,20)
click("Disable benchmark")
restored()
assert(#B.history==3 and not B.enabled())
click("Enable benchmark")
local api=getmetatable(C.minimapButton.textures[1])
local setTexture=api.SetTexture
function api:SetTexture(path)
    if path:find("Snowfall%d+%.tga$") then return false end
    return setTexture(self,path)
end
click("Test snow strip")
C.run(10,20)
assert(not B.running and B.status:find("unavailable",1,true) and #B.history==3,
    "an incomplete snow strip must not yield a successful timing window")
restored()
print("Optional benchmark menu, prepared snow, history, cancellation, missing art and scene restoration passed.")
