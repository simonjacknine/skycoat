local _, A = ...
local horizontal, vertical = "Blizzard-ActionBar-Horizontal", "Blizzard-ActionBar-Vertical"
local framedHorizontal, framedVertical = "UI-HUD-ActionBar-Frame-Horizontal", "UI-HUD-ActionBar-Frame-Vertical"
local readable, available = A.readableProfileValue, A.availableWeatherRegion
-- Bar identity belongs to the validated host, including when a pack provides
-- an exact RegisterProfile override instead of the built-in strip bank.
A.nativeActionBars=setmetatable({}, {__mode="k"})
local forms = {
    [horizontal]={width=562, height=45, maxInset=1.5, flanks={left=5,right=5,top=-8}},
    [vertical]={width=45, height=562, sides=true, flanks={left=4,right=4,top=-8}},
    [framedHorizontal]={width=572, height=56, main=true, maxInset=5.5, flanks={left=5.5,right=3.5,top=1.5}},
    [framedVertical]={width=55, height=573, sides=true, main=true, flanks={left=4,right=4,top=-8}},
}

local function gridSize(count, padding)
    return count*45 + (count-1)*padding
end
local function inRange(value, minimum, maximum)
    return A.finite(value) and value >= minimum and value <= maximum and value == math.floor(value)
end
local function layoutID(base, columns, rows, padding)
    local sides = forms[base].sides
    if padding == 2 and columns == (sides and 1 or 12) and rows == (sides and 12 or 1) then return base end
    return base.."-"..columns.."x"..rows.."-P"..padding
end
local function layoutForm(layout)
    if forms[layout] then return forms[layout] end
    local base, x, y, p = layout:match("^(.-)%-(%d+)x(%d+)%-P(%d+)$")
    if base ~= horizontal and base ~= vertical and base ~= framedHorizontal and base ~= framedVertical then return end
    local family = forms[base]
    local columns, rows, padding = tonumber(x), tonumber(y), tonumber(p)
    -- Forever's Edit Mode sliders have 6–12 icons, 1–4 rows (columns when
    -- vertical), 2–10 units of padding, and an independent 50–200% icon scale.
    if not inRange(columns,1,12) or not inRange(rows,1,12) or not inRange(columns*rows,6,12)
        or not inRange(family.sides and columns or rows,1,4) or not inRange(padding,2,10)
        or layoutID(base,columns,rows,padding) ~= layout then return end
    local form = {sides=family.sides, main=family.main,
        width=gridSize(columns,padding)+(family.main and 10 or 0), height=gridSize(rows,padding)+(family.main and 11 or 0)}
    forms[layout] = form
    return form
end

local function validStrip(strip, maxInset)
    return readable(strip) and type(strip) == "table" and A.finite(strip.depth) and strip.depth > 0
        and readable(strip.inset) and (strip.inset==nil or A.finite(strip.inset)
            and strip.inset>=0 and strip.inset<=(maxInset or 0))
        and readable(strip.thaw) and (strip.thaw == nil or A.validWeatherPhases(strip.thaw))
