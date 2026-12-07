local _, A = ...
-- malkkav/FlareUI 7.2.7. Read the live widgets: its module switches and
-- several style changes take effect only after a reload.
local unitNames = {player="FlareUI_UF_Player", target="FlareUI_UF_Target"}

local function hasEdge(frame)
    local backdrop = frame and frame.GetBackdrop and frame:GetBackdrop()
    return backdrop and backdrop.edgeFile and backdrop.edgeFile ~= ""
end

local block = A.uiBlock

local function blockFields(g, object, ...)
    if not object then return end
    for i = 1, select("#", ...) do
        block(g, object[select(i, ...)], 2)
    end
end

local function blockChildren(g, frame)
    if not frame then return end
    for _, child in ipairs({frame:GetChildren()}) do
        if not A.ownedFrames[child] then block(g, child, 2) end
    end
end

-- FlareUI installs an anonymous input plane over exactly the minimap. It
-- contains no art or children. Other edge controls keep their normal blockers.
local function mapInputPlane(child)
    if child:GetObjectType() ~= "Frame" or child:GetParent() ~= Minimap
        or child:GetRegions() or child:GetChildren() then return false end
    local rect = A.edgeBox(child, Minimap)
    local map = A.edgeBox(Minimap, Minimap)
    return rect and map and math.abs(rect.left-map.left) < .5 and math.abs(rect.right-map.right) < .5
        and math.abs(rect.top-map.top) < .5 and math.abs(rect.bottom-map.bottom) < .5
end

local function blockMapControls(g, mm)
    blockFields(g, MinimapCluster, "DielFrame", "IndicatorFrame", "Tracking", "ZoneTextButton")
    blockFields(g, _G, "GameTimeFrame", "TimeManagerClockButton", "AddonCompartmentFrame",
        "FlareUIFinderEye", "FlareUIVehicleExit", "FlareUIDurability", "FlareUI_DrawerButton",
        "FlareUI_MinimapBag", "FlareUI_MinimapMenu", "FlareUIMinimapButton", "ExpansionLandingPageMinimapButton")
    block(g, mm.Header, 2)
    if mm.ButtonHolder then
        for _, button in ipairs({mm.ButtonHolder:GetChildren()}) do A.mapControl(g, button) end
    end
    -- The Info Bar is an anonymous frame on the square art or the round
    -- cluster. Its cell plates distinguish it from the full-size click surface.
    for _, child in ipairs({(mm.Frame or MinimapCluster):GetChildren()}) do
        if child.Plates then block(g, child, 2) end
    end
    -- Other collectors can leave buttons on the original minimap. Avoid
    -- unpacking thousands of nodes on a gathering addon's map.
    for _, parent in ipairs({Minimap, MinimapBackdrop}) do
        if parent.GetNumChildren and parent:GetNumChildren() > 512 then
            g.unsafe = true
            return
        end
        for _, child in ipairs({parent:GetChildren()}) do
            if not A.ownedFrames[child] then
                if child.IsForbidden and child:IsForbidden() then g.unsafe = true; return end
                local kind = child:GetObjectType()
                if kind == "Button" or kind == "CheckButton" or child:IsMouseEnabled() and not mapInputPlane(child) then
                    A.mapControl(g, child)
                end
            end
        end
    end
end

