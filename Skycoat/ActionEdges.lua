local _, A = ...
local abs, min, max = math.abs, math.min, math.max
local frameAtlas="ui-hud-actionbar-frame"
local slotAtlas="ui-hud-actionbar-iconframe-slot"
local normalAtlas="ui-hud-actionbar-iconframe"
local function stockAtlas(o,name)
    local atlas=A.edgeAtlas(o)
    return atlas==name or atlas==name.."-c60" or atlas==name.."-2x" or atlas==name.."-c60-2x"
end
local barTemplates={actionbar="MainBarActionBarButtonTemplate"}
for i=2,8 do barTemplates["actionbar"..i]="MultiBar"..(i-1).."ButtonTemplate" end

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

local function obstructionBounds(g,o,pad)
    local rect=A.edgeBox(o,g.anchor,pad)
    if rect then return rect end
    -- A shown texture can have an atlas size before it has any anchor.
    -- It occupies no screen pixels. An anchored but unreadable box still
    -- invalidates the binding so protected geometry is never guessed.
    if o.GetNumPoints and o:GetNumPoints()==0 then return end
    error("unreadable HUD bounds")
end

-- Only inspect the selected bar's visible native branches. In particular a
-- proc can extend outside its button, as can a nested hotkey or flyout arrow.
local function protect(g,o,depth)
    if not o or A.ownedFrames[o] or not visible(o) then return end
    if o:GetObjectType()=="MaskTexture" then return end
    local w,h=o:GetSize()
    if w>0 and h>0 then
        local rect=obstructionBounds(g,o,.75)
        if rect then block(g,rect) end
    end
    if depth>0 and o.GetChildren then
        for _,r in ipairs({o:GetRegions()}) do protect(g,r,0) end
        for _,child in ipairs({o:GetChildren()}) do protect(g,child,depth-1) end
    end
end

local neighbors={"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight","MultiBarLeft","MultiBarRight",
    "MultiBar5","MultiBar6","MultiBar7","StanceBar","PetActionBar","PossessActionBar",
    "MultiCastActionBarFrame","ExtraAbilityContainer","ExtraActionBarFrame","MicroMenuContainer","BagsBar",
    "MainStatusTrackingBarContainer","SecondaryStatusTrackingBarContainer","SpellFlyout"}
local extensions={"Arrow","HotKey","Count","Name","SpellActivationAlert","SpellCastAnimFrame",
    "CooldownFlash","TargetReticleAnimFrame","AssistedCombatHighlightFrame","AssistedCombatRotationFrame"}
local function protectNeighbors(g)
    for _,name in ipairs(neighbors) do
        local other=_G[name]
        if other~=g.owner and other~=g.container and visible(other) then
            local rect=obstructionBounds(g,other,2)
            -- Includes the 128-unit cast/assisted-combat animation frames.
            if rect and near(g.rim,rect,120) then
                -- Additional action bars can retain a twelve-slot layout
                -- rectangle when all their buttons are hidden. Only their
                -- visible artwork and buttons can occlude this weather.
                if not other.actionButtons then block(g,rect) end
                protect(g,other.BorderArt,0)
                if visible(other.EndCaps) then
                    protect(g,other.EndCaps.LeftEndCap,1)
                    protect(g,other.EndCaps.RightEndCap,1)
                end
                protect(g,other.ActionBarPageNumber,1)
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
                            block(g,assert(A.edgeBox(b,g.anchor,1)))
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
    local stock=stockAtlas(b.NormalTexture,normalAtlas) and visible(b.SlotArt) and stockAtlas(b.SlotArt,slotAtlas)
    -- MultiBar buttons run UpdateButtonArt during CreateFrame, before the
    -- owner assigns button.bar. They can retain AddRow without hideBarArt.
    local bare=stockAtlas(b.NormalTexture,normalAtlas.."-addrow") and (b.bar~=MainActionBar or b.bar.hideBarArt)
        and not visible(b.SlotArt) and visible(b.SlotBackground)
        and stockAtlas(b.SlotBackground,normalAtlas.."-background")
    return (stock or bare) and b.SlotArt and b.SlotArt:GetParent()==b and b.NormalTexture:GetParent()==b
        and (not b.GetNormalTexture or b:GetNormalTexture()==b.NormalTexture)
        and sameRect(slot,containerBox,1)
