-- Simulate only the client API. All source selection, material updates, commands
-- and texture calls come from the packaged TOC. Native regions have no setters.
local C={clock=0,frames={},messages={},reads=0,weather={type=0,intensity=0}}
GetLocale=GetLocale or function() return "enUS" end
dofile("tests/fixtures/settings_fixture.lua")(C)
local Native={}
Native.__index=Native
function Native:GetParent() return self.parent end
function Native:GetObjectType() return self.objectType or "Frame" end
function Native:IsVisible() return self.visible~=false and (not self.parent or self.parent:IsVisible()) end
function Native:IsShown() return self.visible~=false end
function Native:GetAlpha() return self.alpha or 1 end
function Native:GetEffectiveScale() return self.scale or (self.parent and self.parent:GetEffectiveScale()) or 1 end
function Native:GetFrameLevel() return self.level or 5 end
function Native:GetFrameStrata() return self.strata or "LOW" end
function Native:GetWidth() return self.w end
function Native:GetHeight() return self.h end
function Native:GetSize() return self.w,self.h end
function Native:GetRect() return self.x-self.w/2,self.y-self.h/2,self.w,self.h end
function Native:GetCenter() return self.x,self.y end
function Native:GetAtlas() return self.atlas end
function Native:GetRegions() return unpack(self.regions or {}) end
function Native:GetChildren() return unpack(self.children or {}) end
function Native:IsMouseEnabled() return self.objectType=="Button" end
function Native:IsForbidden() return self.forbidden or false end
function Native:GetEffectiveAlpha() return self:GetAlpha()*(self.parent and self.parent:GetEffectiveAlpha() or 1) end
function C.native(parent,objectType,x,y,w,h,atlas)
    local n=setmetatable({parent=parent,objectType=objectType,x=x,y=y,w=w,h=h,atlas=atlas,children={},regions={}},Native)
    if parent and (objectType=="Frame" or objectType=="Button" or objectType=="Minimap") then table.insert(parent.children,n)
    elseif parent then table.insert(parent.regions,n) end
    return n
end
UIParent=C.native(nil,"Frame",500,500,1000,1000)
MinimapCluster=C.native(UIParent,"Frame",250,250,256,256)
local container=C.native(MinimapCluster,"Frame",250,250,215,226)
MinimapCluster.MinimapContainer=container
Minimap=C.native(container,"Minimap",250,250,198,198)
container.Minimap=Minimap
MinimapBackdrop=C.native(Minimap,"Frame",250,250,215,226)
MinimapCompassTexture=C.native(MinimapBackdrop,"Texture",250,250,215,226,"UI-HUD-Minimap-Frame")
MinimapCompassTextureUnderlay=C.native(MinimapBackdrop,"Texture",250,250,215,226,"UI-HUD-Minimap-Frame-Circle")
MinimapCompassTextureUnderlay.visible=false
Minimap.ZoomIn=C.native(Minimap,"Button",338,182,17,17)
Minimap.ZoomOut=C.native(Minimap,"Button",326,167,17,9)
ObjectiveTrackerFrame=C.native(UIParent,"Frame",710,145,260,220)
QuestObjectiveTracker=C.native(ObjectiveTrackerFrame,"Frame",710,135,260,190)
for _,module in ipairs({QuestObjectiveTracker,ObjectiveTrackerFrame}) do
    local primary=module==ObjectiveTrackerFrame
    local y=primary and 290 or 250
    local header=C.native(module,"Frame",710,y,260,primary and 32 or 26)
    module.Header=header
    header.Background=C.native(header,"Texture",710,y,primary and 300 or 280,primary and 40 or 30,
        primary and "ui-questtracker-primary-objective-header" or "UI-QuestTracker-Secondary-Objective-Header")
    header.Text=C.native(header,"FontString",685,y,200,14)
    header.MinimizeButton=C.native(header,"Button",832,y,16,16)
    if not primary then header.AddAnim={IsPlaying=function() return C.playing or false end} end
