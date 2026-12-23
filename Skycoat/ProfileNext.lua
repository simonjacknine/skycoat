local _, A = ...
local available, readable = A.availableWeatherRegion, A.readableProfileValue
local versions = {["1.9.3-hotfix"]=true}
for patch=1,19 do versions["1.9."..patch]=true end
local function supported()
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = metadata and metadata("QuestTargets", "Version")
    return readable(version) and type(version)=="string" and (versions[version]
        or version:match("^1%.9%.7%-preview%.%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d%-%d%d%dZ$"))
end

local buttons = {"QuestTargetsMaster","QuestTargetsItemTree","QuestTargetsRareScannerMark","QuestTargetsMyTargets"}
local creationKeys = {QuestTargetsFrame="next", QuestTargetsTargetPicker="nextpicker"}
for _, name in ipairs(buttons) do creationKeys[name] = "nextbar" end
local observedMaster,observedBorder
local borderCheckPending=false
local function checkBorder()
    borderCheckPending=false
    if A.builtinWeatherTargetActive("nextbar") and rawequal(QuestTargetsMaster,observedMaster)
        and available(observedMaster) and not rawequal(observedMaster.barBorder,observedBorder) then
        A.weatherProfileChanged("nextbar")
    end
end
local observingCreation
local function observeCreation()
    if observingCreation or not hooksecurefunc then return end
    -- Next's first Refresh is deferred, and integrations allocate their secure
    -- buttons on demand. A name match schedules binding after creation returns.
    hooksecurefunc("CreateFrame", function(kind, name, parent, template)
        if not readable(name) then return end
        local key = creationKeys[name]
        if key and A.builtinWeatherTargetActive(key) then
            A.weatherProfileChanged(key)
        elseif not name and observedMaster and not observedBorder and not borderCheckPending
            and readable(kind) and kind=="Frame" and rawequal(parent,UIParent) and readable(template) and not template
            and A.builtinWeatherTargetActive("nextbar") and C_Timer and C_Timer.After then
            -- The plate is unnamed and master.barBorder is assigned after the
            -- constructor returns. Check identity once for this creation batch.
            borderCheckPending=true
            C_Timer.After(0,checkBorder)
        end
    end)
    observingCreation = true
end

local ownerMethods = {"SetParent","SetScale","SetFrameStrata"}
local placement = {"SetPoint","SetAllPoints","ClearAllPoints","SetParent","SetScale","SetFrameStrata"}
local artMethods = {"SetAtlas","SetTexture","SetColorTexture","SetTexCoord","SetRotation","AddMaskTexture",
    "RemoveMaskTexture","SetVertexOffset","ClearVertexOffsets","SetHorizTile","SetVertTile"}
local alphaMethods = {"SetAlpha","SetVertexColor"}
local function painted(region)
    local alpha = region:GetAlpha()
    if not A.finite(alpha) or alpha <= .002 then return false end
    if region.GetVertexColor then
        local _,_,_,vertex = region:GetVertexColor()
        return A.finite(vertex) and vertex > .002
    end
    return true
end

local function observer(key)
    local current = {}
    local function changed(region)
        if current[region] == nil or not A.builtinWeatherTargetActive(key) then return end
        -- A UIParent sibling cannot inherit a hide. Suppress stale pixels
        -- immediately, even when the layout budget is exhausted.
        if key~="nextbar" and A.profileRenderer:isBound(key) then
            A.profileRenderer:checkVisibility(key)
        end
        A.weatherProfileChanged(key)
    end
    local function faded(region)
        if current[region] == nil or not A.builtinWeatherTargetActive(key) then return end
        -- A detached overlay does not inherit the tracker's ancestor alpha.
        if key~="nextbar" then A.profileRenderer:syncBarAlpha(key) end
        local ok, visible = pcall(painted,region)
        visible = ok and visible
        if current[region] ~= visible then
            current[region] = visible
            changed(region)
        end
    end
    local function watch(region,methods,art)
        if not available(region) then return false end
        if region.IsAnchoringSecret then
            local restricted=region:IsAnchoringSecret()
            if not readable(restricted) or restricted then return false end
        end
        current[region] = painted(region)
        A.watchWeatherRegion(key,region,changed)
        A.watchWeatherMethods(key,region,methods,changed)
        A.watchWeatherMethods(key,region,alphaMethods,faded)
        if art then A.watchWeatherMethods(key,region,artMethods,changed) end
        return true
    end
    local function begin()
        if (InCombatLockdown and InCombatLockdown()) or not supported() then return false end
        for region in pairs(current) do current[region] = nil end
        observeCreation()
        return true
    end
    return watch,begin,changed
