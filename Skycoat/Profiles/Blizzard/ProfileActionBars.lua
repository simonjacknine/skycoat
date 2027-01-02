local _, A = ...
local horizontal, vertical = "Blizzard-ActionBar-Horizontal", "Blizzard-ActionBar-Vertical"
local framedHorizontal, framedVertical = "UI-HUD-ActionBar-Frame-Horizontal", "UI-HUD-ActionBar-Frame-Vertical"
local readable, available = A.readableProfileValue, A.availableWeatherRegion
local forms = {
    [horizontal]={width=562, height=45, maxInset=1.5, flanks={left=5,right=5,top=-8}},
    [vertical]={width=45, height=562, sides=true, flanks={left=4,right=4,top=-8}},
    [framedHorizontal]={width=572, height=56, main=true, maxInset=5.5, flanks={left=5.5,right=3.5,top=1.5}},
    [framedVertical]={width=55, height=573, sides=true, main=true, flanks={left=4,right=4,top=-8}},
}

-- Replacement UIs can use Blizzard's main frame on auxiliary bars.
-- Keep the native registration restricted to the actual main bar.
function A.integrationBarTemplate(key,layout)
    if A.actionBarNames[key] and key~="actionbar" and (layout==framedHorizontal or layout==framedVertical) then
        return A.profileForLayout("actionbar",layout),A.moduleSalts[key]
    end