end
C_Texture={GetAtlasInfo=function(name)
    if name:lower():find("minimap") then return {width=215,height=226} end
    if name:lower():find("secondary") then return {width=280,height=30} end
    return {width=300,height=40}
end}

local Region={}
Region.__index=Region
-- Test-only texture identifiers may use legacy basenames. This stub does not read media files.
function Region:SetTexture(path)
    self.sourcePath=path
    if self.owner.setup or self.owner==C.minimapButton and path:match("^Interface\\")
        or self.mask and path:match("^Interface\\CharacterFrame\\") then
        self.path=path
    else
        self.path=assert(path:match("Media\\([%w\\]+)%.tga$") or path:match("Media\\([%w\\]+)%.blp$")):gsub("\\","/")
    end
    self.atlas=nil
end
function Region:SetAtlas(atlas) self.atlas=atlas; self.path=nil; self.sourcePath=nil end
function Region:SetTexCoord(...) self.uv={...} end
function Region:RemoveMaskTexture(mask) for i,m in ipairs(self.masks) do if m==mask then table.remove(self.masks,i); return end end end
function Region:SetAllPoints(target) self.all=target or self.owner end
function Region:SetPoint(a,target,b,x,y) self.x,self.y,self.point,self.relative=x,y,a,b end
function Region:SetSize(w,h) self.w,self.h=w,h end
function Region:SetText(text) self.text=text end
function Region:SetTextColor(...) self.textColor={...} end
function Region:SetColorTexture(...) self.color={...} end
function Region:SetJustifyH(side) self.justifyH=side end
function Region:SetJustifyV(side) self.justifyV=side end
function Region:SetAlpha(a) assert(a>=0 and a<=1); self.alpha=a end
function Region:SetDrawLayer(layer,sublevel) self.drawLayer,self.sublevel=layer,sublevel end
-- Ordered view for offline renders. Keep allocation order for equal levels.
function C.drawOrder(panel)
    local result={}
    for level=-8,7 do
        for _,tex in ipairs(panel.textures) do
            if (tex.sublevel or 0)==level then result[#result+1]=tex end
        end
    end
    return result
end
function Region:SetVertexColor(r,g,b) self.r,self.g,self.b=r,g,b end
function Region:SetBlendMode(b) self.blend=b end
function Region:SetVertexOffset(i,x,y) self.vertices=self.vertices or {}; self.vertices[i]={x,y} end
function Region:SetRotation(a) self.angle=a end
function Region:ClearAllPoints() self.all=nil end
function Region:AddMaskTexture(mask) assert(mask.owner==self.owner); table.insert(self.masks,mask) end
function Region:Show() self.shown=true end
function Region:Hide() self.shown=false end
function Region:SetShown(v) self.shown=v end
local Frame=setmetatable({},Native)
Frame.__index=Frame
function Frame:SetParent(p)
    if self==C.minimapButton and self.parent~=p then
        local siblings=self.parent and self.parent.children
        for i,child in ipairs(siblings or {}) do
            if child==self then table.remove(siblings,i); break end
        end
        if p then table.insert(p.children,self) end
    end
    self.parent=p
    if p and self.fixedStrata==false then self.strata=p:GetFrameStrata() end
    if p and self.fixedLevel==false then self.level=p:GetFrameLevel()+1 end
end
function Frame:RegisterEvent(k) self.events[k]=true; return true end
function Frame:UnregisterEvent(k) self.events[k]=nil end
function Frame:SetScript(k,v) self.scripts[k]=v end
function Frame:GetScript(k) return self.scripts[k] end
function Frame:Hide()
    local shown=self:IsShown()
    self.visible=false
    if shown and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Frame:Show()
    local shown=self:IsShown()
    self.visible=true
    if not shown and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:EnableMouse(v) assert(not v or self==C.minimapButton or self.setup); self.mouse=v end
function Frame:EnableKeyboard(v) assert(self.setup); self.keyboard=v end
function Frame:SetPropagateKeyboardInput(v) assert(self.setup and not C.combat); self.propagate=v end
function Frame:EnableMouseWheel(v) assert(not v); self.wheel=v end
function Frame:SetScale(v) self.scale=v end
local strata={BACKGROUND=true,LOW=true,MEDIUM=true,HIGH=true,DIALOG=true,
    FULLSCREEN=true,FULLSCREEN_DIALOG=true,TOOLTIP=true,BLIZZARD=true}
function Frame:SetFrameStrata(v)
    assert(strata[v],"invalid frame strata: "..tostring(v))
    self.strata,self.fixedStrata=v,true
end
function Frame:SetFixedFrameStrata(v) self.fixedStrata=v end
function Frame:SetFixedFrameLevel(v) self.fixedLevel=v end
function Frame:SetAlpha(v) self.alpha=v end
function Frame:SetFrameLevel(v) self.level,self.fixedLevel=v,true end
function Frame:SetSize(w,h) self.w,self.h=w,h end
function Frame:SetClipsChildren(value) self.clipsChildren=value end
function Frame:GetClipsChildren() return self.clipsChildren or false end
function Frame:SetPoint(a,target,b,x,y)
    -- Keep the most recent point for single-anchor fixtures. Updating one
    -- corner of a clip must leave its opposite corner in place.
    self.anchor,self.point,self.relativePoint,self.x,self.y=target,a,b,x,y
    self.points=self.points or {}
    local point={a,target or self.parent,b or a,x or 0,y or 0}
    for i,previous in ipairs(self.points) do
        if previous[1]==a then self.points[i]=point; return end
    end
    self.points[#self.points+1]=point
end
function Frame:GetNumPoints() return self.points and #self.points or 0 end
function Frame:GetPoint(index)
    local point=self.points and self.points[index or 1]
    if point then return unpack(point,1,5) end
end
function Frame:SetBackdrop(data) self.backdrop=data end
function Frame:SetBackdropColor(...) self.backdropColor={...} end
function Frame:SetBackdropBorderColor(...) self.borderColor={...} end
function Frame:SetText(text) self.text=text end
function Frame:SetAllPoints(t)
    self.anchor=t
    self.w,self.h=t:GetSize()
    self.points={{"TOPLEFT",t,"TOPLEFT",0,0},{"BOTTOMRIGHT",t,"BOTTOMRIGHT",0,0}}
end
function Frame:ClearAllPoints() self.points,self.anchor,self.point,self.relativePoint=nil,nil,nil,nil end
function Frame:GetCenter()
    if self==C.minimapButton and self.anchor then
        local x,y=self.anchor:GetCenter()
        return x+self.x,y+self.y
    end
    return Native.GetCenter(self)
end
function Frame:GetRect()
    local x,y=self:GetCenter()
    return x-self.w/2,y-self.h/2,self.w,self.h
end
function Frame:RegisterForClicks(...) assert(self==C.minimapButton); self.clicks={...} end
function Frame:RegisterForDrag(...) assert(self==C.minimapButton); self.dragButtons={...} end
function Frame:SetPassThroughButtons(...) assert(self==C.minimapButton); self.passThrough={...} end
function Frame:CreateTexture(_,layer,_,sub)
    local r=setmetatable({owner=self,layer=layer,sub=sub,shown=true,alpha=1,r=1,g=1,b=1,masks={}},Region)
    table.insert(self.textures,r); return r
end
function Frame:CreateMaskTexture()
    local r=setmetatable({owner=self,mask=true},Region); table.insert(self.masks,r); return r
end
function Frame:CreateFontString(_,layer,font)
    local r=setmetatable({owner=self,layer=layer,font=font},Region)
    table.insert(self.fontStrings,r); return r
end
function CreateFrame(kind,name,p,template)
    local isIcon=kind=="Button" and name=="SkycoatMinimapButton" and p==Minimap and not template
    local isSetup=kind=="Frame" and name=="SkycoatOnboarding" and p==UIParent
    local setup=isSetup or (p and p.setup)
    local anonymous=not name and (kind=="Frame" or setup and kind=="Button")
    local isList=kind=="Frame" and template=="SettingsListTemplate"
    local isButton=kind=="Button" and template=="UIPanelButtonTemplate" and p
    assert(isIcon or not template and (isSetup or anonymous) or not name and (isList or isButton))
    local f=setmetatable({events={},scripts={},parent=p,objectType=kind,template=template,setup=setup,
        textures={},masks={},children={},fontStrings={}},Frame)
    if isList then C.settings.setupList(f) end
    if isSetup then
        assert(not C.combat and not _G[name])
        _G[name]=f
    end
    if isIcon then
        assert(not C.minimapButton)
        C.minimapButton=f
        _G[name]=f
        table.insert(p.children,f)
    end
    table.insert(C.frames,f); return f
end
SkycoatMinimapButton=nil
SkycoatOnboarding=nil
-- Keep setup previews out of native HUD animation measurements.
C.setupGroups=dofile("tests/fixtures/native_flight_fixture.lua")(true)
GameTooltip={}
function GameTooltip:SetOwner(owner,anchor) self.owner,self.anchor=owner,anchor end
function GameTooltip:IsOwned(owner) return self.owner==owner end
function GameTooltip:SetText(text) self.lines={text} end
function GameTooltip:AddLine(text) self.lines[#self.lines+1]=text end
function GameTooltip:Show() self.shown=true end
function GameTooltip:Hide() self.shown=false; self.owner=nil end
function GetTime() return C.clock end
function GetPlayerFacing() return C.facing or 0 end
function GetServerTime() return 1800000000+math.floor(C.clock) end
function GetGameTime() return C.hour or 12,C.minute or 0 end
function InCombatLockdown() return C.combat end
Enum={WeatherType={Clear=0,Rain=1,Snow=2,Sandstorm=3,Miscellaneous=4}}
C_DateAndTime={IsDayTime=function() return C.day end}
C_Weather={GetCurrentWeather=function() C.reads=C.reads+1; return C.weather end}
C_EventUtils={IsEventValid=function() return true end}
SlashCmdList={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,msg) table.insert(C.messages,msg) end}

-- The client reads TOC metadata even when an optional addon's Lua never
-- runs. Keep file execution and the private namespace separate per addon.
C.addons,C.loaded,C.disabled,C.manifests,C.addonQueries={},{},{},{},{}
C.loadRequests={}
C.installed={Skycoat=true,Skycoat_Palettes=true,Skycoat_Preview=true,Skycoat_BetterBlizzFrames=true,Skycoat_FlareUI=true}
local function manifest(name)
    if C.manifests[name] then return C.manifests[name] end
    local folder=name
    local toc=io.open(folder.."/"..name..".toc")
    if not toc then
        folder="tests/addons/"..name
        toc=io.open(folder.."/"..name..".toc")
    end
    if not toc then return end
    local info={files={},folder=folder}
    for line in toc:lines() do
        local field,value=line:match("^##%s*([%w_%-]+):%s*(.-)%s*$")
        if field then info[field]=value end
        local path=line:gsub("\\","/"):match("^%s*([%w_/%-]+%.lua)%s*$")
        if path then info.files[#info.files+1]=path end
    end
    toc:close()
    C.manifests[name]=info
    return info
end
local function dependenciesReady(info)
    for dependency in (info.Dependencies or ""):gmatch("[^,%s]+") do
        if not C.loaded[dependency] then return false end
    end
    return true
end
-- Tests that simulate a specific client API can supply their own queries.
if not C_AddOns or C_AddOns.testClient then
    C_AddOns={testClient=true}
    local folders={}
    function C_AddOns.GetNumAddOns()
        folders={}
        for name in pairs(C.installed) do folders[#folders+1]=name end
        return #folders
    end
    function C_AddOns.GetAddOnName(i) return folders[i] end
    function C_AddOns.GetAddOnMetadata(id,key)
        local info=manifest(folders[id] or id)
        return info and info[key]
    end
    function C_AddOns.DoesAddOnExist(name) return C.installed[name]==true end
    function C_AddOns.GetAddOnEnableState(name) return C.disabled[name] and 0 or 2 end
    function C_AddOns.IsAddOnLoaded(name)
        C.addonQueries[name]=(C.addonQueries[name] or 0)+1
        return C.loaded[name]==true
    end
    function C_AddOns.LoadAddOn(name)
        C.loadRequests[name]=(C.loadRequests[name] or 0)+1
        if C.loaded[name] then return true end
        local info=manifest(name)
        if not C.installed[name] or not info then return false,"MISSING" end
        if C.disabled[name] then return false,"DISABLED" end
        if info.LoadOnDemand~="1" then return false,"NOT_DEMAND_LOADED" end
        if not dependenciesReady(info) then return false,"DEP_MISSING" end
        C.loadAddon(name)
        return true
    end
end
-- Cache each installed manifest separately from executing its Lua.
for folder in pairs(C.installed) do manifest(folder) end
function C.event(k,...)
    local name=k=="ADDON_LOADED" and ...
    local first=name and not C.loaded[name]
    if name then C.loaded[name],C.installed[name]=true,true end
    for _,f in ipairs(C.frames) do if f.events[k] then f.scripts.OnEvent(f,k,...) end end
    -- Model a single opportunity. Dependencies that arrive after the host
    -- cannot silently rescue the integration on an unrelated event.
    if first and not C.skipLoadWith then
        for folder,info in pairs(C.manifests) do
            if info.LoadOnDemand=="1" and info.LoadWith==name and C.installed[folder]
                and not C.disabled[folder] and not C.addons[folder] and dependenciesReady(info) then
                C.loadAddon(folder)
            end
        end
    end
end
function C.advance(dt)
    C.clock=C.clock+dt
    for _,f in ipairs(C.frames) do if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f,dt) end end
end
function C.layout(event)
    C.event(event)
    C.advance(0)
end
function C.run(seconds,rate)
    rate=rate or 20
    for i=1,math.floor(seconds*rate+.5) do C.advance(1/rate) end
end
function C.loadAddon(name)
    if C.addons[name] then return C.addons[name] end
    local info=assert(manifest(name),"missing TOC for "..name)
    assert(not C.disabled[name] and dependenciesReady(info),"unavailable addon "..name)
    local namespace={}
    C.addons[name]=namespace
    for _,path in ipairs(info.files) do assert(loadfile(info.folder.."/"..path))(name,namespace) end
    C.event("ADDON_LOADED",name)
    return namespace
end
function C.load(beforeLogin,reload)
    local A=C.loadAddon("Skycoat")
    if beforeLogin then beforeLogin(C,A) end
    C.event("PLAYER_LOGIN")
    C.event("PLAYER_ENTERING_WORLD",not reload,reload==true)
    C.event("LOADING_SCREEN_DISABLED")
    C.runtime=A.runtime
    return A
end

-- Observe actual method calls only for the duration of a test window.
-- The playback metatable also covers views bound before the window opened.
function C.observeProfiles(A)
    local calls={steps=0,resolutions=0,samples=0,updates=0,assignments=0}
    local restore={}
    local function observe(owner,key,counter,filter)
        local original=assert(owner[key])
        owner[key]=function(...)
            if not filter or filter(...) then calls[counter]=calls[counter]+1 end
            return original(...)
        end
        restore[#restore+1]=function() owner[key]=original end
    end
    observe(A,"advanceWeather","steps",function(_,_,_,_,_,dt) return dt>0 end)
    observe(A,"resolveWeatherProfile","resolutions")
    for _,def in ipairs(A.profileClasses) do observe(def,"sample","samples") end
    observe(getmetatable(A.newProfilePlayback()),"setClass","updates")
    observe(A.profileTextures,"assign","assignments")
    function calls.stop()
        for _,undo in ipairs(restore) do undo() end
    end
    return calls
end
function C.command(msg) SlashCmdList.SKYCOAT(msg) end
return C