local function minimap(ui)
    local mm = ui.Minimap
    if not mm or not (mm.initialized or mm.Frame) then return nil, false end
    local footprint = mm.Frame or Minimap
    if mm.mapFaded or not A.edgeVisible(Minimap) or not MinimapCluster
        or Minimap:GetParent() ~= MinimapCluster.MinimapContainer then return nil, true, footprint end
    local g
    if mm.IsSquare() then
        local frame, border, above = mm.Frame, mm.Border, mm.BorderAbove
        if not (frame and frame:GetParent() == MinimapCluster and border and border:GetParent() == frame
            and above and above:GetParent() == frame) then return nil, true, footprint end
        -- Border None hides the bronze, all eight metal pieces and the LSM
        -- backdrop. The square terrain alone is not a frame.
        if not (A.edgeVisible(above.Bronze) or A.edgeVisible(above.Flare) and hasEdge(above.Flare)
            or A.edgeVisible(border.TopEdge)) then return nil, true, footprint end
        g = A.uiOuterEdge(frame, frame, "rect")
    else
        local host, compass = MinimapBackdrop, MinimapCompassTexture
        local atlas = A.edgeAtlas(compass)
        local rotating = atlas == "ui-hud-minimap-frame-pointer" or atlas == "ui-hud-minimap-frame-pointer-c60"
        if rotating then
            compass = MinimapCompassTextureUnderlay
            atlas = A.edgeAtlas(compass)
            if (atlas ~= "ui-hud-minimap-frame-circle" and atlas ~= "ui-hud-minimap-frame-circle-c60")
                or not GetPlayerFacing or not A.finite(GetPlayerFacing()) then
                return nil, true, footprint
            end
        elseif atlas ~= "ui-hud-minimap-frame" and atlas ~= "ui-hud-minimap-frame-c60" then return nil, true, footprint end
        if not (host and host:GetParent() == Minimap and A.edgeVisible(compass)
            and compass:GetParent() == host) or A.edgeVisible(host.StaticOverlayTexture)
            or GetMinimapShape and GetMinimapShape() ~= "ROUND" then return nil, true, footprint end
        local box = A.edgeBox(compass, Minimap)
        if not box or math.abs(box.left + box.right) > 2 or math.abs(box.top + box.bottom) > 2 then
            return nil, true, footprint
        end
        -- The terrain stays stationary even when the pointer rotates. Only
        -- its outside is used; the control and calendar frames remain clear.
        g = A.uiOuterEdge(host, Minimap, "round")
        if g then
            g.rotating = rotating
            -- The compass can have a different scale from the terrain.
            -- edgeBox already expresses its dimensions in Minimap units.
            local w,h=box.right-box.left,box.top-box.bottom
            if math.abs(w-h)<=1 then
                local radius=A.mapRim(w,h)
                for _,seg in ipairs(g.segments) do seg.r=radius end
                g.innerRadius=radius-1
            end
        end
    end
    if g then blockMapControls(g, mm) end
    return g, true, footprint
end

local function tracker(ui)
    local frame = _G.FlareUI_ObjectiveTracker
    local ot = ui.ObjectiveTracker
    if ot and ot.WantedInMode and not ot.WantedInMode() and not A.edgeVisible(frame)
        and A.edgeVisible(ObjectiveTrackerFrame) then return nil, false end
    if not frame then return nil, ot and ot.initialized or false end
    if not A.edgeVisible(frame) then return nil, true, _G.FlareUI_ObjectiveTrackerButton end
    if frame:GetParent() ~= UIParent or not hasEdge(frame) then return nil, true, frame end
    local g = A.uiOuterEdge(frame, frame, "rect")
    if g then
        -- The three-piece header and foot strips can project past the outer
        -- frame. The item buttons are separate secure children of UIParent.
        for _, child in ipairs({frame:GetChildren()}) do
            if child.ftStrip then blockFields(g, child.ftStrip, "L", "M", "R") end
            if child.minimize then blockFields(g, child, "minimize", "zone", "sort", "autoAccept", "autoTurnIn") end
        end
        local i = 1
        while _G["FlareUI_TrackerItem"..i] do
            block(g, _G["FlareUI_TrackerItem"..i], 3)
            i = i + 1
        end
        block(g, _G.FlareUI_ObjectiveTrackerButton, 2)
    end
    return g, true
end