end
local function addLayer(layers, row, strip, point, relative, x, w, h, top)
    local layer = {class=row.class, phases=strip.phases, thaw=strip.thaw, frameSeconds=strip.frameSeconds,
        point=point, relativePoint=relative, x=x, y=-(top or strip.inset or 0), width=w, height=h,
        fracture=strip.fracture, loop=strip.loop, minEffect=row.minEffect, snowCover=row.snowCover}
    if not A.validWeatherLayer(layer) then return false end
    -- A strip can touch the button canvas. Only tangent or outward
    -- translation keeps the complete authored strip outside the buttons.
    local split=A.profileFracture(layer)
    if split and (split.flipbook or point=="BOTTOMLEFT" and split.y<0 or point=="TOPRIGHT" and split.x>0
        or point=="TOPLEFT" and split.x<0) then layer.fracture=nil end
    layers[#layers+1]=layer
    return true
end
-- Side motion is independent of the top strip. The main frame has a
-- narrow rim inside its bounds. All bare grids use external lanes only.
local function addFlanks(layers,form,row)
    local edge=form.flanks
    local l,r=row.left,row.right
    if not edge or row.flanks~=true or not readable(row.top) or row.top~=nil or row.snowCover
        or not validStrip(l) or not validStrip(r) or l.depth>edge.left or r.depth>edge.right
        or not readable(l.loop) or not l.loop or not readable(r.loop) or not r.loop then return false end
    local inset=form.main and not form.sides
    local x1=inset and 0 or -l.depth
    local x2=inset and form.width-r.depth or form.width
    local h=form.height-edge.top
    local offset=form.drop or 0
    return addLayer(layers,row,l,"TOPLEFT","TOPLEFT",x1,l.depth,h,edge.top)
        and addLayer(layers,row,r,"TOPLEFT","TOPLEFT",x2,r.depth,(form.rightHeight or form.height)-edge.top-offset,edge.top+offset)
end
local function addSurface(layers,form,row)
    if not validStrip(row.top,form.maxInset) or form.sides and row.snowCover then return false end
    local left, right = 0, 0
    if form.sides then
        if not validStrip(row.left) or not validStrip(row.right) then return false end
        left, right = row.left.depth, row.right.depth
    end
    -- The top owns both outside corners. The side images stop at its lower edge.
    local span = (form.topWidth or form.width)+left+right
    if not A.finite(span) or not addLayer(layers,row,row.top,"BOTTOMLEFT","TOPLEFT",-left,span,row.top.depth) then return false end
    if form.topWidth then
        -- Horizontal grids fill from bottom left. The short top row exposes
        -- a second ledge one pitch down, after the last occupied button.
        local x=form.topWidth+form.padding
        if not addLayer(layers,row,row.top,"BOTTOMLEFT","TOPLEFT",x,form.width-x,row.top.depth,
            form.drop+(row.top.inset or 0)) then return false end
        layers[#layers].extendCover=row.snowCover
    end
    if not form.sides then return true end
    if not addLayer(layers,row,row.left,"TOPRIGHT","TOPLEFT",0,left,form.height)
        or not addLayer(layers,row,row.right,"TOPLEFT","TOPRIGHT",0,right,form.rightHeight or form.height) then return false end
    if form.rightHeight then
        -- Vertical grids fill from top left. Continue below the short
        -- rightmost column on the exposed edge of its neighbour.
        local y=form.rightHeight+form.padding
        return addLayer(layers,row,row.right,"TOPLEFT","TOPRIGHT",-45-form.padding,right,form.height-y,y)
    end
    return true
end
local function makeProfile(form, strips)
    if not readable(strips) or type(strips) ~= "table" or #strips == 0 then return end
    local count = 0
    for i in pairs(strips) do
        if not A.finite(i) or i < 1 or i > #strips or i ~= math.floor(i) then return end
        count = count+1
    end
    if count ~= #strips then return end
    local layers, hasCovers, underlay = {}, false, false
    -- The stock frame starts six units above the buttons. On the bare
    -- 12-slot grid, the painted rim starts inside the transparent margin.
    -- Keep inset art below the child button containers on both layouts.
    for _, row in ipairs(strips) do
        if not readable(row) or type(row)~="table" or not readable(row.snowCover) or not readable(row.flanks) then return end
        if row.flanks~=nil then
            if not addFlanks(layers,form,row) then return end
            if form.main and not form.sides then underlay=true end
        else
            if not addSurface(layers,form,row) then return end
            if (row.top.inset or 0)>0 then underlay=true end
            if row.snowCover then hasCovers=true end
        end
    end
    return {width=form.width, height=form.height, layers=layers, atContainerLevel=underlay}, hasCovers
end

-- A palette pack can share a strip sequence across bars and orientations.
-- Asymmetric strips can target one bar without replacing the other profiles.
local templates=setmetatable({}, {__mode="k"})
function A.registerActionBarPalette(layout, strips, onlyKey, fitGrid)
    if not readable(layout) or type(layout) ~= "string" or not readable(strips) or not readable(onlyKey) then return false end
    local form = layoutForm(layout)
    if not form or not readable(fitGrid) or fitGrid~=nil and (fitGrid~=true or not form.flanks) then return false end
    if onlyKey~=nil and (type(onlyKey)~="string" or not A.actionBarNames[onlyKey]
        or form.main and onlyKey~="actionbar") then return false end
    local profile, hasCovers
    if strips ~= nil then
        profile, hasCovers = makeProfile(form, strips)
        if not profile then return false end
    end
    for key in pairs(A.actionBarNames) do
        if (not onlyKey or key==onlyKey) and (not form.main or key == "actionbar") then
            -- Share the compiled rows but give adjacent bars independent draws.
            local target = profile
            if hasCovers then
                target = {width=form.width, height=form.height, layers=profile.layers,
                    atContainerLevel=profile.atContainerLevel, snowCoverSalt=A.moduleSalts[key]}
            end
            if target and fitGrid then templates[target]=strips end
            A.registerWeatherProfile(key, layout, target)
        end
    end
    return true
end

local function fitDeposits(profile,family)
    -- Sample a continuous window of the master for a shorter ledge. The
    -- missing cell in a stepped outline is also skipped in texture space.
    -- Animated books always retain their own cell coordinates.
    local width,height=profile.width,profile.height
    for _,layer in ipairs(profile.layers) do
        if not layer.loop and not layer.fracture and not layer.frameSeconds then
            if not family.sides and width<family.width then
                local start=((family.width-width)/2+layer.x)/family.width
                layer.crop={start,start+layer.width/family.width,0,1}
            elseif family.sides and height<family.height and layer.point~="BOTTOMLEFT" then
                local start=((family.height-height)/2-layer.y)/family.height
                layer.crop={0,1,start,start+layer.height/family.height}
            end
        end
    end
end

-- Only explicitly reusable banks can supply another grid. Prefer an exact
-- authored layout. Keep at most one derived profile per bar, shared by all
-- icon scales, with the original phase paths and native animation books.
local function gridProfile(binding,layouts,base,id,width,height,padding,last)
    if layouts[id] then return layouts[id] end
    local source=layouts[base]
    local strips=templates[source]
    if not strips then return end
    if binding.source==source and binding.id==id then return binding.profile end
    local family=forms[base]
    local form={width=width,height=height,sides=family.sides,main=family.main,
        maxInset=family.maxInset,flanks=family.flanks,padding=padding}
    if family.main then
        -- The stock border surrounds the entire bounding rectangle.
        form.width,form.height=width+10,height+11
    elseif last>0 then
        if family.sides then form.rightHeight=gridSize(last,padding)
        else form.topWidth,form.drop=gridSize(last,padding),45+padding end
    end
    local profile=makeProfile(form,strips)
    if not profile then return end
    fitDeposits(profile,family)
    profile.snowCoverSalt=source.snowCoverSalt
    binding.source,binding.id,binding.profile=source,id,profile
    return profile
end

local function checked(value)
    if not readable(value) then error("restricted action bar field") end
    return value
end
local function near(a, b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .01
end

-- Edit Mode owns the secure setting methods. Observe the resulting frame
-- changes and the layout commit/exit events, including square rotations.
local barChanges = {"SetParent", "SetScale"}
local artChanges = {"SetParent", "SetScale", "SetPoint", "ClearAllPoints", "SetAllPoints",
    "SetAtlas", "SetTexture", "SetColorTexture", "SetTexCoord", "SetRotation", "SetVertexOffset", "ClearVertexOffsets",
    "AddMaskTexture", "RemoveMaskTexture"}
local alpha = {"SetAlpha", "SetVertexColor"}
local function shownAlpha(region)
    if not available(region) then return false end
    local ok, value = pcall(region.GetEffectiveAlpha or region.GetAlpha, region)
    if not ok or not A.finite(value) or value <= .002 then return false end
    if region.GetVertexColor then
        local success, _, _, _, opacity = pcall(region.GetVertexColor, region)
        return success and A.finite(opacity) and opacity > .002
    end
    return true
end
local function observe(binding, region, methods)
    if not available(region) then return false end
    binding.observed[region] = shownAlpha(region)
    A.watchWeatherRegion(binding.key, region, binding.changed)
    A.watchWeatherMethods(binding.key, region, alpha, binding.faded)
    if methods then A.watchWeatherMethods(binding.key, region, methods, binding.changed) end
    return true
end

-- The contour adapters inspect all the buttons. Their module-level ownership
-- signals suffice here, even when the suite keeps a visible Blizzard holder.
local init = {"Init", "Refresh"}
local build = {"Build"}
local function claimed(binding)
    local flare = checked(FlareUI)
    if flare then
        local module = checked(flare.ActionBars)
        A.watchWeatherMethods(binding.key, module, init, binding.invalidate)
        local db = checked(flare.db)
        local profile = db and checked(db.profile)
        local bars = profile and checked(profile.actionbars)
        if bars and checked(bars.enabled) then return true end
        -- Refresh installs permanent range and cooldown hooks on first use.
        -- The module remembers them even if the preference later changes.
        if module and (checked(module.RangeHooked) or checked(module.CooldownHooked)) then return true end
    end
    local day = checked(DaylightUI)
    if day then
        local module = checked(day:GetModule("ActionBars"))
        local ns = module and checked(module.ns)
        local bars = ns and checked(ns.Bars)
        A.watchWeatherMethods(binding.key, bars, build, binding.invalidate)
        if bars and checked(bars.built) or checked(_G[binding.dayHolder]) then return true end
    end
    return false
end

-- Mainline/MainActionBar.xml centers the stretched stock border asymmetrically
-- around the grid, with offsets (-6,+6) and (+4,-5) in the texture's units.
-- EditModeSetScale scales this texture independently of its parent.
local function stockBorder(art, bar, w, h)
    if not art.GetTexCoord or not A.originalEdgeUV(art, w, h) then return false end
    if art.GetNumMaskTextures and checked(art:GetNumMaskTextures()) ~= 0 then return false end
    if art.GetVertexOffset then
        for i=1,4 do
            local x, y = art:GetVertexOffset(i)
            if not near(x, 0) or not near(y, 0) then return false end
        end
    end
    if art.GetNumPoints then
        local count = art:GetNumPoints()
        if not A.finite(count) or count ~= 2 then return false end
        for i=1,2 do
            local _, relative = art:GetPoint(i)
            if checked(relative) ~= bar then return false end
        end
    end
    return true
end
local function framed(binding, bar, art, x, y, w, h, factor, dormant)
    if not binding.observed[art] or checked(art:IsShown())~=true or not dormant and not A.edgeVisible(art)
        or checked(art:GetParent()) ~= bar or checked(art:GetObjectType()) ~= "Texture"
        or A.edgeAtlas(art) ~= "ui-hud-actionbar-frame" then return end
    local barScale, artScale = bar:GetEffectiveScale(), art:GetEffectiveScale()
    if not (A.finite(barScale) and barScale > 0 and A.finite(artScale) and artScale > 0) then return end
    local ratio = artScale / barScale
    local ax, ay, aw, ah = art:GetRect()
    if not (near(ratio, factor) and near(ax, x/ratio-6) and near(ay, y/ratio-5)
        and near(aw, w/ratio+10) and near(ah, h/ratio+11) and stockBorder(art, bar, aw, ah)) then return end
    return aw*ratio, ah*ratio
end

local function nativeArtwork(binding, layouts)
    for id in pairs(layouts) do
        local form = layoutForm(id)
        if form and (binding.main or not form.main) then return true end
    end
    return false
end

local function resolve(binding, layouts, prepare)
    local key = binding.key
    binding.watching = A.builtinWeatherTargetActive(key) and nativeArtwork(binding, layouts)
    for region in pairs(binding.observed) do binding.observed[region] = nil end
    if not binding.watching then return end
    if claimed(binding) then return end
    local bar = _G[A.actionBarNames[key]]
    if not observe(binding, bar, barChanges) then return end
    -- InCombat bars are hidden precisely when the layout is safe to bind.
    -- Prepare their panel without subscribing it to any weather class.
    local dormant=prepare and checked(bar.visibility)=="InCombat" and checked(bar:IsShown())==false
    if not dormant and not A.edgeVisible(bar)
        or checked(bar:GetParent()) ~= UIParent or checked(bar:GetObjectType()) ~= "Frame"
        or checked(bar.buttonTemplate) ~= binding.template or checked(bar.isNormalBar) ~= true
        or A.specialActionMode() then return end
    local selection = checked(bar.Selection)
    if selection and (not observe(binding, selection) or checked(selection:IsShown()) ~= false) then return end
    local art = checked(bar.BorderArt)
    if binding.main then
        if not observe(binding, art, artChanges) or checked(art:GetParent()) ~= bar then return end
    elseif art then
        return
    end

    -- With spacers enabled UpdateShownButtons reserves exactly numButtonsShowable
    -- containers. UpdateGridLayout calculates its stride as ceil(count/numRows).
    -- A partial final row has the same bounds as a filled grid, but different art.
    local row = checked(bar.isHorizontal)
    local count, lines, padding = bar.numButtonsShowable, bar.numRows, bar.buttonPadding
    if type(row) ~= "boolean" or checked(bar.numButtons) ~= 12 or checked(bar.noSpacers)
        or not inRange(count,6,12) or not inRange(lines,1,4) or not inRange(padding,2,10) then return end
    local stride = math.ceil(count/lines)
    local lanes, last = math.ceil(count/stride), count % stride
    local columns, rows = row and stride or lanes, row and lanes or stride
    local gridWidth, gridHeight = gridSize(columns,padding), gridSize(rows,padding)
    local x, y, w, h = bar:GetRect()
    if not (A.finite(x) and A.finite(y) and A.finite(w) and A.finite(h)) then return end
    local factor = gridWidth < gridHeight and w/gridWidth or h/gridHeight
    if factor < .4999 or factor > 2.0001 or not near(w,gridWidth*factor) or not near(h,gridHeight*factor) then return end
    local base,anchor=row and horizontal or vertical,bar
    if binding.main and not checked(bar.hideBarArt) then
        base,anchor=row and framedHorizontal or framedVertical,art
        w,h=framed(binding,bar,art,x,y,w,h,factor,dormant)
        if not w then return end
    elseif art and checked(art:IsShown()) ~= false then return end
    local id = layoutID(base,columns,rows,padding)
    if last>0 then id=id.."-N"..count end
    local profile=gridProfile(binding,layouts,base,id,gridWidth,gridHeight,padding,last)
    if profile then
        A.nativeActionBars[bar]=true
        return id,bar,anchor,w,h,nil,profile,dormant
    end
end

-- Model.actionBarNames uses the XML system's numbers: RightBar1/2 are bars
-- 4/5, ExtraBar1/2/3 are bars 6/7/8. Edit Mode can rotate each independently.
for key in pairs(A.actionBarNames) do
    local main = key == "actionbar"
    local index = main and 1 or tonumber(key:match("%d+$"))
    local binding = {key=key, main=main, observed={}, dayHolder="DaylightUIBar"..index,
        template=main and "MainBarActionBarButtonTemplate" or "MultiBar"..(index-1).."ButtonTemplate"}
    binding.invalidate = function()
        if A.weatherProfileChanged and binding.watching and A.builtinWeatherTargetActive(key) then A.weatherProfileChanged(key) end
    end
    binding.changed = function(region)
        if binding.observed[region] ~= nil then binding.invalidate() end
    end
    binding.faded = function(region)
        local previous = binding.observed[region]
        if previous == nil or not A.builtinWeatherTargetActive(key) then return end
        local visible = shownAlpha(region)
        if A.nativeActionBars[region] and A.profileRenderer then
            A.profileRenderer:syncBarAlpha(key,region)
        end
        if previous ~= visible then
            binding.observed[region] = visible
            A.weatherProfileChanged(key)
        end
    end
    A.registerBuiltinWeatherTarget(key, function(_, layouts, prepare) return resolve(binding, layouts, prepare) end)
end