end

local function near(a,b,tolerance)
    return A.finite(a) and A.finite(b) and math.abs(a-b) <= (tolerance or .02)
end
local function unchangedCanvas(art)
    if art:GetNumMaskTextures() ~= 0 or not near(art:GetRotation(),0,.0001) then return false end
    for i=1,4 do
        local x,y=art:GetVertexOffset(i)
        if not near(x,0) or not near(y,0) then return false end
    end
    return true
end
local function rectMatches(region,reference,x,y,w,h)
    local rx,ry,rw,rh=region:GetRect()
    return near(region:GetEffectiveScale(),reference:GetEffectiveScale()) and near(rx,x,.6)
        and near(ry,y,.6) and near(rw,w,.6) and near(rh,h,.6)
end

-- Camelot's ButtonFrameTemplateNoPortrait uses fixed-size metal corners.
-- A full-window composition therefore names its exact local size. The straight
-- bottom tile is independently stretchable at all window sizes.
local watchWindow,beginWindow=observer("next")
local windowPieces={
    {"TopEdge","_ui-frame-metal-edgetop",8069118}, {"BottomEdge","_ui-frame-metal-edgebottom",8069118},
    {"LeftEdge","!ui-frame-metal-edgeleft",8069114}, {"RightEdge","!ui-frame-metal-edgeright",8069114},
    {"TopLeftCorner","ui-frame-metal-cornertopleft",8069116}, {"TopRightCorner","ui-frame-metal-cornertopright",8069116},
    {"BottomLeftCorner","ui-frame-metal-cornerbottomleft",8069116}, {"BottomRightCorner","ui-frame-metal-cornerbottomright",8069116},
}
local function window(_,layouts)
    if not beginWindow() then return end
    local frame=QuestTargetsFrame
    if not watchWindow(frame,ownerMethods) or not A.edgeVisible(frame)
        or not rawequal(frame:GetParent(),UIParent) or frame:GetFrameStrata() ~= "MEDIUM" then return end
    local x,y,w,h=frame:GetRect()
    if not (A.finite(x) and A.finite(y) and A.finite(w) and w >= 281.5 and w <= 700.5
        and A.finite(h) and h >= 197.5 and h <= 900.5) then return end
    local slice,bg,title=frame.NineSlice,frame.Bg,frame.TitleContainer
    local function child(obj,parent)
        return watchWindow(obj,placement) and rawequal(obj:GetParent(),parent) and A.edgeVisible(obj)
    end
    if not child(slice,frame) or not rectMatches(slice,frame,x,y,w,h)
        or not child(bg,frame) or not rectMatches(bg,frame,x+6,y+2,w-8,h-22)
        or not child(title,frame) or not rectMatches(title,frame,x+30,y+h-21,w-54,20) then return end
    for _,edge in ipairs(windowPieces) do
        local part=slice[edge[1]]
        if not watchWindow(part,placement,true) or not rawequal(part:GetParent(),slice) or not A.edgeVisible(part)
            or not painted(part) or A.edgeAtlas(part) ~= edge[2] or A.profileArtwork.sheet(part) ~= edge[3]
            or not A.profileArtwork.unmasked(part) or not A.profileArtwork.original(part,part:GetSize())
            or part:GetHorizTile() ~= (edge[3]==8069118) or part:GetVertTile() ~= (edge[3]==8069114) then return end
    end
    if not rectMatches(slice.TopEdge,slice,x+87,y+h-79,w-180,95)
        or not rectMatches(slice.BottomEdge,slice,x+87,y-8,w-180,100)
        or not rectMatches(slice.LeftEdge,slice,x-8,y+92,95,h-171)
        or not rectMatches(slice.RightEdge,slice,x+w-93,y+92,95,h-171)
        or not rectMatches(slice.TopLeftCorner,slice,x-8,y+h-79,95,95)
        or not rectMatches(slice.TopRightCorner,slice,x+w-93,y+h-79,95,95)
        or not rectMatches(slice.BottomLeftCorner,slice,x-8,y-8,95,100)
        or not rectMatches(slice.BottomRightCorner,slice,x+w-93,y-8,95,100) then return end
    local id=("QuestTargets-Window-Metal-%dx%d"):format(math.floor(w+.5),math.floor(h+.5))
    if layouts[id] then return id,slice,slice,w,h end
    local bw,bh=slice.BottomEdge:GetSize()
    return "QuestTargets-Window-Metal-Bottom",slice,slice.BottomEdge,bw,bh
