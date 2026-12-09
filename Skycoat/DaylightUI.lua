local _, A = ...
local abs, min, max = math.abs, math.min, math.max

-- DaylightUI owns separate optional modules. Its GetModule returns the
-- registered definition, including the live ns and enabled flag.
local function module(name)
    return DaylightUI:GetModule(name)
end

local block = A.uiBlock

local function fields(g, obj, ...)
    if not obj then return end
    for i = 1, select("#", ...) do
        block(g, obj[select(i, ...)], 1)
    end
end

-- Style.LayoutShell sizes the top strip to the painted border thickness.
-- A theme may hide this strip or make the border transparent.
local function hasBorder(shell)
    local top = shell and shell.border and shell.border.TOP
    if not (top and A.edgeVisible(top)) then return false end
    local h = top:GetHeight()
    if not A.finite(h) or h <= 0 then return false end
    if top.GetVertexColor then
        local _, _, _, alpha = top:GetVertexColor()
        if not A.finite(alpha) or alpha <= .002 then return false end
    end
    return true
end

local function mapControls(g, ...)
    for i = 1, select("#", ...) do
        local obj = select(i, ...)
        if not A.ownedFrames[obj] then
            if obj:IsForbidden() then g.unsafe = true; return end
            if obj:GetObjectType() == "Button" or obj:IsMouseEnabled() then A.mapControl(g, obj) end
        end
    end
end

local function minimap()
    local mod = module("InfoPanel")
    local ns = mod and mod.ns
    local panel, map = ns and ns.Panel, ns and ns.Minimap
    if not (panel and panel.mapArea and map and Minimap) then return nil, false end
    local docked = Minimap:GetParent() == panel.mapArea
    if not docked and not (mod.enabled and map.cfg and map.cfg.enabled) then return nil, false end
    if not (docked and mod.enabled and map.cfg and map.cfg.enabled) or map.areasAway then return nil, true end

    -- The applied mask can lag behind the saved shape during a deferred layout.
    -- A rotating square uses the round mask and paint ring too.
    local round = map.ROUND_MASK and map.maskSet == map.ROUND_MASK
    if not round and not (map.MASK and map.maskSet == map.MASK) then return nil, true, Minimap end
    local shape, anchor
    if panel.bare then
        local ring = map.ring
        if not (round and ring and ring:GetParent() == Minimap and A.edgeVisible(ring.tex)) then
            return nil, true, Minimap
        end
        -- During the noBox transition the old rectangular shell still fills
        -- the space behind the ring.
        local oldShell = panel.panel and DaylightUI.Style.GetShell(panel.panel)
        if A.edgeVisible(oldShell) then return nil, true, Minimap end
        shape, anchor = "round", ring
    else
        local shell = panel.panel and DaylightUI.Style.GetShell(panel.panel)
        if not (shell and shell:GetParent() == panel.panel and hasBorder(shell)) then
            return nil, true, panel.panel or Minimap
        end
        shape, anchor = "rect", shell
    end
    local g = A.uiOuterEdge(Minimap, anchor, shape)
    if g then
        if Minimap.GetNumChildren and Minimap:GetNumChildren() > 512 then return nil, true, Minimap end
        mapControls(g, Minimap:GetChildren())
        fields(g, map, "location", "coords", "fps")
        fields(g, map.ring, "north")
        fields(g, panel, "meterArea", "meterFrame", "dataArea", "xp", "arrow")
        fields(g, ns.Drawer, "glyph", "strip")
        fields(g, MinimapCluster, "IndicatorFrame", "Tracking")
        block(g, AddonCompartmentFrame, 2)
        block(g, QueueStatusButton, 2)
    end
    return g, true
end

