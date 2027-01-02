-- Optional development capture, deliberately separate from adapter activation.
-- No data from quest rows, unit names, chat contents, SavedVariables or arbitrary
-- frame names. Private widget paths below are specific to the checked releases.
local _, adapter = ...
local function number(n)
    assert(adapter.finite(n))
    if math.abs(n)<.00001 then return "0" end
    return (("%.8g"):format(n):gsub(",","."))
end

local classifications={normal=true,elite=true,rare=true,rareelite=true,worldboss=true}
local function snapshot(sample,version)
    local _,build,_,interface=GetBuildInfo()
    assert(interface==16001 and build:match("^%d+$"))
    local fields={}
    local function field(key,value) fields[#fields+1]='"'..key..'":'..value end
    local function label(key,value) field(key,'"'..value..'"') end
    local root
    local function add(key,region)
        local b=assert(adapter.bounds(region))
        root=root or b
        local k=b.scale/root.scale
        -- Offsets from the host's TOPLEFT, positive down. Child size is
        -- expressed in host units even when the child is independently scaled.
        field(key,"["..table.concat({number(b.x*k-root.x),number(root.top-b.top*k),
            number(b.width*k),number(b.height*k),number(b.scale)},",").."]")
    end
    local function optional(key,region)
        if region and region:IsShown() then add(key,region) end
    end

    -- FlareUI parks some controls at zero alpha and reuses hidden textures.
    -- Only emit optional decoration that is actually visible.
    local function decoration(key,region)
        if not region or (region.IsForbidden and region:IsForbidden()) or not region:IsVisible() then return end
        local alpha=(region.GetEffectiveAlpha or region.GetAlpha)(region)
        if adapter.finite(alpha) and alpha>0 then add(key,region); return true end
    end

    if sample=="expanded" or sample=="collapsed" then
        local tracker=FlareUI.ObjectiveTracker
        local parts=tracker.Pad.Parts()
        local head=parts.header
        assert(parts.holder==FlareUI_ObjectiveTracker and parts.holder==tracker:GetFrame()
            and not parts.state.preview and not parts.state.editMode)
        add("root",parts.holder)
        add("header",head)
        assert(head:GetParent()==parts.holder)
        add("list",parts.scroll)
        add("title",head.title)
        add("minimize",head.minimize)
        for _,id in ipairs({"zone","sort","autoAccept","autoTurnIn"}) do optional(id,head[id]) end
        local strip=head.ftStrip
        if strip then
            for _,id in ipairs({"L","M","R"}) do optional("strip"..id,strip[id]) end
        end
        local foot=head.foot and head.foot.ftStrip
        optional("foot",foot and foot.M)
        optional("hints",FlareUI.PadTracker and FlareUI.PadTracker.hints)
        field("padOpen",FlareUI.PadTracker and FlareUI.PadTracker.open and "true" or "false")
    elseif sample=="player" or sample=="target" or sample=="focus" then
        local api=FlareUI_UnitFramesAPI
        assert(api.version==1)
        local unit=api:GetFrame(sample)
        add("root",unit)
        optional("health",unit.Health)
        optional("power",unit.Power)
        local portrait,mask=api:GetPortrait(sample)
        if portrait then add("portrait",portrait) end
        local rank
        local ring=unit.RingFrame
        if ring then
            decoration("ring",ring.Centre)
            decoration("levelDisc",ring.Disc)
            if decoration("boss",ring.Boss) then
                local atlas=ring.Boss:GetAtlas()
                if (not issecretvalue or not issecretvalue(atlas)) and type(atlas)=="string" then rank=adapter.bossArt[atlas:lower()] end
            end
        end
        decoration("nameBox",unit.PlateFrame and unit.PlateFrame.NameBox)
        if sample~="player" then
            if UnitClassification then
                local c=UnitClassification(sample)
                if (not issecretvalue or not issecretvalue(c)) and classifications[c] then
                    label("classification",c)
                end
            end
            decoration("classIcon",unit.ClassIcon)
            decoration("questIcon",unit.QuestIcon)
            local dragon=unit.FUIDragon
            if dragon then
                if decoration("dragonTop",dragon.top) then rank=dragon.kind end
                decoration("dragonSegment",dragon.seg)
                decoration("dragonBottom",dragon.bot)
                for i,region in ipairs(dragon.run) do decoration("dragonRun"..i,region) end
            end
        end
        if (not issecretvalue or not issecretvalue(rank)) and (rank=="Elite" or rank=="Boss" or rank=="Rare") then
            label("rankKind",rank)
        end
        label("shape",portrait and (mask and "round" or "square") or "none")
    elseif sample:match("^bar[1-8]$") then
        local id="FlareUI_ActionBar"..sample:sub(4)
        add("root",_G[id])
        add("grid",_G[id.."Grid"])
    elseif sample=="xp" then
        local bar=FlareUI.XPBar:GetFrame()
        add("root",bar)
        optional("left",bar.Left)
        optional("right",bar.Right)
    elseif sample=="minimap" then
        local map=FlareUI.Minimap
        local square=map.IsSquare()
        if square then add("root",map.Frame) else add("root",MinimapCluster) end
        add("map",Minimap)
        if square then
            decoration("header",map.Header)
            -- Only maps with independent top controls position these
            -- regions separately. Never call the host's settings migration.
            if type(map.TopHidden)=="function" then
                decoration("zone",MinimapCluster.ZoneTextButton)
                decoration("clock",TimeManagerClockButton)
            end
            decoration("border",map.BorderAbove and map.BorderAbove.Bronze)
        else
            decoration("header",MinimapCluster.ZoneTextButton)
            if not decoration("compass",MinimapCompassTextureUnderlay) then
                decoration("compass",MinimapCompassTexture)
            end
        end
        decoration("tracking",MinimapCluster.Tracking)
        decoration("calendar",GameTimeFrame)
        decoration("drawer",FlareUI_DrawerButton)
        decoration("sundial",MinimapCluster.DielFrame)
        label("shape",square and "square" or "round")
    elseif sample=="chat" then
        add("root",ChatFrame1.FlareUI_Skin)
    else
        return
    end
    label("sample",sample)
    label("version",version)
    label("build",build)
    field("uiScale",number(UIParent:GetEffectiveScale()))
    field("gamepad",FlareUI.IsGamepadUI() and "true" or "false")
    return "{"..table.concat(fields,",").."}"
end

local box
local function copyBox()
    local edit=CreateFrame("EditBox",nil,UIParent)
    edit:SetAutoFocus(false)
    edit:SetFrameStrata("DIALOG")
    edit:SetFontObject(ChatFontNormal)
    edit:SetSize(480,28)
    edit:SetPoint("CENTER",UIParent,"CENTER",0,108)
    local bg=edit:CreateTexture(nil,"BACKGROUND")
    bg:SetPoint("TOPLEFT",edit,"TOPLEFT",-12,32)
    bg:SetPoint("BOTTOMRIGHT",edit,"BOTTOMRIGHT",12,-8)
    bg:SetColorTexture(.02,.05,.09,.97)
    local title=edit:CreateFontString(nil,"OVERLAY","GameFontNormal")
    title:SetPoint("BOTTOM",edit,"TOP",0,6)
    title:SetText("FlareUI layout · Ctrl+C to copy · Esc to close")
    local function close(self) self:Hide() end
    for _,event in ipairs({"OnEscapePressed","OnEnterPressed","OnEditFocusLost","OnEvent"}) do
        edit:SetScript(event,close)
    end
    edit:SetScript("OnHide",function(self)
        self:UnregisterEvent("PLAYER_REGEN_DISABLED")
        self:UnregisterEvent("PLAYER_LEAVING_WORLD")
        self:ClearFocus()
        self:SetText("")
    end)
    return edit
end

SLASH_SKYCOATFLARE1="/scflare"
SlashCmdList.SKYCOATFLARE=function(message)
    if box then box:Hide() end
    if InCombatLockdown() then
        DEFAULT_CHAT_FRAME:AddMessage("Skycoat · Capture outside combat.")
        return
    end
    local action=message:lower():match("^%s*(.-)%s*$")
    if action=="status" then
        DEFAULT_CHAT_FRAME:AddMessage("Skycoat · "..adapter.status())
        return
    end
    if action=="stop" then
        DEFAULT_CHAT_FRAME:AddMessage("Skycoat · "..adapter.stop())
        return
    end
    local version,reason=adapter.release()
    if not version then
        DEFAULT_CHAT_FRAME:AddMessage("Skycoat · "..reason)
        return
    end
    local ok,report=pcall(snapshot,action,version)
    if not ok then
        DEFAULT_CHAT_FRAME:AddMessage("Skycoat · A live, visible FlareUI "..version.." layout is required. Close Edit Mode and settings.")
    elseif not report then
        DEFAULT_CHAT_FRAME:AddMessage("Skycoat · /scflare expanded | collapsed | player | target | focus | minimap | bar1–bar8 | xp | chat | status | stop")
    else
        box=box or copyBox()
        box:RegisterEvent("PLAYER_REGEN_DISABLED")
        box:RegisterEvent("PLAYER_LEAVING_WORLD")
        box:SetText(report)
        box:Show()
        box:SetFocus()
        box:HighlightText()
    end
end