end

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
        motion=strip.motion or row.motion, motionKey=strip.motionKey, motionVariants=strip.motionVariants,
        point=point, relativePoint=relative, x=x, y=-(top or strip.inset or 0), width=w, height=h,
        fracture=strip.fracture, loop=strip.loop, minEffect=row.minEffect, snowCover=row.snowCover}
    if not A.validWeatherLayer(layer) then return false end
    if (layer.snowCover or layer.class=="sand") and readable(strip.crowns) and type(strip.crowns)=="table" then
        local crowns={}
        for i,uv in ipairs(strip.crowns) do
            if not readable(uv) or type(uv)~="table" or not A.finite(uv[1]) or not A.finite(uv[2])
                or uv[1]<0 or uv[2]>1 or uv[1]>=uv[2] then return false end
            crowns[i]={uv[1],uv[2]}
        end
        if #crowns>0 then layer.crowns=crowns end
        if layer.class=="sand" and A.finite(strip.artWidth) and strip.artWidth>0 then
            layer.artWidth=strip.artWidth
        end
    end
    -- A strip can touch the button canvas. Only tangent or outward
    -- translation keeps the complete authored strip outside the buttons.
    local split=A.profileFracture(layer)
    if split and (split.flipbook or point=="BOTTOMLEFT" and split.y<0 or point=="TOPRIGHT" and split.x>0
        or point=="TOPLEFT" and split.x<0) then layer.fracture=nil end
    layers[#layers+1]=layer
    return true
end
local function addSides(layers,form,row,left,right)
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
-- Side motion is independent of the top strip. The main frame has a
-- narrow rim inside its bounds. All bare grids use external lanes only.
local function addFlanks(layers,form,row)
    local edge=form.flanks
    local l,r=row.left,row.right
    if not edge or row.flanks~=true or not readable(row.top) or row.top~=nil or row.snowCover
        or not validStrip(l) or not validStrip(r) or l.depth>edge.left or r.depth>edge.right
        or not readable(l.loop) or not l.loop or not readable(r.loop) or not r.loop then return false end
    if form.sides and (row.class=="rainfilm" or row.class=="runoff") then
        return addSides(layers,form,row,l.depth,r.depth)
    end
    -- Falling grains start at the shoulder and drop outside the bar.
    -- Snow slides instead use the small raised lip on the main frame.
    local grains=row.class=="sandstorm"
    local inset=form.main and not form.sides and not grains
    local top=grains and 0 or edge.top
    local x1=inset and 0 or -l.depth
    local x2=inset and form.width-r.depth or form.width
    local h=form.height-top
    local offset=form.drop or 0
    return addLayer(layers,row,l,"TOPLEFT","TOPLEFT",x1,l.depth,h,top)
        and addLayer(layers,row,r,"TOPLEFT","TOPLEFT",x2,r.depth,(form.rightHeight or form.height)-top-offset,top+offset)
end
local function addSurface(layers,form,row)
    if not validStrip(row.top,form.maxInset) or form.sides and row.snowCover then return false end
    if row.headOnly then
        return form.sides and (row.class=="wind" or row.class=="lightning" or row.class=="sand")
            and addLayer(layers,row,row.top,"BOTTOMLEFT","TOPLEFT",0,form.width,row.top.depth)
    end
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
    return not form.sides or addSides(layers,form,row,left,right)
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
        if not readable(row) or type(row)~="table" or not readable(row.snowCover)
            or not readable(row.flanks) or not readable(row.headOnly) then return end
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
local faces=setmetatable({}, {__mode="k"})
local function validFace(layer,w,h,topOnly)
    return A.validWeatherLayer(layer) and layer.minEffect==3 and layer.point=="TOPLEFT"
        and layer.relativePoint=="TOPLEFT" and layer.width==w
        and (layer.height==h or topOnly and layer.height<h)
        and not layer.fracture and not layer.fall and not layer.snowCover
end
local function validBank(bank)
    if not readable(bank) or type(bank)~="table" or not validFace(bank.flakes,45,45)
        or not validFace(bank.drops,45,45) then return false end
    local function three(rows,w,h)
        if not readable(rows) or type(rows)~="table" or #rows~=3 then return false end
        for i=1,3 do if not validFace(rows[i],w,h) then return false end end
        return true
    end
    local function water(rows,w,h)
        if not readable(rows) then return false end
        if rows==nil then return true end
        if type(rows)~="table" or #rows~=4 then return false end
        for i,class in ipairs({"rainfilm","rain","storm","runoff"}) do
            -- Top reflections need only the upper few pixels of a row.
            if not validFace(rows[i],w,h,h==45 and class~="runoff") or rows[i].class~=class then return false end
        end
        return true
    end
    local wet=bank.water
    return three(bank.horizontal,562,45) and three(bank.vertical,45,562) and three(bank.tiles,45,45)
        and readable(wet) and (wet==nil or type(wet)=="table" and water(wet.horizontal,562,45)
            and water(wet.vertical,45,562) and water(wet.tiles,45,45))
end
function A.registerActionBarPalette(layout, strips, onlyKey, fitGrid, buttons)
    if not readable(layout) or type(layout) ~= "string" or not readable(strips) or not readable(onlyKey) then return false end
    local form = layoutForm(layout)
    if not form or not readable(fitGrid) or fitGrid~=nil and (fitGrid~=true or not form.flanks) then return false end
    if not readable(buttons) or buttons~=nil and (not fitGrid or not validBank(buttons)) then return false end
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
            if target and fitGrid then templates[target],faces[target]=strips,buttons end
            A.registerWeatherProfile(key, layout, target)
        end
    end
    return true
end

-- The native resolver fits these Immersive rows only after verifying a grid.
-- validBank already checked every row and excludes fractures.
local function includeFace(classes,layer)
    if A.profileClassDefinition(layer.class) then classes[layer.class]=true end
end
function A.collectButtonFaceEffects(classes,profile)
    local bank=faces[profile]
    if not bank then return end
    includeFace(classes,bank.flakes)
    includeFace(classes,bank.drops)
    for _,shape in ipairs({"horizontal","vertical","tiles"}) do
        for _,layer in ipairs(bank[shape]) do includeFace(classes,layer) end
        local wet=bank.water and bank.water[shape]
        if wet then for _,layer in ipairs(wet) do includeFace(classes,layer) end end
    end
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
    faces[profile]=faces[source]
    binding.source,binding.id,binding.profile=source,id,profile
    return profile
end

-- Compile only for a verified native grid. Never crop an animation book or
-- stretch one button across a gap. Both views share the same interior rows.
local views=setmetatable({}, {__mode="k"})
local function faceLayers(bank,row,count,stride,lanes,padding,inset,cells,icons)
    local layers={}
    local socket=0 -- zero denotes one continuous strip across all twelve faces
    local function place(source,x,y)
        local layer={}
        for k,v in pairs(source) do layer[k]=v end
        layer.x,layer.y=inset+x,-inset-y
        -- A replacement supplies a measured icon mask separately from
        -- the sockets that support a (possibly sheltered) weather strip.
        if not cells then layer.socket=socket end
        layers[#layers+1]=layer
    end
    if count==12 and lanes==1 and padding==2 and (not icons or icons==4095) then
        for _,layer in ipairs(row and bank.horizontal or bank.vertical) do place(layer,0,0) end
        local wet=bank.water and bank.water[row and "horizontal" or "vertical"]
        if wet then for _,layer in ipairs(wet) do place(layer,0,0) end end
    else
        local pitch=45+padding
        local flake
        for n=0,count-1 do
            socket=n+1
            if n%4==0 then flake=A.flakeSocket(icons,socket) end
            local lane,slot=math.floor(n/stride),n%stride
            local x=(row and slot or lane)*pitch
            local y=(row and lanes-1-lane or slot)*pitch
            if cells then x,y=cells[n+1].x*pitch,cells[n+1].y*pitch end
            if not icons or math.floor(icons/2^n)%2==1 then
                place(bank.tiles[1+(n+lane)%3],x,y)
                if socket==flake then place(bank.flakes,x,y) end
                if n%4==2 then place(bank.drops,x,y) end
                -- Spread moving effects across separate occupied sockets.
                if bank.water and bank.water.tiles then
                    if row then place(bank.water.tiles[1],x,y) end
                    place(bank.water.tiles[2+n%3],x,y)
                end
            end
        end
    end
    return layers
end

local function fitFaces(profile,base,row,count,stride,lanes,padding)
    if views[profile] or not faces[profile] then return end
    local inset=forms[base].main and 6 or 0
    local layers=faceLayers(faces[profile],row,count,stride,lanes,padding,inset)
    if #layers==0 then return end
    -- XP owns the outside edge. The framed bar still has six units of metal
    -- above the buttons. Reuse only mist entirely inside that narrow rim.
    local covered=layers
    if base==framedHorizontal then
        for _,layer in ipairs(profile.layers) do
            if layer.class=="fog" and layer.point=="BOTTOMLEFT" and layer.relativePoint=="TOPLEFT"
                and layer.y>=-inset and layer.y+layer.height<=0 then
                if covered==layers then covered={unpack(layers)} end
                covered[#covered+1]=layer
            end
        end
    end
    views[profile]={
        full={width=profile.width,height=profile.height,buttonFaces=true,slotGrid=profile.slotGrid,
            layers=profile.layers,immersive=layers,snowCoverSalt=profile.snowCoverSalt},
        covered={width=profile.width,height=profile.height,buttonFaces=true,slotGrid=profile.slotGrid,
            layers=covered,coveredOnly=true},
    }
end
function A.buttonWeatherProfile(profile,covered)
    local pair=views[profile]
    if pair then return covered and pair.covered or pair.full end
end

-- Only profiles produced here may opt into the driver's native socket
-- masks. Keep occupancy out of addon-owned tables and off secure hosts.
local measured=setmetatable({},{__mode="k"})
function A.measuredActionSlots(profile)
    return measured[profile]
end

-- Input dimensions are in unscaled button units. The host supplies the
-- fill direction, exposed sockets, visible icons and optional frame art.
-- The same native strips, face tiles, crown windows and motion banks serve
-- both paths. No adapter receives a reference to a registered palette.
function A.measuredActionGrid(copy,key,spec)
    local utility=A.actionUtilities[key]
    if not utility and not A.actionBarNames[key] then return end
    local row,count,stride,pad=spec.horizontal,spec.count,spec.stride,spec.padding
    if type(row)~="boolean" or not inRange(count,1,12) or not inRange(stride,1,count)
        or not A.finite(pad) or pad< -10 or pad>64 then return end
    local all=2^count-1
    local bits,icons=spec.exposed,spec.icons
    if not inRange(bits,0,all) or not inRange(icons,0,all) then return end
    local lanes=math.ceil(count/stride)
    local cols,rows=row and stride or lanes,row and lanes or stride
    local w,h=gridSize(cols,pad),gridSize(rows,pad)
    local base=row and horizontal or vertical
    local sourceKey=utility and (key=="actionmenu" and "actionbar2" or "actionbar3") or key
    local source=A.profileForLayout(sourceKey,base)
    if not templates[source] or not faces[source] then return end
    local cells={}
    for i=0,count-1 do
        local lane,slot=math.floor(i/stride),i%stride
        local x,y=row and slot or lane,row and lane or slot
        cells[i+1]={x=spec.right and cols-1-x or x,y=spec.bottom and rows-1-y or y}
    end
    local p={width=w,height=h,layers={},buttonFaces=true,unitFace=true,
        snowCoverSalt=A.moduleSalts[key] or source.snowCoverSalt}
    if not utility then p.immersive=faceLayers(faces[source],row,count,stride,lanes,pad,0,cells,icons) end
    if bits==0 then return copy(p) end
    local art=bits==all and spec.art
    local compact=art and row and w<source.width
    if art then
        if not (A.finite(art.x) and A.finite(art.y) and A.finite(art.w) and A.finite(art.h)
            and art.w>0 and art.h>0) then return end
    end
    if art and not compact then
        local frame=A.profileForLayout("actionbar",row and framedHorizontal or framedVertical)
        -- The stock metal lip sits under XP. A free-standing frame has
        -- room for the full-depth grid surface, retaining the metal sides.
        local top=row and source or frame
        for _,layer in ipairs(top.layers) do
            if layer.point=="BOTTOMLEFT" then
                local l=copy(layer)
                l.x,l.y=l.x+art.x,l.y-art.y-(row and 2 or 0)
                l.width=l.width+art.w-top.width
                p.layers[#p.layers+1]=l
            end
        end
        for _,layer in ipairs(frame.layers) do
            if layer.point~="BOTTOMLEFT" then
                local l=copy(layer)
                local left=l.point=="TOPRIGHT" or l.relativePoint=="TOPLEFT" and l.x<=0
                local x=l.x+(l.relativePoint=="TOPRIGHT" and frame.width or 0)
                l.x,l.y=art.x+x+(left and 0 or art.w-frame.width),l.y-art.y
                l.relativePoint="TOPLEFT"
                l.height=l.height+art.h-frame.height
                p.layers[#p.layers+1]=l
            end
        end
        return copy(p)
    end
    local family=forms[base]
    local form={width=w,height=h,sides=family.sides,maxInset=family.maxInset,flanks=family.flanks}
    local deck=makeProfile(form,templates[source])
    if not deck then return end
    fitDeposits(deck,family)
    for _,l in ipairs(deck.layers) do
        if compact and l.point=="BOTTOMLEFT" then l.y=l.y-art.y-2 end
        if not utility or l.point=="BOTTOMLEFT" then p.layers[#p.layers+1]=l end
    end
    p=copy(p)
    if bits~=all or count~=cols*rows or row and w<family.width then
        local mate=A.profileForLayout(sourceKey,row and vertical or horizontal)
        local companion=mate and copy(mate.layers)
        if compact then
            for _,l in ipairs(companion or {}) do
                if l.point=="BOTTOMLEFT" then l.y=l.y-art.y-2 end
            end
        end
        -- A continuous frame bridges an incomplete last row. The
        -- interior still uses only the actual occupied buttons.
        local extent=compact and cols*rows or count
        local grid=A.compileSlotGrid(p.layers,row,extent,cols,rows,pad,false,companion,row and family.width)
        if not compact then grid.cells=cells end
        measured[p]={grid=grid,bits=compact and grid.all or bits}
    end
    return p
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
local artChanges = {"SetParent", "SetScale", "SetPoint", "ClearAllPoints", "SetAllPoints",
    "SetAtlas", "SetTexture", "SetColorTexture", "SetTexCoord", "SetRotation", "SetVertexOffset", "ClearVertexOffsets",
    "AddMaskTexture", "RemoveMaskTexture"}
local alpha = {"SetAlpha", "SetVertexColor"}
local function shownAlpha(region,localOnly)
    if not available(region) then return false end
    local ok, value = pcall(not localOnly and region.GetEffectiveAlpha or region.GetAlpha, region)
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
    if not (binding.observed[art] or dormant=="transparent" and shownAlpha(art,true))
        or checked(art:IsShown())~=true or not dormant and not A.edgeVisible(art)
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
    local bar = _G[A.actionBarNames[key]]
    if not observe(binding, bar) then return end
    -- InCombat bars are hidden precisely when the layout is safe to bind.
    -- Prepare their panel without subscribing it to any weather class.
    local dormant=prepare and checked(bar.visibility)=="InCombat" and checked(bar:IsVisible())==false
    if prepare and not dormant and A.transparentBar(bar) then dormant="transparent" end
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
        if faces[profile] and not profile.slotGrid and A.compileSlotGrid then
            local companion=layouts[row and vertical or horizontal]
            local strips=companion and faces[companion] and companion.layers
            local masterWidth=row and not layouts[id] and forms[horizontal].width
            profile.slotGrid=A.compileSlotGrid(profile.layers,row,count,columns,rows,padding,forms[base].main,strips,masterWidth)
        end
        if A.profileEffectTier(key)==3 then fitFaces(profile,base,row,count,stride,lanes,padding) end
        A.nativeBarHosts[bar]=true
        return id,bar,anchor,w,h,nil,profile,dormant
    end
end

-- Model.actionBarNames uses the XML system's numbers: RightBar1/2 are bars
-- 4/5, ExtraBar1/2/3 are bars 6/7/8. Edit Mode can rotate each independently.
for key in pairs(A.actionBarNames) do
    local main = key == "actionbar"
    local index = main and 1 or tonumber(key:match("%d+$"))
    local binding = {key=key, main=main, observed={},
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
        if A.nativeBarHosts[region] and A.profileRenderer then
            A.profileRenderer:syncBarAlpha(key,region)
        end
        if previous ~= visible then
            binding.observed[region] = visible
            A.weatherProfileChanged(key)
        end
    end
    A.profileVisibilityChecks[key]=function(bar,anchor)
        return rawequal(bar,_G[A.actionBarNames[key]]) and not A.specialActionMode()
            and rawequal(anchor,main and not checked(bar.hideBarArt) and bar.BorderArt or bar)
    end
    A.registerBuiltinWeatherTarget(key, function(_, layouts, prepare) return resolve(binding, layouts, prepare) end)
end

-- MicroMenu and BagsBar can move independently from XP and the twelve
-- action buttons. Use the actual bookends, never an offset from the bar.
local function utility(key,id,first,last,firstWidth,lastWidth,span,height)
    local function dirty()
        if A.builtinWeatherTargetActive(key) then A.weatherProfileChanged(key) end
    end
    local function visible(host,anchor)
        return rawequal(host,_G[A.actionUtilities[key]]) and rawequal(anchor,_G[first])
            and A.edgeVisible(_G[last]) and A.edgeVisible(host.BorderArt)
            and not A.specialActionMode()
    end
    A.profileVisibilityChecks[key]=visible
    A.registerBuiltinWeatherTarget(key,function()
        if A.profileEffectTier(key)~=3 or not A.builtinWeatherTargetActive(key) then return end
        local host,a,b=_G[A.actionUtilities[key]],_G[first],_G[last]
        if not available(host) or not available(a) or not available(b) then return end
        local art=checked(host.BorderArt)
        if not available(art) then return end
        for _,region in ipairs({host,a,b,art}) do A.watchWeatherRegion(key,region,dirty) end
        if not visible(host,a) or not A.edgeVisible(a) or not A.edgeVisible(host)
            or checked(host.isHorizontal)~=true or A.edgeAtlas(art)~="ui-hud-actionbar-frame"
            or checked(a:GetParent())~=host or checked(b:GetParent())~=host
            or checked(host.Selection) and host.Selection:IsShown() then return end
        local scale=host:GetEffectiveScale()
        local ax,ay,aw,ah=a:GetRect()
        local bx,by,bw,bh=b:GetRect()
        -- KeyRingButton may abut the first bag directly (two units less).
        if not (near(a:GetEffectiveScale(),scale) and near(b:GetEffectiveScale(),scale)
            and near(aw,firstWidth) and near(bw,lastWidth) and near(ah,height) and near(bh,height)
            and near(ay,by) and A.finite(ax) and A.finite(bx)
            and math.abs(bx+bw-ax-span)<=2.01) then return end
        A.nativeBarHosts[host]=true
        return "Camelot-"..id,host,a,aw,ah
    end)
end
utility("actionmenu","Menu","CharacterMicroButton","MainMenuMicroButton",32,32,302,40)
utility("actionbags","Bags","KeyRingButton","MainMenuBarBackpackButton",33,45,315,45)

-- UpdateShownButtons can leave a spacer visible for a hidden CheckButton.
-- Read only the buttons, in native index order, after Blizzard updates them.
local function slotVisible(buttons,index)
    local button=buttons[index]
    return A.edgeVisible(button) and checked(button:GetObjectType())=="CheckButton"
end
local function readSlots(bar,count)
    if not available(bar) or not inRange(count,1,12) then return 0 end
    local buttons=checked(bar.actionButtons)
    if buttons==nil then return nil end -- No native slot data on this host.
    if type(buttons)~="table" then return 0 end
    local mask,flag=0,1
    for i=1,count do
        -- One restricted button must not suppress readable neighbours.
        local ok,visible=pcall(slotVisible,buttons,i)
        if ok and visible then mask=mask+flag end
        flag=flag*2
    end
    return mask
end
function A.readActionSlots(bar,count)
    local ok,mask=pcall(readSlots,bar,count)
    if ok then return mask end
    return 0
end
