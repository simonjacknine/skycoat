local _, A = ...

-- QuestTargets (Next! 1.9.1) keeps its namespace private. Its published frame
-- names and their live children survive resizes, tracker recycling and /reload.
local trackerPrefixes = {
    "QuestTargetsDaylightUITarget", "QuestTargetsFlareUITarget", "QuestTargetsOneMoreQuestTarget",
    "QuestTargetsQuestieTarget", "QuestTargetsEllesmereTarget",
}
local actionSlots = {}
for _, prefix in ipairs({"ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
    "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button"}) do
    for i = 1, 12 do actionSlots[#actionSlots + 1] = prefix .. i end
end

local function forbidden(obj)
    return obj and obj.IsForbidden and obj:IsForbidden()
end

local function occupy(list, obj)
    if obj and (forbidden(obj) or A.edgeVisible(obj)) then list[#list + 1] = obj end
end

-- PickerLaunchers creates anonymous secure arrows only on these native slots.
-- The two Lua fields identify its prepared child without reading action slots
-- or secure attributes. Cache discoveries, checking the count for late creation.
local slotCache = setmetatable({}, {__mode="k"})
local function slotArrow(owner)
    local cached = slotCache[owner]
    if cached and cached.arrow then return cached.arrow end
    local count = owner.GetNumChildren and owner:GetNumChildren()
    if cached and count and cached.count == count then return end
    for _, child in ipairs({owner:GetChildren()}) do
        if not forbidden(child) and child.pickerBound and type(child.isPickerSlotCurrent) == "function" then
            slotCache[owner] = {arrow=child}
            return child
        end
    end
    if count then slotCache[owner] = {count=count} end
end

local function attachments()
    local list = {}
    occupy(list, QuestTargetsTargetPicker)
    occupy(list, QuestTargetsPatchNotes)
    occupy(list, QuestTargetsRareScannerTarget)
    occupy(list, LibDBIcon10_QuestTargets)
    local tutorial = QuestTargetsTutorial
    occupy(list, tutorial)
    if tutorial and not forbidden(tutorial) then
        occupy(list, tutorial.mrrml)
        occupy(list, tutorial.title)
        occupy(list, tutorial.pointer)
    end
    for _, prefix in ipairs(trackerPrefixes) do
        -- Next allocates each of its five pools consecutively and never releases
        -- a named frame. Hidden slots can precede a visible one.
        local i, button = 1, _G[prefix .. 1]
        while button do
            occupy(list, button)
            if not forbidden(button) then occupy(list, button.focusMark) end
            i = i + 1
            button = _G[prefix .. i]
        end
    end
    if QuestTargetsTargetPicker then
        for _, name in ipairs(actionSlots) do
            local owner = _G[name]
            if owner and A.edgeVisible(owner) then occupy(list, slotArrow(owner)) end
        end
    end
    -- QuestTargetsOpenPicker is a screen-sized, invisible key-binding target.
    return list
end

local metal = {
    TopEdge = "_ui-frame-metal-edgetop", BottomEdge = "_ui-frame-metal-edgebottom",
    LeftEdge = "!ui-frame-metal-edgeleft", RightEdge = "!ui-frame-metal-edgeright",
}

local function metalEdge(slice, key)
    local tex = slice[key]
    if not (A.edgeVisible(tex) and tex:GetParent() == slice and A.edgeAtlas(tex) == metal[key]) then return end
    if tex.GetVertexColor then
        local _, _, _, alpha = tex:GetVertexColor()
        if not A.finite(alpha) or alpha <= .002 then return end
    end
    return A.edgeBox(tex, slice)
end

local function windowGeometry(frame)
    local slice, bg, title = frame.NineSlice, frame.Bg, frame.TitleContainer
    if not (A.edgeVisible(slice) and slice:GetParent() == frame and A.edgeVisible(bg)
        and bg:GetParent() == frame and A.edgeVisible(title) and title:GetParent() == frame) then return end
    local t, b = metalEdge(slice, "TopEdge"), metalEdge(slice, "BottomEdge")
    local l, r = metalEdge(slice, "LeftEdge"), metalEdge(slice, "RightEdge")
    local body, head = A.edgeBox(bg, slice), A.edgeBox(title, slice)
    if not (t and b and l and r and body and head) then return end

    -- ButtonFrameTemplateNoPortrait's metal tiles include large transparent
    -- margins. Read their straight spans between the four corner pieces. Across
    -- the tiles, follow the flat panel inset and top of the title strip.
    local top, bottom, left, right = head.top, body.bottom, body.left, body.right
    if top < t.bottom or top > t.top or bottom < b.bottom or bottom > b.top
        or left < l.left or left > l.right or right < r.left or right > r.right
        or top - bottom < 12 or right - left < 12 then return end
    local g = {owner=frame, anchor=slice, uiShape="segments", segments={}, blocks={
        {left=left+1, right=right-1, bottom=bottom+1, top=top-1},
    }}
    local function horizontal(tile, y, ny, face)
        if tile.right - tile.left > 4 then
            g.segments[#g.segments+1] = {x1=tile.left+1, x2=tile.right-1, y1=y, y2=y, nx=0, ny=ny, face=face}
        end
    end
    local function vertical(tile, x, nx)
        if tile.top - tile.bottom > 4 then
            g.segments[#g.segments+1] = {x1=x, x2=x, y1=tile.bottom+1, y2=tile.top-1, nx=nx, ny=0, face="side"}
        end
    end
    horizontal(t, top, 1, "top")
    horizontal(b, bottom, -1, "bottom")
    vertical(l, left, -1)
    vertical(r, right, 1)
    return g
end

local function windowControls(frame, list)
    local search = QuestTargetsQuestSearch
    local toolbar = search and not forbidden(search) and search:GetParent()
    if toolbar and not forbidden(toolbar) and toolbar:GetParent() == frame then
        -- The toolbar itself is an unpainted all-points grouping frame.
        for _, control in ipairs({toolbar:GetChildren()}) do occupy(list, control) end
    end
    for _, child in ipairs({frame:GetChildren()}) do
        if forbidden(child) then
            occupy(list, child)
        elseif child ~= toolbar and child ~= frame.NineSlice and child ~= frame.Bg and not A.ownedFrames[child] then
            local kind = child:GetObjectType()
            if kind == "Button" or kind == "Slider" or child == QuestTargetsQuestScrollBar then
                -- Includes the anonymous close/eye/settings buttons and resize
                -- grip, the secure quest rows, and collapsible zone headers.
                occupy(list, child)
                occupy(list, child.focusMark)
            elseif child == frame.TitleContainer then
                occupy(list, child.TitleText)
            elseif child:IsMouseEnabled() then
                -- The drag strip has an optional painted hover hint.
                for _, region in ipairs({child:GetRegions()}) do occupy(list, region) end
            end
        end
    end
    for _, key in ipairs({"FrameGlow", "FocusJumpHint", "LeftJumpHint", "RightJumpHint"}) do
        occupy(list, frame[key])
    end
    for _, region in ipairs({frame:GetRegions()}) do
        if not forbidden(region) and region:GetObjectType() == "FontString" then occupy(list, region) end
    end
end

local function inspectNextWindow()
    local frame = QuestTargetsFrame
    local list = attachments()
    if not frame or not A.edgeVisible(frame) or frame:GetParent() ~= UIParent then
        return nil, true, forbidden(frame) and frame or nil, list
    end
    local g = windowGeometry(frame)
    local controls = {}
    windowControls(frame, controls)
    for _, obj in ipairs(controls) do
        if g then A.uiBlock(g, obj, 1.5) else list[#list+1] = obj end
    end
    if g then
        -- Detached controls also obstruct weather on Next's own window.
        for _, obj in ipairs(list) do A.uiBlock(g, obj, 2) end
    end
    local occupied
    if not g and (A.edgeVisible(frame.NineSlice) or A.edgeVisible(frame.Bg)) then occupied = frame end
    return g, true, occupied, list
end

local barButtons = {"QuestTargetsMaster", "QuestTargetsItemTree", "QuestTargetsRareScannerMark", "QuestTargetsMyTargets"}
local barMedia = "interface\\addons\\questtargets\\textures\\"
local function barArt(region, name, knownPart)
    local file = region.GetTextureFilePath and region:GetTextureFilePath() or region.GetTexture and region:GetTexture()
    if issecretvalue and issecretvalue(file) then return false end
    -- Some clients expose only a file ID for addon textures. In that case
    -- verify the region's identity on the named widget as well as its UVs.
    if type(file) ~= "string" then return knownPart and type(file)=="number" end
    file = file:lower():gsub("/", "\\"):gsub("%.tga$", "")
    return file == barMedia .. name
end

local function barNear(value, expected, tolerance)
    return A.finite(value) and math.abs(value - expected) <= tolerance
end

local function barUV(part, left, right, top, bottom, vertical)
    if part.GetRotation and not barNear(part:GetRotation(), 0, .0001) then return false end
    if not part.GetTexCoord then return false end
    local actual = {part:GetTexCoord()}
    local expected = vertical and {left,bottom, right,bottom, left,top, right,top}
        or {left,top, left,bottom, right,top, right,bottom}
    for i = 1, 8 do
        if not barNear(actual[i], expected[i], .0001) then return false end
    end
    return true
end

local function barBoxMatches(box, x, y, w, h)
    return box and barNear(box.left, x-w/2, 1) and barNear(box.right, x+w/2, 1)
        and barNear(box.bottom, y-h/2, 1) and barNear(box.top, y+h/2, 1)
end

local barTexEdges = {0, .25, .75, 1}
local function barGeometry(border)
    if not (A.edgeVisible(border) and border:GetParent() == UIParent and type(border.plate) == "table") then return end
    local band, vertical, diameter, span = border.plateBand, border.plateVertical, border.plateDiameter, border.plateSpan
    if band ~= 0 and band ~= 1 and band ~= 2 or type(vertical) ~= "boolean"
        or not A.finite(diameter) or diameter < 12 or not A.finite(span) or span < 0 then return end
    local w, h = border:GetSize()
    if not barNear(w, diameter + (vertical and 0 or span), .2)
        or not barNear(h, diameter + (vertical and span or 0), .2) then return end
    -- Master.lua draws two half-caps and stretches only the middle quarter-to-three-quarters strip.
    for i = 1, 3 do
        local part = border.plate[i]
        local length = i == 2 and span or diameter/2
        if length > 0 then
            local offset = (i-2) * (span/2+diameter/4)
            if not (A.edgeVisible(part) and part:GetParent() == border and barArt(part, "targetbarplate", true)
                and barUV(part, barTexEdges[i], barTexEdges[i+1], band/4, (band+1)/4, vertical)
                and barBoxMatches(A.edgeBox(part, border), vertical and 0 or offset, vertical and -offset or 0,
                    vertical and diameter or length, vertical and length or diameter)) then return end
        elseif A.edgeVisible(part) then return end
    end
    -- The common painted lane in the three 256 x 128 atlas bands is 60 texels
    -- from the cap centre. Both 256 x 256 compass faces fit inside 114 texels.
    local r, half = diameter*60/128, span/2
    local g = {owner=border, anchor=border, blocks={}, segments={}, uiShape=span == 0 and "round" or "segments"}
    local function arc(x,y,a,b,face)
        g.segments[#g.segments+1] = {cx=x, cy=y, r=r, a=math.rad(a), b=math.rad(b), face=face}
    end
    if span == 0 then
        arc(0,0,14,75,"top"); arc(0,0,105,161,"top")
        arc(0,0,201,256,"bottom"); arc(0,0,280,343,"bottom")
        g.innerRadius = r
    elseif vertical then
        g.segments[1] = {x1=-r,y1=-half,x2=-r,y2=half,nx=-1,ny=0,face="side"}
        g.segments[2] = {x1=r,y1=-half,x2=r,y2=half,nx=1,ny=0,face="side"}
        arc(0,half,0,90,"top"); arc(0,half,90,180,"top")
        arc(0,-half,180,270,"bottom"); arc(0,-half,270,360,"bottom")
    else
        g.segments[1] = {x1=-half,y1=r,x2=half,y2=r,nx=0,ny=1,face="top"}
        g.segments[2] = {x1=-half,y1=-r,x2=half,y2=-r,nx=0,ny=-1,face="bottom"}
        arc(-half,0,90,180,"top"); arc(-half,0,180,270,"bottom")
        arc(half,0,0,90,"top"); arc(half,0,270,360,"bottom")
    end
    if span > 0 then g.capsule = {vertical=vertical, radius=r, span=span} end
    return g
end

local function compassArt(region, button)
    local normal=button.GetNormalTexture and button:GetNormalTexture()==region
    local pushed=button.GetPushedTexture and button:GetPushedTexture()==region
    return (barArt(region, "questcompassup", normal) or barArt(region, "questcompassdown", pushed))
        and barUV(region, -.5/256, 255.5/256, -6.5/256, 249.5/256, false)
end

local function barCompass(region, button, border)
    if not compassArt(region, button) then return false end
    local box = A.edgeBox(region, border)
    if not box or region:GetParent() ~= button then return false end
    local x, y = (box.left+box.right)/2, (box.bottom+box.top)/2
    local across, along = x, y
    if not border.plateVertical then across, along = y, x end
    return math.abs(across) <= 1 and math.abs(along) <= border.plateSpan/2+1
        and barBoxMatches(box, x, y, border.plateDiameter, border.plateDiameter)
end

local function bareCompasses(master)
    local g, faces
    for _,name in ipairs(barButtons) do
        local button=_G[name]
        if A.edgeVisible(button) and (button==master or button.inBar) and button:GetParent()==UIParent then
            local normal=button.GetNormalTexture and button:GetNormalTexture()
            local w,h=button:GetSize()
            if normal and compassArt(normal,button) and barNear(w,h,.5) and w>=12
                and barBoxMatches(A.edgeBox(normal,button),0,0,w,h) then
                if not g then
                    g={owner=button,anchor=button,uiShape="segments",segments={},blocks={},disks={}}
                    faces={}
                end
                local b=A.edgeBox(button,g.anchor)
                if b then
                    local x,y=(b.left+b.right)/2,(b.top+b.bottom)/2
                    local r=(b.right-b.left)*114/256
                    faces[button]=true
                    g.disks[#g.disks+1]={x=x,y=y,r=r-.1}
                    for _,a in ipairs({{14,75,"top"},{105,161,"top"},{201,256,"bottom"},{280,343,"bottom"}}) do
                        g.segments[#g.segments+1]={cx=x,cy=y,r=r,a=math.rad(a[1]),b=math.rad(a[2]),face=a[3]}
                    end
                end
            end
        end
    end
    return g,faces
end

-- Master.lua anchors the anonymous 22 x 26 lock at (-3,+3) on the first
-- button's TOPLEFT. Reserve its bounds across modifier changes between layout
-- refreshes. This read-only footprint uses UIParent units, as Next's lock does.
local barLocks = setmetatable({}, {__mode="k"})
local function barLockFootprint(first)
    if not first then return end
    if barLocks[first] then return barLocks[first] end
    local footprint = {}
    function footprint:IsVisible() return A.edgeVisible(first) end
    function footprint:GetAlpha() return 1 end
    function footprint:GetEffectiveScale() return UIParent:GetEffectiveScale() end
    function footprint:GetRect()
        local box = A.edgeBox(first, UIParent)
        if not box then return end
        local x, y = UIParent:GetCenter()
        return x+box.left-14, y+box.top-10, 22, 26
    end
    barLocks[first] = footprint
    return footprint
end

local function inspectNextBar()
    local master = _G.QuestTargetsMaster
    if not master then return nil, false end
    local border = not (master.IsForbidden and master:IsForbidden()) and master.barBorder or nil
    local g = barGeometry(border)
    local bare
    if not g and (not A.edgeVisible(border) or border.plateBand==nil) then
        g,bare=bareCompasses(master)
    end
    local occupied, first = {}, nil
    local function protect(obj)
        if not obj then return end
        occupied[#occupied+1] = obj
        if g then A.uiBlock(g, obj, 2) end
    end
    for _, name in ipairs(barButtons) do
        local button = _G[name]
        if button then
            occupied[#occupied+1] = button
            if button.IsForbidden and button:IsForbidden() then
                if g then g.unsafe = true end
            elseif A.edgeVisible(button) then
                first = first or button
                -- The reserved click rectangle is square, but its normal/pushed
                -- art is round. Verify the art itself, and mask every other region.
                for _, region in ipairs({button:GetRegions()}) do
                    if not g or forbidden(region) or not (bare and bare[button] and compassArt(region,button)
                        or not bare and barCompass(region,button,border)) then protect(region) end
                end
                for _, child in ipairs({button:GetChildren()}) do
                    if not A.ownedFrames[child] then protect(child) end
                end
            end
        end
    end
    protect(barLockFootprint(border and border.barAnchor or first))
    protect(_G.QuestTargetsMasterMove)
    if g and border and A.edgeVisible(border) then
        for _, region in ipairs({border:GetRegions()}) do
            if region ~= border.plate[1] and region ~= border.plate[2] and region ~= border.plate[3] then
                protect(region)
            end
        end
    end
    return g, true, border, occupied
end

local function inspectNext(key)
    if key ~= "next" and key ~= "nextbar" then return end
    if not (QuestTargetsFrame or QuestTargetsMaster or QuestTargetsTargetPicker) then return end
    if key == "nextbar" then return inspectNextBar() end
    return inspectNextWindow()
end

A.registerUIAdapter({
    id = "Next!",
    addons = {"QuestTargets"},
    keys = {"next", "nextbar"},
    inspect = inspectNext,
    detect = function() return QuestTargetsFrame or QuestTargetsMaster or QuestTargetsTargetPicker end,
})
