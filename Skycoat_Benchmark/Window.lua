local _, B = ...
local window
local ui={}
local detailed=false

local function label(parent,font,text,x,y)
    local fs=parent:CreateFontString(nil,"OVERLAY",font)
    fs:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    fs:SetText(text)
    return fs
end

local function button(parent,text,x,y,width,click)
    local btn=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    btn:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    btn:SetSize(width,24)
    btn:SetText(text)
    btn:SetScript("OnClick",click)
    return btn
end

local function background(parent,r,g,b,a)
    local bg=parent:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(parent)
    bg:SetColorTexture(r,g,b,a)
end

local function selectReport(step)
    B.selected=math.max(1,math.min(#B.history,(B.selected or 1)+step))
    B.refresh()
end

function B.refresh()
    if not window or not window:IsShown() then return end
    local enabled=B.enabled()
    ui.enable:SetText(enabled and "Disable benchmark" or "Enable benchmark")
    ui.status:SetText(enabled and B.status or "Benchmark disabled.")
    ui.detail:SetText(detailed and "Mode: Detailed" or "Mode: Lightweight")
    local canStart=enabled and not B.running
    for _,btn in ipairs(ui.runButtons) do btn:SetEnabled(canStart) end
    ui.detail:SetEnabled(canStart)
    ui.duration:SetEnabled(canStart)
    ui.stop:SetEnabled(B.running)
    local count=#B.history
    local index=B.selected or 0
    local report=B.history[index]
    ui.prev:SetEnabled(index>1)
    ui.next:SetEnabled(index<count)
    ui.reportTitle:SetText(report and ("%d/%d   %s"):format(index,count,report.title) or "No measurements yet")
    if ui.report~=report then
        ui.report=report
        ui.output:Clear()
        if report then
            for _,line in ipairs(report.lines) do ui.output:AddMessage(line) end
            ui.output:ScrollToTop()
        end
    end
end

local function build()
    window=CreateFrame("Frame","SkycoatBenchmarkWindow",UIParent)
    window:SetSize(598,458)
    window:SetScale(math.min(1,(UIParent:GetWidth()-8)/598,(UIParent:GetHeight()-8)/458))
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart",window.StartMoving)
    window:SetScript("OnDragStop",window.StopMovingOrSizing)
    background(window,.055,.074,.09,.97)
    label(window,"GameFontNormalLarge","Skycoat Benchmark",16,14)
    ui.enable=button(window,"",412,9,143,B.toggleEnabled)
    local close=CreateFrame("Button",nil,window,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",-2,-3)
    close:SetScript("OnClick",function() window:Hide() end)
    table.insert(UISpecialFrames,"SkycoatBenchmarkWindow")

    label(window,"GameFontHighlight","Duration (seconds)",16,51)
    ui.duration=CreateFrame("EditBox",nil,window,"InputBoxTemplate")
    ui.duration:SetSize(43,23)
    ui.duration:SetPoint("TOPLEFT",window,"TOPLEFT",150,-46)
    ui.duration:SetAutoFocus(false)
    ui.duration:SetNumeric(true)
    ui.duration:SetMaxLetters(3)
    ui.duration:SetText("30")
    ui.duration:SetScript("OnEnterPressed",ui.duration.ClearFocus)
    ui.duration:SetScript("OnEscapePressed",ui.duration.ClearFocus)
    ui.detail=button(window,"",212,45,148,function() detailed=not detailed; B.refresh() end)
    ui.stop=button(window,"Stop",492,45,90,B.stop)

    local function run(renderer)
        ui.duration:ClearFocus()
        B.start(renderer,ui.duration:GetText(),detailed)
    end
    label(window,"GameFontNormal","Visible snow",16,84)
    label(window,"GameFontHighlightSmall","10 s warm-up per renderer. Keep the Blizzard quest tracker visible.",122,85)
    ui.runButtons={}
    for i,renderer in ipairs({"legacy","lua","native","all"}) do
        local caption=({legacy="Legacy",lua="Lua",native="Native",all="Run all three"})[renderer]
        ui.runButtons[i]=button(window,caption,16+(i-1)*110,104,105,function() run(renderer) end)
    end
    ui.runButtons[5]=button(window,"Current scene",462,104,120,function() run("current") end)
    ui.status=label(window,"GameFontHighlightSmall","",16,141)
    ui.status:SetWidth(566)
    ui.status:SetJustifyH("LEFT")

    local pane=CreateFrame("Frame",nil,window)
    pane:SetPoint("TOPLEFT",window,"TOPLEFT",10,-170)
    pane:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",-10,10)
    background(pane,.025,.035,.045,1)
    label(pane,"GameFontNormal","Results",10,10)
    ui.reportTitle=label(pane,"GameFontHighlightSmall","",10,33)
    ui.prev=button(pane,"Previous",403,5,83,function() selectReport(-1) end)
    ui.next=button(pane,"Next",491,5,77,function() selectReport(1) end)
    local out=CreateFrame("ScrollingMessageFrame",nil,pane)
    ui.output=out
    out:SetPoint("TOPLEFT",pane,"TOPLEFT",10,-55)
    out:SetPoint("BOTTOMRIGHT",pane,"BOTTOMRIGHT",-46,9)
    out:SetFontObject(GameFontHighlightSmall)
    out:SetJustifyH("LEFT")
    out:SetFading(false)
    out:SetMaxLines(1000)
    out:EnableMouseWheel(true)
    out:SetScript("OnMouseWheel",function(self,delta)
        if delta>0 then self:ScrollUp() else self:ScrollDown() end
    end)
    button(pane,"▲",534,55,34,function() out:ScrollUp() end)
    button(pane,"▼",534,82,34,function() out:ScrollDown() end)
    window:SetScript("OnShow",B.refresh)
end

function B.open()
    if not window then build() end
    window:Show()
    B.refresh()
end

SLASH_SKYCOATBENCHMARK1="/skybench"
SlashCmdList.SKYCOATBENCHMARK=B.open

-- Also provide a mouse-only entry point in the standard addon settings.
if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local page=CreateFrame("Frame")
    label(page,"GameFontNormalLarge","Skycoat Benchmark",16,16)
    button(page,"Open benchmark",16,52,160,function()
        if SettingsPanel then SettingsPanel:Hide() end
        B.open()
    end)
    local category=Settings.RegisterCanvasLayoutCategory(page,"Skycoat Benchmark")
    Settings.RegisterAddOnCategory(category)
end
