local _, A = ...
local abs, min, max = math.abs, math.min, math.max
local frameAtlas="ui-hud-actionbar-frame"
local slotAtlas="ui-hud-actionbar-iconframe-slot"
local normalAtlas="ui-hud-actionbar-iconframe"
local buttonNames={}
for i=1,12 do buttonNames[i]="ActionButton"..i end

local function visible(o)
    if not o then return false end
    -- An unreadable obstruction invalidates the binding just like an unreadable
    -- anchor. No protected action attributes, spell IDs or text are needed.
    if o.IsForbidden and o:IsForbidden() then error("inaccessible HUD region") end
    local shown=A.edgeVisible(o)
    if not shown and issecretvalue and (issecretvalue(o:IsVisible())
        or issecretvalue(o.GetEffectiveAlpha and o:GetEffectiveAlpha() or o:GetAlpha())) then
        error("unreadable HUD visibility")
    end
    return shown
end
local function contains(a,b)
    return a.left<=b.left and a.right>=b.right and a.bottom<=b.bottom and a.top>=b.top
end
local function near(a,b,margin)
    return a.left<b.right+margin and a.right>b.left-margin
        and a.bottom<b.top+margin and a.top>b.bottom-margin
end
local function sameRect(a,b,tolerance)
    return abs(a.left-b.left)<=tolerance and abs(a.right-b.right)<=tolerance
        and abs(a.bottom-b.bottom)<=tolerance and abs(a.top-b.top)<=tolerance