local function tracker()
    -- InfoPanel alone only moves the native tracker through Edit Mode.
    if not DaylightUI.questsOwnTracker then return nil, false end
    local mod = module("Quests")
    local ns = mod and mod.enabled and mod.ns
    local t = ns and ns.Tracker
    if not (t and t.built and t.holder == DaylightUIQuestTracker and A.edgeVisible(t.view)) then return nil, true end
    local g
    if A.edgeVisible(t.box) then
        if t.box:GetParent() ~= t.holder or not hasBorder(DaylightUI.Style.GetShell(t.box)) then
            return nil, true, t.box
        end
        g = A.uiOuterEdge(t.holder, t.box, "rect")
        if g then block(g, t.view, 1) end
    else
        -- The unboxed tracker has one real horizontal rule inside its pinned
        -- quest header. The holder's fixed 226x160 mover is unrelated to it.
        local header = t.frames and t.frames["section:quests"]
        local rule = header and header.rule
        if not (A.edgeVisible(header) and A.edgeVisible(rule) and rule:GetParent() == header) then return nil, true end
        local r, v = A.edgeBox(rule, header), A.edgeBox(t.view, header)
        if not (r and v and r.bottom >= v.bottom and r.top <= v.top) then return nil, true end
        local l, h = max(r.left, v.left) + 1, min(r.right, v.right) - 1
        if h <= l then return nil, true end
        g = {owner=header, anchor=header, uiShape="segments", blocks={}, segments={
            {x1=l, y1=r.top, x2=h, y2=r.top, nx=0, ny=1, face="top"},
            {x1=l, y1=r.bottom, x2=h, y2=r.bottom, nx=0, ny=-1, face="bottom"},
        }}
        g.obstacles = {t.view}
        fields(g, header, "label", "count", "chevron", "sep")
        for _, word in ipairs(header.filterWords or {}) do fields(g, word, "link", "tab") end
        for _, row in pairs(t.frames) do
            if row ~= header then block(g, row, 1) end
        end
    end
    if g then
        fields(g, t, "controls", "dragCard")
        if ns.Items then
            for _, button in pairs(ns.Items.buttons or {}) do block(g, button, 2) end
        end
        if t.view.GetChildren then
            for _, child in ipairs({t.view:GetChildren()}) do
                if child ~= t.content then block(g, child, 1) end
            end
        end
    end
    return g, true
end

local function unit(key)
    local mod = module("UnitFrames")
    local ns = mod and mod.ns
    if not ns then return nil, false end
    local native = key == "player" and PlayerFrame or TargetFrame
    local parked = native and ns.Blizzard and native:GetParent()
    parked = parked and (parked == ns.Blizzard.hiddenParent or parked == ns.Blizzard.veil)
    local enabled = mod.enabled and mod.db and mod.db[key] and mod.db[key].enabled
    if not enabled then return nil, parked == true end
    local f = ns.frames and ns.frames[key]
    if not (f and f == _G["DaylightUIFrame_"..key] and f.unitToken == key and A.edgeVisible(f)) then return nil, true end
    if key == "target" and UnitExists and not UnitExists("target") then return nil, true end
    local shell = DaylightUI.Style and DaylightUI.Style.GetShell(f)
    if not (shell and shell:GetParent() == f and hasBorder(shell)) then return nil, true, f end
    local g = A.uiOuterEdge(f, shell, "rect")
    if not g then return nil, true end
    -- The shell masks its square end strips on slanted styles. Keep only the
    -- measured, straight part of each ledge and any square end.
    if f.ends then
        if not (f.ends == "both" or f.ends == "right" or f.ends == "left") or not A.finite(f.endCut) then return nil, true end
        local cut, r = max(0, f.endCut), g.rim
        local left, right = f.ends ~= "right", f.ends ~= "left"
        for i = #g.segments, 1, -1 do
            local s = g.segments[i]
            if s.ny == 0 then
                if s.nx < 0 and left or s.nx > 0 and right then table.remove(g.segments, i) end
            else
                if left then s.x1 = max(s.x1, r.left + cut + 1) end
                if right then s.x2 = min(s.x2, r.right - cut - 1) end
                if s.x2 <= s.x1 then table.remove(g.segments, i) end
            end
        end
        g.rim, g.uiShape = nil, "segments"
    end
    fields(g, f, "tab", "nameTag", "threatTag", "crest", "marker", "portrait", "line",
        "nameText", "percentText", "powerText", "roleIcon")
    if f.status then
        fields(g, f.status, "levelText", "skull", "pvpTimer")
        for _, icon in pairs(f.status.icons) do block(g, icon, 1) end
    end
    fields(g, f.portrait, "elite", "rim")
    for _, piece in ipairs(f.pieces or {}) do if piece ~= f then block(g, piece, 1) end end
    for _, piece in ipairs(f.fadeKids or {}) do block(g, piece, 1) end
    fields(g, ns, "playerCastbar", "targetCastbarFree", "combo")
    for _, other in pairs(ns.frames) do if other ~= f then block(g, other, 1) end end
    return g, true