end

-- The secure picker changes its list height for search, pagination and
-- gamepad hints. Only its fixed top rule is a measured weather surface.
local watchPicker,beginPicker=observer("nextpicker")
local function picker(_,_,prepare)
    if not beginPicker() then return end
    local panel=QuestTargetsTargetPicker
    if not watchPicker(panel,ownerMethods) or not rawequal(panel:GetParent(),UIParent)
        or panel:GetFrameStrata()~="DIALOG" or not available(panel.title) or not available(panel.combatHint) then return end
    local header=panel.title:GetParent()
    if not watchPicker(header,placement) or not rawequal(header:GetParent(),panel)
        or not rawequal(header,panel.combatHint:GetParent()) then return end
    local w,h=panel:GetSize()
    if not (near(w,268,.6) and A.finite(h) and h>=59.5 and h<=316.5) then return end
    local dormant=prepare and not (A.edgeVisible(panel) and A.edgeVisible(header))
    if dormant and near(panel:GetNumPoints(),0,0) then
        -- Before the first secure launch Next! has no screen position.
        -- Validate the local attachment to prepare for an opening in combat.
        local hw,hh=header:GetSize()
        if not near(hw,268,.6) or not near(hh,31,.6)
            or not near(header:GetEffectiveScale(),panel:GetEffectiveScale())
            or not A.profileArtwork.anchored(header,"TOPLEFT",panel,"TOPLEFT",0,0) then return end
    else
        local x,y=panel:GetRect()
        if not A.finite(x) or not A.finite(y) or not rectMatches(header,panel,x,y+h-31,268,31) then return end
    end
    return "QuestTargets-Picker-Header-268x31",panel,header,268,31,nil,nil,dormant
end

-- QuestTargets Master.lua: a row or column of equal compass
-- buttons. The plate is a separate BACKGROUND-strata frame. The master picker
-- arrow sits two levels above its compass, the lock at HIGH and picker/editor
-- at DIALOG. Those controls and TOOLTIP keep their native draw/input priority.
local watchBar,beginBar,barChanged=observer("nextbar")
local faceChanges={"SetNormalTexture","SetPushedTexture","SetNormalAtlas","SetPushedAtlas"}
local atlasCuts={0,.25,.75,1}
local bands={[0]="Plate","Fill","Rim"}
local dividerRatios={DividerWindrose=1/6,DividerBrassPin=1/13,DividerBronzeChain=2/13,TargetBarDivider=0}
local textureDir="Interface\\AddOns\\QuestTargets\\Textures\\"

local function asset(part,filename)
    if not available(part) or not unchangedCanvas(part) or part:GetAtlas() then return false end
    local expected=textureDir..filename
    local file=part:GetTextureFilePath()
    if not readable(file) then return false end
    if type(file)=="string" then return file:lower():gsub("/","\\"):gsub("%.tga$","")==expected:lower() end
    if GetFileIDFromPath and part.GetTextureFileID then
        local id=GetFileIDFromPath(expected..".tga")
        return A.finite(id) and id>0 and near(id,part:GetTextureFileID(),0)
    end
    return false