end
local function block(g,rect)
    if not near(g.rim,rect,44) then return end
    if contains(rect,g.rim) then g.covered=true end
    for _,other in ipairs(g.blocks) do
        if contains(other,rect) then return end
    end
    g.blocks[#g.blocks+1]=rect
end

-- Only inspect the selected bar's visible native branches. In particular a
-- proc can extend outside its button, as can a nested hotkey or flyout arrow.
local function protect(g,o,depth)
    if not o or A.ownedFrames[o] or not visible(o) then return end
    if o:GetObjectType()=="MaskTexture" then return end
    local w,h=o:GetSize()
    if w>0 and h>0 then block(g,assert(A.edgeBox(o,g.anchor,.75))) end
    if depth>0 and o.GetChildren then
        for _,r in ipairs({o:GetRegions()}) do protect(g,r,0) end
        for _,child in ipairs({o:GetChildren()}) do protect(g,child,depth-1) end
    end
end

local neighbors={"MultiBarBottomLeft","MultiBarBottomRight","MultiBarLeft","MultiBarRight",
    "MultiBar5","MultiBar6","MultiBar7","StanceBar","PetActionBar","PossessActionBar",
    "MultiCastActionBarFrame","ExtraAbilityContainer","ExtraActionBarFrame","MicroMenuContainer","BagsBar",
    "MainStatusTrackingBarContainer","SecondaryStatusTrackingBarContainer","SpellFlyout"}
local extensions={"Arrow","HotKey","Count","Name","SpellActivationAlert","SpellCastAnimFrame",
    "CooldownFlash","TargetReticleAnimFrame","AssistedCombatHighlightFrame","AssistedCombatRotationFrame"}
local function protectNeighbors(g)
    for _,name in ipairs(neighbors) do
        local other=_G[name]
        if visible(other) then
            local rect=assert(A.edgeBox(other,g.anchor,2))
            -- Includes the 128-unit cast/assisted-combat animation frames.
            if near(g.rim,rect,120) then
                block(g,rect)
                protect(g,other.BarFrameTexture,0)
                if other.bars then
                    for _,track in pairs(other.bars) do
                        if visible(track) then
                            protect(g,track.ExhaustionTick,0)
                            protect(g,track.OverlayFrame and track.OverlayFrame.Text,0)
                        end
                    end
                end
                if other.actionButtons then
                    for _,b in ipairs(other.actionButtons) do
                        if visible(b) then
                            protect(g,b.NormalTexture,0)
                            for _,key in ipairs(extensions) do protect(g,b[key],1) end
                        end
                    end
                end
            end
        end
    end
end

function A.specialActionMode()
    if visible(OverrideActionBar) or visible(PetBattleFrame) then return true end
    if EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive() then return true end
    if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then return true end
    if KeybindFrames_InQuickKeybindMode and KeybindFrames_InQuickKeybindMode() then return true end
    if ActionBarController_GetCurrentActionBarState and
        ActionBarController_GetCurrentActionBarState()~=LE_ACTIONBAR_STATE_MAIN then return true end
    if C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle() then return true end
    if C_ActionBar then
        return (C_ActionBar.HasOverrideActionBar and C_ActionBar.HasOverrideActionBar())
            or (C_ActionBar.HasVehicleActionBar and C_ActionBar.HasVehicleActionBar())
            or (C_ActionBar.HasTempShapeshiftActionBar and C_ActionBar.HasTempShapeshiftActionBar())
    end
end

local function stockButton(b,slot,containerBox)
    return b.SlotArt and b.SlotArt:GetParent()==b and visible(b.SlotArt)
        and A.edgeAtlas(b.SlotArt)==slotAtlas and b.NormalTexture and b.NormalTexture:GetParent()==b
        and A.edgeAtlas(b.NormalTexture)==normalAtlas
        and (not b.GetNormalTexture or b:GetNormalTexture()==b.NormalTexture)
        and sameRect(slot,containerBox,1)
end
A.stockActionButton=stockButton

-- The stock layout uses a stable container even for an empty hidden slot.
-- Measure those containers at their effective scale and verify the art still
-- wraps the actual grid. No default count, button width or orientation is used
-- to construct the rim.
local function inspectButtons(g,bar,body,containers,checkButton)
    local shown=bar.shownButtonContainers
    if #shown==0 or #shown>#buttonNames or #bar.actionButtons~=#buttonNames then return false end
    local stride=math.ceil(#shown/bar.numRows)
    local rects={}
    local active,layoutCount=0,0
    for i,b in ipairs(bar.actionButtons) do
        if b~=_G[buttonNames[i]] or b.bar~=bar or b.index~=i or b:GetObjectType()~="CheckButton"
            or b:GetParent()~=b.container or b.container:GetParent()~=bar then return false end
        containers[b.container]=true
        if visible(b.container) then
            layoutCount=layoutCount+1
            -- The stock spacer has exactly one button and no art. A foreign
            -- skin or a replacement button attached to it is unsupported.
            for _,r in ipairs({b.container:GetRegions()}) do if visible(r) then return false end end
            for _,child in ipairs({b.container:GetChildren()}) do
                if child~=b and not A.ownedFrames[child] and visible(child) then return false end
            end
        end
        if visible(b) then
            local slot=assert(A.edgeBox(b,g.anchor))
            local containerBox=assert(A.edgeBox(b.container,g.anchor))
            if checkButton then
                if not checkButton(b,g,slot,containerBox) then return false end
            elseif not stockButton(b,slot,containerBox) then return false end
            active=active+1
            protect(g,b,2)
        end
    end
    if active==0 or layoutCount~=#shown then return false end
    local envelope={left=math.huge,right=-math.huge,bottom=math.huge,top=-math.huge}
    for i,c in ipairs(shown) do
        if not containers[c] or not visible(c) then return false end
        local r=assert(A.edgeBox(c,g.anchor))
        if r.left>=r.right or r.bottom>=r.top then return false end
        rects[i]=r
        local along=(i-1)%stride
        local laneStart,firstLane=rects[i-along],rects[along+1]
        if bar.isHorizontal then
            if abs(r.bottom-laneStart.bottom)>1 or abs(r.left-firstLane.left)>1 then return false end
        elseif abs(r.left-laneStart.left)>1 or abs(r.top-firstLane.top)>1 then return false end
        for j=1,i-1 do
            if near(rects[j],r,-1) then return false end
        end
        envelope.left=min(envelope.left,r.left)
        envelope.right=max(envelope.right,r.right)
        envelope.bottom=min(envelope.bottom,r.bottom)
        envelope.top=max(envelope.top,r.top)
    end
    return sameRect(body,envelope,1.5)
end

local function actionEdges(checkButton)
    if InCombatLockdown and InCombatLockdown() then return end
    local bar=MainActionBar
    if not visible(bar) or bar:GetParent()~=UIParent or bar.buttonTemplate~="MainBarActionBarButtonTemplate"
        or not bar.isNormalBar or bar.attachedFrame or bar.busy or bar.hideBarArt
        or visible(bar.Selection) or A.specialActionMode() then return end
    local art=bar.BorderArt
    if not visible(art) or art:GetParent()~=bar or A.edgeAtlas(art)~=frameAtlas
        or not (bar.EndCaps and bar.EndCaps:GetParent()==bar and bar.ActionBarPageNumber
        and bar.ActionBarPageNumber:GetParent()==bar) then return end
    if type(bar.isHorizontal)~="boolean" or not A.finite(bar.numRows) or bar.numRows<1
        or bar.numRows%1~=0 or type(bar.shownButtonContainers)~="table" or type(bar.actionButtons)~="table" then return end
    local body=assert(A.edgeBox(bar,art))
    local border=assert(A.edgeBox(art,art))
    -- MainActionBar.xml anchors BorderArt at (-6,+6) and (+4,-5).
    if not sameRect(border,{left=body.left-6,right=body.right+4,bottom=body.bottom-5,top=body.top+6},1.5) then return end
    -- The painted lip of the native nine-slice starts about three logical
    -- units inside its texture. Stop short of the rounded corners.
    local l,r,b,t=border.left+3,border.right-3,border.bottom+3,border.top-3
    local corner=6
    if r-l<=2*corner or t-b<=2*corner then return end
    local g={owner=bar,anchor=art,blocks={assert(A.edgeBox(bar,art,.75))},
        rim={left=l,right=r,bottom=b,top=t},segments={
            {x1=l+corner,y1=t,x2=r-corner,y2=t,nx=0,ny=1,face="top"},
            {x1=l+corner,y1=b,x2=r-corner,y2=b,nx=0,ny=-1,face="bottom"},
            {x1=l,y1=b+corner,x2=l,y2=t-corner,nx=-1,ny=0,face="side"},
            {x1=r,y1=b+corner,x2=r,y2=t-corner,nx=1,ny=0,face="side"},
        }}
    local containers={}
    if not inspectButtons(g,bar,body,containers,checkButton) then return end
    -- EndCaps itself fills the complete bar. Camelot allows each sculpture
    -- to move separately; protect the two actual cap frames (and their art).
    if visible(bar.EndCaps) then
        protect(g,assert(bar.EndCaps.LeftEndCap),1)
        protect(g,assert(bar.EndCaps.RightEndCap),1)
    end
    protect(g,bar.ActionBarPageNumber,1)
    for _,region in ipairs({bar:GetRegions()}) do
        if region~=art and visible(region) then
            if contains(assert(A.edgeBox(region,art,.75)),body) then return end
            protect(g,region,0)
        end
    end
    for _,child in ipairs({bar:GetChildren()}) do
        if not (containers[child] or child==bar.EndCaps or child==bar.ActionBarPageNumber or A.ownedFrames[child])
            and visible(child) then
            -- Includes localized vehicle controls, stock dividers and foreign
            -- attachments. A replacement overlay spanning the bar is ambiguous.
            if contains(assert(A.edgeBox(child,art,.75)),body) then return end
            protect(g,child,1)
        end
    end
    protectNeighbors(g)
    if not g.covered then return g end
end

function A.actionEdges(checkButton)
    local ok,g=pcall(actionEdges,checkButton)
    if ok then return g end
end
