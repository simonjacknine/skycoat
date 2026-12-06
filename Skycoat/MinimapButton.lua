local _, A = ...
local button, settings, openOptions, homeMap, lastEnabled
local dragging, wasDragged
local hookedMaps = setmetatable({}, {__mode = "k"})
-- Leave room for the day/night dial above and the zoom controls below.
local defaultAngle = 354

-- GetMinimapShape describes the rounded quadrants, in this order:
-- bottom right, bottom left, top right, top left. Unknown shapes use a circle.
local rounded = {
    SQUARE = {false, false, false, false},
    ["CORNER-TOPLEFT"] = {false, false, false, true},
    ["CORNER-TOPRIGHT"] = {false, false, true, false},
    ["CORNER-BOTTOMLEFT"] = {false, true, false, false},
    ["CORNER-BOTTOMRIGHT"] = {true, false, false, false},
    ["SIDE-LEFT"] = {false, true, false, true},
    ["SIDE-RIGHT"] = {true, false, true, false},
    ["SIDE-TOP"] = {false, false, true, true},
    ["SIDE-BOTTOM"] = {true, true, false, false},
    ["TRICORNER-TOPLEFT"] = {false, true, true, true},
    ["TRICORNER-TOPRIGHT"] = {true, false, true, true},
    ["TRICORNER-BOTTOMLEFT"] = {true, true, false, true},
    ["TRICORNER-BOTTOMRIGHT"] = {true, true, true, false},
}

local function radii(map)
    return map:GetWidth() / 2 + 3, map:GetHeight() / 2 + 3
end

local function place(self)
    local map = self:GetParent()
    local rx, ry = radii(map)
    local degrees = settings.minimapIconAngle
    local angle = math.rad(A.finite(degrees) and degrees % 360 or defaultAngle)
    local x, y = math.cos(angle), math.sin(angle)
    local corners = GetMinimapShape and rounded[GetMinimapShape()]
    local quadrant = 1 + (x < 0 and 1 or 0) + (y > 0 and 2 or 0)
    if corners and not corners[quadrant] then
        local side = math.max(math.abs(x), math.abs(y))
        x, y = x / side, y / side
    end
    self:ClearAllPoints()
    self:SetPoint("CENTER", map, "CENTER", x * rx, y * ry)
end

local function followCursor(self)
    -- A collector can move a visible button while a drag is in progress.
    if self:GetParent() ~= homeMap then
        self:SetScript("OnUpdate", nil)
        dragging = false
        return
    end
    local map = self:GetParent()
    local cx, cy = map:GetCenter()
    local scale = map:GetEffectiveScale()
    if not (A.finite(cx) and A.finite(cy) and A.finite(scale) and scale > 0) then return end
    local x, y = GetCursorPosition()
    if not (A.finite(x) and A.finite(y)) then return end
    local rx, ry = radii(map)
    local dx, dy = (x / scale - cx) / rx, (y / scale - cy) / ry
    if dx == 0 and dy == 0 then return end
    settings.minimapIconAngle = math.deg(math.atan2(dy, dx)) % 360
    place(self)
end

local function stopDragging(self)
    if dragging and self:GetScript("OnUpdate") == followCursor then
        self:SetScript("OnUpdate", nil)
    end
    dragging = false
end

local function onMapSizeChanged(map)
    if button and settings.minimapIcon and button:GetParent() == homeMap and map == homeMap then
        place(button)
    end
end

local function hideTooltip(self)
    if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function createButton(map)
    local iconButton = CreateFrame("Button", "SkycoatMinimapButton", map)
    iconButton:SetSize(28, 28)
    iconButton:RegisterForClicks("LeftButtonUp")
    iconButton:RegisterForDrag("LeftButton")
    iconButton:SetPassThroughButtons("RightButton", "MiddleButton", "Button4", "Button5")
    local icon = iconButton:CreateTexture(nil, "ARTWORK")
    iconButton.icon = icon
    icon:SetSize(24, 24)
    icon:SetPoint("CENTER", iconButton, "CENTER", 0, 0)
    icon:SetTexture("Interface\\Icons\\Spell_Nature_CallStorm")
    icon:SetTexCoord(.07, .93, .07, .93)
    local mask = iconButton:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local ring = iconButton:CreateTexture(nil, "OVERLAY")
    iconButton.border = ring
    ring:SetSize(30, 30)
    ring:SetPoint("CENTER", iconButton, "CENTER", 0, 0)
    ring:SetAtlas("UI-HUD-Minimap-Frame-Cycle")

    iconButton:SetScript("OnEnter", function(self)
        if dragging or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Skycoat")
        GameTooltip:AddLine("Linksklick öffnet die Einstellungen.", 1, 1, 1)
        if self:GetParent() == homeMap then
            GameTooltip:AddLine("Zum Verschieben am Kartenrand ziehen.", 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    iconButton:SetScript("OnLeave", hideTooltip)
    iconButton:SetScript("OnMouseDown", function(self, mouseButton)
        if mouseButton == "LeftButton" then wasDragged = false end
    end)
    iconButton:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "LeftButton" and (not wasDragged or self:GetParent() ~= homeMap) then openOptions() end
    end)
    iconButton:SetScript("OnDragStart", function(self)
        if self:GetParent() ~= homeMap then return end
        dragging, wasDragged = true, true
        hideTooltip(self)
        followCursor(self)
        self:SetScript("OnUpdate", followCursor)
    end)
    iconButton:SetScript("OnDragStop", function(self)
        if dragging and self:GetParent() == homeMap then followCursor(self) end
        stopDragging(self)
    end)
    iconButton:SetScript("OnHide", function(self)
        stopDragging(self)
        hideTooltip(self)
    end)
    return iconButton
end

function A.updateMinimapButton(db, openCallback)
    settings, openOptions = db, openCallback
    local visibilityChanged = lastEnabled ~= db.minimapIcon
    lastEnabled = db.minimapIcon
    if button and button:GetParent() ~= homeMap and button:GetParent() ~= Minimap then
        -- Drawer and minimap-holder addons own the position and frame level of
        -- collected buttons. Only change visibility for an explicit toggle.
        stopDragging(button)
        if visibilityChanged then
            if db.minimapIcon then button:Show() else button:Hide() end
        end
        return button
    end
    if not db.minimapIcon or not Minimap then
        if button then button:Hide() end
        return button
    end
    if not button then
        -- The client restricts SetPassThroughButtons during combat. The login
        -- driver retries creation on PLAYER_REGEN_ENABLED.
        if InCombatLockdown() then return end
        button = createButton(Minimap)
    elseif button:GetParent() ~= Minimap then
        button:SetParent(Minimap)
    end
    homeMap = Minimap
    if not hookedMaps[homeMap] and homeMap.HookScript then
        homeMap:HookScript("OnSizeChanged", onMapSizeChanged)
        hookedMaps[homeMap] = true
    end
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    place(button)
    button:Show()
    return button
end
