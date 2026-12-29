-- Read mouse focus once. Never retain a foreign frame or read unit or chat text.
local _, A = ...
local box

local function identifier(value)
    -- Accept only short identifiers. Drop markup and non-identifier text.
    if A.readableProfileValue(value) and type(value)=="string" and #value<=96
        and value:match("^[A-Za-z0-9_%.:%-]+$") then return '"'..value..'"' end
    return "null"
end

local function number(value)
    if not A.finite(value) then return "null" end
    return (("%.8g"):format(value):gsub(",","."))
end

local function snapshot()
    local frame
    if GetMouseFoci then
        local foci=GetMouseFoci()
        if A.readableProfileValue(foci) and type(foci)=="table" then frame=foci[1] end
    elseif GetMouseFocus then
        frame=GetMouseFocus()
    end
    if not A.availableWeatherRegion(frame) or frame==WorldFrame or frame==UIParent or frame==box then return end

    local seen,parents={[frame]=true},{}
    local parent=frame:GetParent()
    while #parents<12 and A.availableWeatherRegion(parent) and not seen[parent] do
        seen[parent]=true
        parents[#parents+1]=identifier(parent:GetName())
        parent=parent:GetParent()
    end
    local truncated=not A.readableProfileValue(parent) or parent~=nil
    return ('{"frame":%s,"parents":[%s],"truncated":%s,"width":%s,"height":%s,"effectiveScale":%s,"strata":%s,"level":%s}'):format(
        identifier(frame:GetName()),table.concat(parents,","),tostring(truncated),
        number(frame:GetWidth()),number(frame:GetHeight()),number(frame:GetEffectiveScale()),
        identifier(frame:GetFrameStrata()),number(frame:GetFrameLevel()))
end

local function createBox()
    local edit=CreateFrame("EditBox",nil,UIParent)
    edit:SetAutoFocus(false)
    edit:SetFrameStrata("DIALOG")
    edit:SetSize(480,28)
    edit:SetPoint("CENTER",UIParent,"CENTER",0,108)
    edit:SetFontObject(ChatFontNormal)
    local bg=edit:CreateTexture(nil,"BACKGROUND")
    bg:SetPoint("TOPLEFT",edit,"TOPLEFT",-12,32)
    bg:SetPoint("BOTTOMRIGHT",edit,"BOTTOMRIGHT",12,-8)
    bg:SetColorTexture(.02,.05,.09,.97)
    local label=edit:CreateFontString(nil,"OVERLAY","GameFontNormal")
    label:SetPoint("BOTTOM",edit,"TOP",0,6)
    label:SetText(GetLocale()=="deDE" and "Skycoat · Strg+C zum Kopieren · Esc zum Schließen"
        or "Skycoat · Ctrl+C to copy · Esc to close")
    local function close(self) self:Hide() end
    edit:SetScript("OnEscapePressed",close)
    edit:SetScript("OnEnterPressed",close)
    edit:SetScript("OnEditFocusLost",close)
    edit:SetScript("OnEvent",close)
    edit:SetScript("OnHide",function(self)
        self:UnregisterEvent("PLAYER_REGEN_DISABLED")
        self:UnregisterEvent("PLAYER_LEAVING_WORLD")
        self:ClearFocus()
        self:SetText("")
    end)
    return edit
end

function A.inspectFrame(say)
    if A.runtime.combat or (InCombatLockdown and InCombatLockdown()) then
        say("Inspect a frame outside combat.")
        return
    end
    local ok,report=pcall(snapshot)
    if not ok or not report then
        if box then box:Hide() end
        say("Hover over a readable UI frame and run /skycoat inspect.")
        return
    end
    box=box or createBox()
    box:RegisterEvent("PLAYER_REGEN_DISABLED")
    box:RegisterEvent("PLAYER_LEAVING_WORLD")
    box:SetText(report)
    box:Show()
    box:SetFocus()
    box:HighlightText()
end