local function unit(key)
    local api = _G.FlareUI_UnitFramesAPI
    local named = _G[unitNames[key]]
    local frame = api and api.GetFrame and api:GetFrame(key) or named
    local native = _G[key == "player" and "PlayerFrame" or "TargetFrame"]
    if not frame then return nil, native and native.FlareUI_Hidden or false end
    if frame ~= named or frame.fuiUnit ~= key or frame.fuiSample or not A.edgeVisible(frame)
        or not (frame.Border and frame.Border:GetParent() == frame) then return nil, true, frame end
    local ring, g = frame.RingFrame
    if ring and ring:IsShown() then
        -- Both ring styles offset their art from the nominal ring frame.
        -- Centre is FlareUI's measured circle, including the mirrored layout.
        if not (ring:GetParent() == frame and ring.Centre and ring.Centre:GetParent() == ring
            and A.edgeVisible(ring.Art)) then return nil, true, frame end
        g = A.uiOuterEdge(frame, ring.Centre, "round")
        if g then
            block(g, frame, 1)
            blockFields(g, ring, "Disc", "Corner", "Attack", "Boss", "PvPDisc", "PvPTimer")
            if frame.PlateFrame then
                for _, piece in ipairs(frame.PlateFrame.pieces or {}) do block(g, piece, 1) end
            end
        end
    elseif hasEdge(frame.Border) then
        g = A.uiOuterEdge(frame, frame.Border, "rect")
    end
    if g then
        blockFields(g, frame, "Cast", "Combo", "RaidIcon", "ReadyIcon", "RestIcon", "LeaderIcon",
            "RoleIcon", "ClassIcon", "QuestIcon", "PvPIcon", "ThreatText", "NameAboveText")
        blockFields(g, frame.Cast, "Icon", "IconFrame")
        for _, button in ipairs(frame.FlareUI_Enchants and frame.FlareUI_Enchants.enchants or {}) do
            block(g, button, 2)
        end
        blockFields(g, frame.PvPTimer, "Text")
        local dragon = frame.FUIDragon
        blockFields(g, dragon, "top", "seg", "bot")
        for _, piece in ipairs(dragon and dragon.run or {}) do block(g, piece, 2) end
        for _, entry in pairs(frame.Auras or {}) do block(g, entry.container, 2) end
        if key == "target" and ComboFrame and ComboFrame:GetParent() == frame then
            blockChildren(g, ComboFrame)
        end
        blockFields(g, _G, "FlareUI_UF_TargetOfTarget", "FlareUI_UF_Pet", "FlareUI_UF_Focus",
            "FlareUI_UF_PlayerCastBar")
    end
    return g, true, frame
end

local function actionButton(b, g, slot, container)
    if not b.FlareUI_ButtonHooked then return A.stockActionButton(b, slot, container) end
    -- FlareUI scales the button itself (0.5..2), leaving its Blizzard spacer
    -- in place. Check its actual extent at the anchor's effective scale.
    local w, h = container.right-container.left, container.top-container.bottom
    if w <= 0 or h <= 0 then return false end
    local sx, sy = (slot.right-slot.left)/w, (slot.top-slot.bottom)/h
    if sx < .49 or sx > 2.01 or math.abs(sx-sy) > .02
        or math.abs(slot.left+slot.right-container.left-container.right) > w*math.abs(sx-1)+2
        or math.abs(slot.top+slot.bottom-container.top-container.bottom) > h*math.abs(sy-1)+2 then return false end
    if not b.FlareUI_Bordered then return A.stockActionButton(b, slot, slot) end
    local edge, icon = b.FlareUI_Border, b.icon or b.Icon
    if not (A.edgeVisible(edge) and edge:GetParent() == b and hasEdge(edge)
        and A.edgeVisible(icon) and icon:GetParent() == b) then return false end
    local e, i = A.edgeBox(edge, g.anchor), A.edgeBox(icon, g.anchor)
    return e and i and math.abs(e.left-i.left) <= 1 and math.abs(e.right-i.right) <= 1
        and math.abs(e.top-i.top) <= 1 and math.abs(e.bottom-i.bottom) <= 1
end

local function inspectFlare(key)
    local ui = _G.FlareUI
    if type(ui) ~= "table" then return nil, false end
    if key == "minimap" then return minimap(ui) end
    if key == "tracker" then return tracker(ui) end
    if unitNames[key] then return unit(key) end
    local name=A.actionBarNames[key]
    if name then
        local button=_G[key=="actionbar" and "ActionButton1" or name.."Button1"]
        if button and button.FlareUI_ButtonHooked then
            return A.actionEdges(actionButton,key), true, _G[name]
        end
    end
    if key=="xp" and FlareUI_XPBar then
        local bar=FlareUI_XPBar
        local section=bar.Left
        if A.edgeVisible(bar) and section and A.edgeVisible(section) and section.info and section.info.kind=="xp"
            and bar.Border and bar.Border:GetParent()==bar then
            local anchor=hasEdge(bar.Border) and bar.Border or section
            local g=A.uiOuterEdge(section,anchor,"rect",4)
            if g then
                blockFields(g,section,"Text")
                blockFields(g,bar.Right,"Text")
                block(g,bar.Pip,1)
                if anchor==section then block(g,bar.Right,1) end
                return g,true,bar
            end
        end
        return nil,true,A.edgeVisible(bar) and bar or nil
    end
    return nil, false
end

A.registerUIAdapter({
    id = "FlareUI",
    addons = {"FlareUI"},
    keys = A.uiAdapterActionKeys({"minimap", "tracker", "player", "target", "xp"}),
    inspect = inspectFlare,
    detect = function() return type(FlareUI) == "table" end,
})