end

local function crop(part,l,r,t,b,vertical)
    local ax,ay,bx,by,cx,cy,dx,dy=part:GetTexCoord()
    if vertical then
        return near(ax,l,.0001) and near(ay,b,.0001) and near(bx,r,.0001) and near(by,b,.0001)
            and near(cx,l,.0001) and near(cy,t,.0001) and near(dx,r,.0001) and near(dy,t,.0001)
    end
    return near(ax,l,.0001) and near(ay,t,.0001) and near(bx,l,.0001) and near(by,b,.0001)
        and near(cx,r,.0001) and near(cy,t,.0001) and near(dx,r,.0001) and near(dy,b,.0001)
end

local function centred(part,reference,x,y,w,h)
    local cx,cy=reference:GetCenter()
    return A.finite(cx) and A.finite(cy) and rectMatches(part,reference,cx+x-w/2,cy+y-h/2,w,h)
end
local anchored=A.profileArtwork.anchored

local function face(button,part,filename,size)
    -- Button state owns texture visibility, both pressed and released use the
    -- same painted footprint even when the other state's texture is hidden.
    return watchBar(part,placement,true) and rawequal(part:GetParent(),button)
        and painted(part) and asset(part,filename) and crop(part,-.5/256,255.5/256,-6.5/256,249.5/256,false)
        and centred(part,button,0,0,size,size)
end

local function plateParts(border,d,span,v,band)
    if not readable(border.plate) or type(border.plate)~="table" then return false end
    for i=1,3 do
        local part=border.plate[i]
        if not readable(part) then return false end
        local length=i==2 and span or d/2
        if band~=nil and length>0 then
            local offset=(i-2)*(span/2+d/4)
            local dx,dy=v and 0 or offset,v and -offset or 0
            if not watchBar(part,placement,true) or not A.edgeVisible(part) or not painted(part)
                or not rawequal(part:GetParent(),border) or not asset(part,"TargetBarPlate")
                or not crop(part,atlasCuts[i],atlasCuts[i+1],band/4,(band+1)/4,v)
                or not anchored(part,"CENTER",border,"CENTER",dx,dy)
                or not centred(part,border,dx,dy,v and d or length,v and length or d) then return false end
        elseif part and (not watchBar(part,placement,true) or A.actionRegionVisible(part)) then return false end
    end
    return true
end

local function dividerStyle(border,count,d,gap,v)
    local n,parts=border.dividerCount,border.dividers
    if not readable(n) or not readable(parts) or type(parts)~="table" or n~=1 and n~=count then return end
    local style=border.dividerStyle
    if not readable(style) or type(style)~="table" or not readable(style.texture) then return end
    local ratio=dividerRatios[style.texture]
    local pixel=border.dividerPixel
    if not ratio or not A.finite(pixel) or pixel<=0 then return end
    local function snap(value) return math.floor(value/pixel+.5)*pixel end
    local length=snap(math.max(8,d-8))
    local width=snap(math.max(3,math.min(6,gap)))
    if ratio>0 then width=math.max(pixel,snap(math.min(length*ratio,gap+d*.1))) end
    for i=1,3 do
        local part=parts[i]
        if not readable(part) then return end
        if i<n then
            if not watchBar(part,placement,true) or not A.edgeVisible(part) or not painted(part) or not rawequal(part:GetParent(),border)
                or not asset(part,style.texture) or not crop(part,0,1,0,1,v) then return end
            -- Dividers are pixel-snapped along the centreline between buttons.
            local pw,ph=part:GetSize()
            if not near(pw,v and length or width,.1) or not near(ph,v and width or length,.1)
                or not near(part:GetEffectiveScale(),border:GetEffectiveScale()) then return end
            local cx,cy=border:GetCenter()
            local x,y=part:GetCenter()
            local along=(i-n/2)*(d+gap)
            if not near(x,cx+(v and 0 or along),pixel/2+.1)
                or not near(y,cy-(v and along or 0),pixel/2+.1) then return end
        elseif part and (not watchBar(part,placement,true) or A.actionRegionVisible(part)) then return end
    end
    return n==1 and "" or "-"..style.texture