end
A.stockActionButton=stockButton

-- The stock layout uses a stable container even for an empty hidden slot.
-- Measure those containers at their effective scale and verify the art still
-- wraps the actual grid. No default count, button width or orientation is used
-- to construct the rim.
local function inspectButtons(g,bar,body,containers,checkButton,prefix,edges)
    local shown=bar.shownButtonContainers
    if #shown==0 or #shown>12 or #bar.actionButtons~=12 then return false end
    local stride=math.ceil(#shown/bar.numRows)
    local rects={}
    local active,layoutCount=0,0
    for i,b in ipairs(bar.actionButtons) do
        if b~=_G[prefix..i] or b.bar~=bar or b.index~=i or b:GetObjectType()~="CheckButton"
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
            if edges then
                local border=b.FlareUI_Bordered and b.FlareUI_Border or b.NormalTexture
                local rect=assert(A.edgeBox(border,g.anchor))
                -- Stand just outside both the painted border and the button's
                -- clickable bounds, also on scaled or closely spaced buttons.
                edges[#edges+1]={left=min(slot.left,rect.left)-1,right=max(slot.right,rect.right)+1,
                    bottom=min(slot.bottom,rect.bottom)-1,top=max(slot.top,rect.top)+1}
            end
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

local function exposedButtons(g,edges)
    -- Only the visible buttons define the perimeter. Hidden spacers and
    -- unfilled ends of short rows do not provide a ledge.
    local seg=g.segments
    for _,r in ipairs(edges) do
        local top,bottom,left,right=true,true,true,true
        for _,q in ipairs(edges) do
            if q~=r then
                if q.right>r.left+3 and q.left<r.right-3 then
                    if q.top>r.top+1 and q.bottom<r.top+1 then top=false end
                    if q.bottom<r.bottom-1 and q.top>r.bottom-1 then bottom=false end
                end
                if q.top>r.bottom+3 and q.bottom<r.top-3 then
                    if q.left<r.left-1 then left=false end
                    if q.right>r.right+1 then right=false end
                end
            end
        end
        if top then seg[#seg+1]={x1=r.left+3,x2=r.right-3,y1=r.top,y2=r.top,nx=0,ny=1,face="top"} end
        if bottom then seg[#seg+1]={x1=r.left+3,x2=r.right-3,y1=r.bottom,y2=r.bottom,nx=0,ny=-1,face="bottom"} end
        if left then seg[#seg+1]={x1=r.left,x2=r.left,y1=r.bottom+3,y2=r.top-3,nx=-1,ny=0,face="side"} end
        if right then seg[#seg+1]={x1=r.right,x2=r.right,y1=r.bottom+3,y2=r.top-3,nx=1,ny=0,face="side"} end
    end
end

local function actionEdges(checkButton,key)
    if InCombatLockdown and InCombatLockdown() then return end
    local name=A.actionBarNames[key]
    local bar=_G[name]
    if not visible(bar) or bar:GetParent()~=UIParent or bar.buttonTemplate~=barTemplates[key]
        or not bar.isNormalBar or bar.attachedFrame or bar.busy
        or visible(bar.Selection) or A.specialActionMode() then return end
    if type(bar.isHorizontal)~="boolean" or not A.finite(bar.numRows) or bar.numRows<1
        or bar.numRows%1~=0 or type(bar.shownButtonContainers)~="table" or type(bar.actionButtons)~="table" then return end
    if key~="actionbar" or bar.hideBarArt then
        if visible(bar.BorderArt) then return end
        local body=assert(A.edgeBox(bar,bar))
        local g={owner=bar,anchor=bar,uiShape="segments",blocks={},rim=body,segments={}}
        local containers,edges={},{}
        local prefix=key=="actionbar" and "ActionButton" or name.."Button"
        if not inspectButtons(g,bar,body,containers,checkButton,prefix,edges) then return end
        -- On a one-button layout the button fills its own holder. Its inner
        -- rectangle blocks the icon but leaves the exterior edges usable.
        g.covered=nil
        exposedButtons(g,edges)
        for _,region in ipairs({bar:GetRegions()}) do protect(g,region,0) end
        for _,child in ipairs({bar:GetChildren()}) do
            if child==bar.EndCaps then
                protect(g,child.LeftEndCap,1); protect(g,child.RightEndCap,1)
            elseif not containers[child] then protect(g,child,1) end
        end
        protectNeighbors(g)
        if not g.covered then return g end
        return
    end
    local art=bar.BorderArt
    if not visible(art) or art:GetParent()~=bar or not stockAtlas(art,frameAtlas)
        or not (bar.EndCaps and bar.EndCaps:GetParent()==bar and bar.ActionBarPageNumber
        and bar.ActionBarPageNumber:GetParent()==bar) then return end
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
    if not inspectButtons(g,bar,body,containers,checkButton,"ActionButton") then return end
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

function A.actionEdges(checkButton,key)
    local ok,g=pcall(actionEdges,checkButton,key or "actionbar")
    if ok then return g end
end

-- Normalized samples of the upper opaque outline of the shipped left-hand
-- atlases. Their right-hand elements mirror the same artwork. Keep deposits
-- on the broad head and wing ridges, away from feather tips and empty pixels.
local capRidges={
    gryphon={{.25,.22,.425,.09},{.425,.09,.55,.048},{.55,.048,.60,.072},{.70,.12,.775,.09},{.775,.09,.85,.108}},
    gryphonClassic={{.35,.207,.425,.10},{.425,.10,.525,.071},{.525,.071,.60,.086},
        {.675,.086,.75,.05},{.75,.05,.85,.086},{.85,.086,.925,.143}},
    wyvern={{.575,.281,.65,.156},{.675,.072,.75,.096},{.775,.03,.825,.018},{.825,.018,.90,.054}},
    wyvernClassic={{.425,.464,.525,.271},{.55,.086,.625,.071},{.65,.05,.725,.043},
        {.725,.043,.80,.079},{.80,.079,.875,.143}},
}
function A.actionCapEdges(key)
    local bar=MainActionBar
    if InCombatLockdown and InCombatLockdown() or not visible(bar) or A.specialActionMode()
        or bar:GetParent()~=UIParent or not visible(bar.EndCaps) then return end
    local cap=bar.EndCaps[A.actionCaps[key]]
    if not visible(cap) or cap:GetParent()~=bar.EndCaps or not visible(cap.Texture)
        or cap.Texture:GetParent()~=cap or visible(cap.Selection) then return end
    local art=cap.Texture
    local atlas=A.edgeAtlas(art)
    local left=key=="actioncapleft"
    local suffix=left and "left" or "right"
    -- Strip the resolution suffix, which has the same normalized silhouette.
    if not atlas then return end
    local figure,style=atlas:match("^ui%-hud%-actionbar%-(%a+)%-"..suffix.."(.*)$")
    if not figure then return end
    style=style:gsub("%-2x$","")
    if style~="" and style~="-c60" then return end
    local sheet=art.GetTextureFileID and art:GetTextureFileID()
    local classic=style=="-c60" or sheet==7948328 or sheet==7948326
    local ridges=capRidges[figure..(classic and "Classic" or "")]
    if not ridges then return end
    local w,h=art:GetSize()
    if not (A.finite(w) and A.finite(h) and w>0 and h>0) then return end
    local g={owner=cap,anchor=art,container=bar,uiShape="segments",rim=assert(A.edgeBox(art,art)),segments={},blocks={}}
    for _,ridge in ipairs(ridges) do
        local x1,y1=(ridge[1]-.5)*w,(.5-ridge[2])*h
        local x2,y2=(ridge[3]-.5)*w,(.5-ridge[4])*h
        if not left then
            -- The older right-hand atlas has a slightly different crop.
            local inset=classic and 0 or (figure=="gryphon" and .025 or .0125)*w
            x1,x2,y1,y2=-x2-inset,-x1-inset,y2,y1
        end
        local dx,dy=x2-x1,y2-y1
        local length=math.sqrt(dx*dx+dy*dy)
        g.segments[#g.segments+1]={x1=x1,y1=y1,x2=x2,y2=y2,nx=-dy/length,ny=dx/length,face="top"}
    end
    protect(g,bar.ActionBarPageNumber,1)
    protect(g,bar.EndCaps[left and "RightEndCap" or "LeftEndCap"],1)
    protect(g,bar.BorderArt,0)
    protectNeighbors(g)
    if not g.covered then return g end
end

-- Split a horizontal lip where a neighbouring frame changes the free height.
-- Sampling by exposed length keeps a short uncovered end alive even when a
-- long stretch of this bar sits immediately below a second row.
local function appendLedge(group,x1,y1,x2,y2,nx,ny,room)
    local length=abs(x2-x1)+abs(y2-y1)
    if length<2 then return end
    group[#group+1]={x1=x1,y1=y1,x2=x2,y2=y2,nx=nx,ny=ny,len=length,room=room}
    group.length=group.length+length
end
function A.actionSnowGroup(g)
    local group={length=0}
    for _,s in ipairs(g.groups.top) do
        if s.ny~=1 or s.x2<=s.x1 then return end
        local cuts={s.x1,s.x2}
        local above={}
        for _,b in ipairs(g.blocks) do
            if b.top>s.y1 and b.bottom<s.y1+A.maxOverhang and b.left<s.x2 and b.right>s.x1 then
                above[#above+1]=b
                cuts[#cuts+1]=max(s.x1,b.left)
                cuts[#cuts+1]=min(s.x2,b.right)
            end
        end
        table.sort(cuts)
        local start,lastRoom=s.x1,nil
        for i=2,#cuts do
            if cuts[i]>cuts[i-1] then
                local x=(cuts[i]+cuts[i-1])*.5
                local room=A.maxOverhang
                for _,b in ipairs(above) do
                    if x>b.left and x<b.right then room=min(room,b.bottom-s.y1) end
                end
                if room~=lastRoom then
                    if lastRoom and lastRoom>=1 then appendLedge(group,start,s.y1,cuts[i-1],s.y1,0,1,lastRoom) end
                    start,lastRoom=cuts[i-1],room
                end
            end
        end
        if lastRoom and lastRoom>=1 then appendLedge(group,start,s.y1,s.x2,s.y1,0,1,lastRoom) end
    end
    -- Flush rows have no horizontal gap. Their exposed end rims still catch
    -- a narrow strip of windblown snow and flakes descending alongside them.
    if #group==0 then
        for _,s in ipairs(g.groups.side) do
            local low,high=min(s.y1,s.y2),max(s.y1,s.y2)
            local length=min((high-low)*.5,14)
            for _,y in ipairs({high-length*.5,(low+high)*.5,low+length*.5}) do
                local found
                for step=0,3 do
                    -- The outermost normal texture can extend one pixel past
                    -- the nine-slice even when the native buttons are square.
                    local x=s.x1+s.nx*.5*step
                    if A.edgeClear(g,x+s.nx*1.25,y,s.nx,0,length*.5,1.25) then
                        appendLedge(group,x,y-length*.5,x,y+length*.5,s.nx,0,2.5)
                        found=true
                        break
                    end
                end
                if found then break end
            end
        end
    end
    return group
end

local function experience(container)
    if not visible(container) or visible(container.Selection) then return end
    local track=container.GetShownBar and container:GetShownBar()
    if not track then
        for _,candidate in pairs(container.bars or {}) do
            if candidate.isExpBar and visible(candidate) then track=candidate; break end
        end
    end
    if not track or not track.isExpBar or track:GetParent()~=container or not visible(track) then return end
    -- The status manager resizes the progress track independently of the
    -- fixed-size frame texture. Follow its painted extent at custom widths.
    local anchor=track
    local art=container.BarFrameTexture
    if visible(art) and art:GetParent()==container and A.edgeAtlas(art)=="ui-hud-experiencebar-frame" then
        local border=A.edgeBox(art,track)
        if border and sameRect(border,assert(A.edgeBox(track,track)),8) then anchor=art end
    end
    local g=A.uiOuterEdge(track,anchor,"rect",4)
    if not g then return end
    g.container=container
    protect(g,track.ExhaustionTick,1)
    protect(g,track.OverlayFrame and track.OverlayFrame.Text,0)
    protectNeighbors(g)
    if not g.covered then return g end
end
function A.experienceEdges()
    if InCombatLockdown and InCombatLockdown() then return end
    for _,name in ipairs({"MainStatusTrackingBarContainer","SecondaryStatusTrackingBarContainer"}) do
        local ok,g=pcall(experience,_G[name])
        if ok and g then return g end
    end
end
