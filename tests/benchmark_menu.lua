local C=dofile("tests/client.lua")
local A=C.load()
C.command("benchmark 5")
assert(C.messages[#C.messages]:find("optional Skycoat Benchmark",1,true))
assert(not A.measureBenchmarkRoot and not SlashCmdList.SKYCOATBENCHMARK)
local B=C.loadAddon("Skycoat_Benchmark")
GetTimePreciseSec=GetTime
C.command("test day rain light")
C.command("motion reduced")
C.command("brush on")
C.command("off")
local priorSim,priorManual=A.runtime.sim,A.runtime.manual
local function restored()
    assert(not B.running and not A.measureBenchmarkRoot)
    assert(A.runtime.sim==priorSim and A.runtime.manual==priorManual and A.runtime.mode=="test")
    assert(SkycoatDB.reduced and SkycoatDB.wischen and not SkycoatDB.enabled)
    assert(SkycoatDB.snowfallBackend=="legacy" and not A.runtime.nativeTrackerRequested)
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
click("Legacy")
assert(not B.running and B.status:find("5 to 120"))
find("EditBox"):SetText("5")
click("Mode: Lightweight")
click("Run all three")
assert(B.running and not find("Button","Run all three").enabled)
for i,backend in ipairs({"legacy","lua","native"}) do
    assert(B.status:find("Warming up "..backend,1,true))
    assert(A.runtime.sim.seed==1729 and A.runtime.manual.kind=="snow")
    C.run(10,20)
    assert(A.measureBenchmarkRoot and A.runtime.sim.fall>0)
    C.run(5,20)
    local report=B.history[i]
    local body=table.concat(report.lines,"\n")
    assert(report.title:find(backend,1,true) and body:find("snowfall "..backend,1,true))
    assert(body:match("Visible tracker flakes · peak [1-9]"),body)
end
restored()
assert(#B.history==3 and B.selected==3)
local output=find("ScrollingMessageFrame")
assert(output.lines[1]:find("snowfall native",1,true))
click("Previous")
assert(output.lines[1]:find("snowfall lua",1,true))
click("Next")
click("Current scene")
click("Stop")
assert(#B.history==4 and B.history[4].title:find("stopped early"))
click("Native")
click("Disable benchmark")
restored()
assert(not B.enabled() and not find("Button","Legacy").enabled)
C.command("benchmark 5")
assert(not A.measureBenchmarkRoot)
click("Enable benchmark")
click("Lua")
C.event("PLAYER_LEAVING_WORLD")
restored()
assert(#B.history==4)
C.event("PLAYER_ENTERING_WORLD")
click("Run all three")
C.run(11,20)
click("Disable benchmark")
restored()
assert(#B.history==5 and not B.enabled())
print("Optional benchmark menu, visible snow series, history, cancellation and scene restoration passed.")