end

-- On bare bars the gaps between buttons cannot carry a deposit. Fit the
-- shared pose lists at layout time, keeping just one gust for the full run.
local lastStrip,lastLayout,lastFit
local function bareProfile(id,strip,count,vertical,d,gap,w,h)
    if lastStrip==strip and lastLayout==id then return lastFit end
    local face=strip.compass
    local rows={}
    local function append(source,sx,sy,x,y)
        local row={}
        for k,value in pairs(source) do row[k]=value end
        row.x,row.y=source.x*sx+x,source.y*sy-y
        row.width,row.height=source.width*sx,source.height*sy
        rows[#rows+1]=row
    end
    for _,row in ipairs(strip.layers) do
        if row.class=="icewind" or row.class=="snowdrift" or row.class=="wind" then
            append(row,w/strip.width,h/strip.height,0,0)
        end
    end
    for i=1,count do
        local offset=(i-1)*(d+gap)
        for _,row in ipairs(face.layers) do
            local class=row.class
            local top=class=="snow" or class=="snowfall" or class=="rain" or class=="storm" or class=="lightning"
            local bottom=class=="icefringe" or class=="meltwater" or class=="runoff"
            if class~="icewind" and class~="snowdrift"
                and (not vertical or (not top or i==1) and (not bottom or i==count)) then
                append(row,d/face.width,d/face.height,vertical and 0 or offset,vertical and offset or 0)
            end
        end
    end
    lastStrip,lastLayout,lastFit=strip,id,{width=w,height=h,layers=rows}
    return lastFit
end

-- Every compass is a UIParent sibling, even when a single strip covers
-- the whole row. A still-visible first button cannot certify the others.
local preparedMaster,preparedBorder,preparedPlate,preparedMembers
local function sameGroup()
    if not preparedMembers or not rawequal(QuestTargetsMaster,preparedMaster)
        or not rawequal(preparedMaster.barBorder,preparedBorder)
        or A.actionRegionVisible(preparedBorder)~=preparedPlate then return false end
    local count=0
    for _,name in ipairs(buttons) do
        local b=_G[name]
        if A.actionRegionVisible(b) then
            count=count+1
            if not rawequal(b,preparedMembers[count]) then return false end
        end
    end
    return count==#preparedMembers
end

local function bar(_,layouts,prepare)
    if not beginBar() then return end
    observedMaster,observedBorder=nil,nil
    local master=QuestTargetsMaster
    if not watchBar(master,ownerMethods) then return end
    local d=master:GetHeight()
    if not A.finite(d) or d<18 or d>120 or not near(d,math.floor(d+.5)) or not near(d,master:GetWidth())
        or not rawequal(master:GetParent(),UIParent) then return end
    d=math.floor(d+.5)
    local border=master.barBorder
    if not readable(border) or border and not watchBar(border,placement) then return end
    observedMaster,observedBorder=master,border
    local members,protected={},false
    for i,name in ipairs(buttons) do
        local b=_G[name]
        if not readable(b) or b and not watchBar(b,i==1 and ownerMethods or placement) then return end
        if b and b.IsProtected then
            local locked=b:IsProtected()
            if not readable(locked) or locked then protected=true end
        end
        if b and A.actionRegionVisible(b) then
            if i>1 and (not readable(b.inBar) or not b.inBar) then return end
            A.watchWeatherMethods("nextbar",b,faceChanges,barChanged)
            if b:GetObjectType()~="Button" or not rawequal(b:GetParent(),UIParent) or b:GetFrameStrata()~="MEDIUM"
                or not near(b:GetWidth(),d) or not near(b:GetHeight(),d)
                or not face(b,b:GetNormalTexture(),"QuestCompassUp",d)
                or not face(b,b:GetPushedTexture(),"QuestCompassDown",d) then return end
            members[#members+1]=b
        end
    end
    local first,count=members[1],#members
    if not first then return end
    if first~=master and (not anchored(first,"CENTER",master,"CENTER",0,0) or not centred(first,master,0,0,d,d)) then return end
    local decorated=A.actionRegionVisible(border)
    local band,v,gap
    if decorated then
        band,v=border.plateBand,border.plateVertical
        if not readable(band) or band~=nil and not bands[band] or not readable(v) or type(v)~="boolean" then return end
    end
    if count>1 then
        local second=members[2]
        if not readable(second.barEdge) or second.barEdge~="BOTTOM" and second.barEdge~="RIGHT" then return end
        local vertical=second.barEdge=="BOTTOM"
        if decorated and v~=vertical then return end
        gap,v=second.barGap,vertical
        if not A.finite(gap) or gap<0 or gap>32 or gap~=math.floor(gap) then return end
    else gap=0 end
    for i=2,count do
        local offset=(i-1)*(d+gap)
        if not anchored(members[i],v and "TOP" or "LEFT",members[i-1],v and "BOTTOM" or "RIGHT",
            v and 0 or gap,v and -gap or 0) or not centred(members[i],first,v and 0 or offset,v and -offset or 0,d,d) then return end
    end
    local span=(count-1)*(d+gap)
    local w,h=d+(v and 0 or span),d+(v and span or 0)
    local dx,dy=v and 0 or span/2,v and -span/2 or 0
    if not near(master.barWidth,w) or not near(master.barHeight,h) then return end
    local suffix=""
    if decorated then
        if not rawequal(border:GetParent(),UIParent) or border:GetFrameStrata()~="BACKGROUND"
            or not rawequal(border.barAnchor,first) or not anchored(border,"CENTER",first,"CENTER",dx,dy)
            or not centred(border,first,dx,dy,w,h) or not near(border.plateDiameter,d)
            or not near(border.plateSpan,span) or not plateParts(border,d,span,v,band) then return end
        suffix=dividerStyle(border,count,d,gap,v)
        if not suffix then return end
    end
    if prepare then
        preparedMaster,preparedBorder,preparedPlate,preparedMembers=master,border,decorated,members
        A.protectedNextBar=protected
    end
    if not band and count==1 then return "QuestTargets-Compass",first,first,d,d end
    local id="QuestTargets-"..(bands[band] or "Bare").."-"..(v and "V" or "H")..count
    if count>1 then id=id.."-"..d.."x"..gap..suffix end
    -- Only after validating all faces, gaps and plate parts. A dedicated
    -- layout always wins. The weather strip uses the verified outer span,
    -- measured from the first button's top left even on a bare row.
    if not layouts[id] then
        local strip=layouts[v and "QuestTargets-Wind-V" or "QuestTargets-Wind-H"]
        if strip then
            local anchor=band and border or first
            if strip.compass and not band then
                strip=bareProfile(id,strip,count,v,d,gap,w,h)
            elseif strip.compass and count==1 then
                strip=strip.compass
            end
            return id,anchor,anchor,w,h,nil,strip
        end
    end
    if band then return id,border,border,w,h end
    -- Without a plate the remaining compasses are still linked to the first.
    -- The profile's square reference canvas is that first compass. Authored
    -- offsets to subsequent members can extend beyond its bounds.
    return id,first,first,d,d
end

A.whenAddonLoaded("QuestTargets",function()
    A.profileVisibilityChecks.nextbar=sameGroup
    A.profileVisibilityChecks.nextpicker=function(panel,header)
        return rawequal(panel,QuestTargetsTargetPicker) and available(panel.title)
            and rawequal(header,panel.title:GetParent())
    end
    A.registerBuiltinWeatherTarget("next",window)
    A.registerBuiltinWeatherTarget("nextpicker",picker)
    A.registerBuiltinWeatherTarget("nextbar",bar)
end)