end

local function bareBar(ns, bars, holder, barKey)
    local g = A.uiOuterEdge(holder, holder, "rect")
    if not g then return end
    local bounds = g.rim
    g.rim, g.uiShape, g.segments = nil, "segments", {}
    -- Each visible square backing contributes only where it touches the outer
    -- grid. Empty slots fade their backing to zero; rows can end mid-column.
    for _, btn in ipairs(bars.buttons[barKey] or {}) do
        if A.edgeVisible(btn) then
            if btn:GetParent() ~= holder then return end
            local p = ns.Skin.GetParts(btn)
            if p and not p.shape and p.L and p.L.borderStyle ~= "none" and hasBorder(p.back) then
                local b = A.edgeBox(p.back, holder)
                if not b then return end
                local trim = max(2, (p.back.radius or 0) * p.back:GetEffectiveScale() / holder:GetEffectiveScale())
                local l, r, t, d = b.left, b.right, b.top, b.bottom
                local seg = g.segments
                if r-l > 2*trim then
                    if abs(t-bounds.top)<1 then seg[#seg+1]={x1=l+trim,y1=t,x2=r-trim,y2=t,nx=0,ny=1,face="top"} end
                    if abs(d-bounds.bottom)<1 then seg[#seg+1]={x1=l+trim,y1=d,x2=r-trim,y2=d,nx=0,ny=-1,face="bottom"} end
                end
                if t-d > 2*trim then
                    if abs(l-bounds.left)<1 then seg[#seg+1]={x1=l,y1=d+trim,x2=l,y2=t-trim,nx=-1,ny=0,face="side"} end
                    if abs(r-bounds.right)<1 then seg[#seg+1]={x1=r,y1=d+trim,x2=r,y2=t-trim,nx=1,ny=0,face="side"} end
                end
            end
        end
    end
    if #g.segments > 0 then return g end
end

local function actionbar(key)
    local mod = module("ActionBars")
    local ns = mod and mod.ns
    local bars = ns and ns.Bars
    if not (bars and bars.built) then return nil, false end
    local number = key=="actionbar" and 1 or tonumber(key:match("%d+$"))
    local holder = _G["DaylightUIBar"..number]
    if not (mod.enabled and holder and A.edgeVisible(holder)) then return nil, true end
    local barKey
    for _,def in ipairs(bars.DEFS) do
        if bars.holders[def.key]==holder then barKey=def.key; break end
    end
    if not barKey then return nil,true end
    if A.specialActionMode() or DaylightUI.Movers and DaylightUI.Movers.unlocked then return nil, true end
    local back = bars.backs[barKey]
    local g
    if A.edgeVisible(back) then
        if back:GetParent() == holder and hasBorder(back.shell) then
            g = A.uiOuterEdge(holder, back, "rect")
        end
    else
        g = bareBar(ns, bars, holder, barKey)
    end
    if g then
        for _, def in ipairs(bars.DEFS) do
            if def.key ~= barKey then
                block(g, bars.holders[def.key], 2)
                block(g, bars.backs[def.key], 1)
            end
            for _, btn in ipairs(bars.buttons[def.key] or {}) do
                if btn:IsForbidden() then return nil, true, holder end
                if A.edgeVisible(btn) then
                    fields(g, ns.Skin.GetParts(btn), "key", "cost")
                    fields(g, btn, "Name", "Count", "SpellActivationAlert", "overlay", "Arrow")
                end
            end
        end
        fields(g, ns.Park, "leave")
    end
    return g, true, holder
end

local function inspectDaylight(key)
    if not (type(DaylightUI) == "table" and type(DaylightUI.GetModule) == "function") then return nil, false end
    if key == "minimap" then return minimap() end
    if key == "tracker" then return tracker() end
    if A.actionBarNames[key] then return actionbar(key) end
    if key=="player" or key=="target" then return unit(key) end
end

A.registerUIAdapter({
    id = "DaylightUI",
    addons = {"DaylightUI"},
    keys = A.uiAdapterActionKeys({"minimap", "tracker", "player", "target"}),
    inspect = inspectDaylight,
    detect = function() return type(DaylightUI) == "table" end,
})
