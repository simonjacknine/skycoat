local C=dofile("tests/client.lua")
SkycoatDB={snowfallBackend="native"}
local A=C.load()
assert(SkycoatDB.snowfallBackend==nil,"saved renderer preferences must be retired on load")
C.command("benchmark 5")
assert(C.messages[#C.messages]:find("optional Skycoat Benchmark",1,true))
assert(not A.measureBenchmarkRoot and not SlashCmdList.SKYCOATBENCHMARK)
local B=C.loadAddon("Skycoat_Benchmark")
GetTimePreciseSec=GetTime
C.command("test day rain light")
C.command("motion reduced")
C.command("brush on")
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
    assert(SkycoatDB.reduced and SkycoatDB.wischen and not SkycoatDB.enabled)
    assert(SkycoatDB.snowfallBackend==nil)
    assert(not A.runtime.edges.tracker.active)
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
click("Visible snow")
assert(not B.running and B.status:find("5 to 120"))
find("EditBox"):SetText("5")
click("Mode: Lightweight")
click("Visible snow")
assert(B.running and not find("Button","Visible snow").enabled)
assert(B.status:find("Warming up visible snow",1,true))
assert(A.runtime.sim.seed==1729 and A.runtime.manual.kind=="snow")
C.run(10,20)
assert(A.measureBenchmarkRoot and A.runtime.sim.fall>0 and A.runtime.edges.tracker.snowfallInstance)
local snow,flow=A.runtime.sim.snow,A.runtime.sim.flow
C.run(2,20)
assert(A.runtime.sim.snow==snow and A.runtime.sim.flow>flow,"the measured window must use the selected simulation rate")
C.run(3,20)
restored()
assert(#B.history==1 and B.selected==1)
local output=find("ScrollingMessageFrame")
assert(B.history[1].title:find("Visible snow",1,true))
assert(output.lines[1]:find("snowfall lua",1,true))
assert(output.lines[1]:find("simulation 0%",1,true))
assert(table.concat(output.lines,"\n"):match("Visible tracker flakes · peak [1-9]"))
click("Current scene")
click("Stop")
assert(#B.history==2 and B.history[2].title:find("stopped early"))
click("Previous")
assert(B.selected==1 and output.lines[1]:find("snowfall lua",1,true))
click("Next")
assert(B.selected==2)
click("Visible snow")
click("Disable benchmark")
restored()
assert(not B.enabled() and not find("Button","Visible snow").enabled)
C.command("benchmark 5")
assert(not A.measureBenchmarkRoot)
click("Enable benchmark")
click("Visible snow")
C.event("PLAYER_LEAVING_WORLD")
restored()
assert(#B.history==2)
C.event("PLAYER_ENTERING_WORLD")
click("Visible snow")
C.run(11,20)
click("Disable benchmark")
restored()
assert(#B.history==3 and not B.enabled())
print("Optional benchmark menu, visible snow, history, cancellation and scene restoration passed.")
