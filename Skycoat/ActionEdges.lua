local _, A = ...
local abs, min, max = math.abs, math.min, math.max
local frameAtlas="ui-hud-actionbar-frame"
local slotAtlas="ui-hud-actionbar-iconframe-slot"
local normalAtlas="ui-hud-actionbar-iconframe"
local atlasNames={}
for _,base in ipairs({frameAtlas,slotAtlas,normalAtlas,normalAtlas.."-addrow",normalAtlas.."-background"}) do
    atlasNames[base]={[base]=true,[base.."-c60"]=true,[base.."-2x"]=true,[base.."-c60-2x"]=true}
end
local function stockAtlas(o,name)
    return atlasNames[name][A.edgeAtlas(o)]==true
end
local barTemplates={actionbar="MainBarActionBarButtonTemplate"}
for i=2,8 do barTemplates["actionbar"..i]="MultiBar"..(i-1).."ButtonTemplate" end
local buttonNames={}
for key,name in pairs(A.actionBarNames) do
    local list={}
    local prefix=key=="actionbar" and "ActionButton" or name.."Button"
    for i=1,12 do list[i]=prefix..i end
    buttonNames[key]=list
end

local freeWork
local function takeWork()
    local work=freeWork
    if work then freeWork,work.next=work.next,nil; return work end
    return {containers={},grid={},edges={},box={},body={},slot={},holder={}}
end
local function releaseWork(work)
    for holder in pairs(work.containers) do work.containers[holder]=nil end
    work.output,work.ax,work.ay,work.scale=nil,nil,nil,nil
    work.next,freeWork=freeWork,work
end
local function scan(inspect,key,scratch,checkButton)
    if scratch and scratch.actionScanning then scratch=nil end
    local busy=scratch and scratch.busy
    if scratch then scratch.actionScanning,scratch.busy=true,true end
    local work=takeWork()
    local ok,g=pcall(inspect,key,work,scratch,checkButton)
    releaseWork(work)
    if scratch then scratch.actionScanning,scratch.busy=false,busy end
    if ok then return g end
end
local function pooled(pool,index)
    if not pool then return {} end
    local row=pool[index]
    if not row then row={}; pool[index]=row end
    return row
end
local function beginGeometry(work,owner,anchor,scratch)
    local g=A.nativeEdgeGeometry(owner,anchor,scratch)
    if not g then return end
    if scratch then
        work.output,work.ax,work.ay,work.scale=scratch,scratch.ax,scratch.ay,scratch.scale
        scratch.actionRim=scratch.actionRim or {}
        g.rim=scratch.actionRim
    else g.rim={} end
    return g
end
local function measure(work,obj,anchor,pad,out)
    return A.edgeBox(obj,anchor,pad,work.ax,work.ay,work.scale,out or work.box)
end
local function line(g,scratch,x1,y1,x2,y2,nx,ny,face)
    local i=#g.segments+1
    local s=pooled(scratch and scratch.lines,i)
    s.x1,s.y1,s.x2,s.y2,s.nx,s.ny,s.face=x1,y1,x2,y2,nx,ny,face
    g.segments[i]=s
end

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
local function block(g,rect,work)
    if not near(g.rim,rect,A.iceFallDepth+4) then return end
    if contains(rect,g.rim) then g.covered=true end
    for _,other in ipairs(g.blocks) do
        if contains(other,rect) then return end
    end
    local i=#g.blocks+1
    local saved=pooled(work.output and work.output.boxes,i)
    saved.left,saved.right,saved.bottom,saved.top=rect.left,rect.right,rect.bottom,rect.top
    g.blocks[i]=saved
end

local function obstructionBounds(g,o,pad,work)
    local rect=measure(work,o,g.anchor,pad)
    if rect then return rect end
    -- A shown texture can have an atlas size before it has any anchor.
    -- It occupies no screen pixels. An anchored but unreadable box still
    -- invalidates the binding so protected geometry is never guessed.
    if o.GetNumPoints and o:GetNumPoints()==0 then return end
    error("unreadable HUD bounds")
end

-- Only inspect the selected bar's visible native branches. In particular a
-- proc can extend outside its button, as can a nested hotkey or flyout arrow.
local protect
local function protectAll(g,work,depth,...)
    for i=1,select("#",...) do
        local o=select(i,...)
        if o==nil then break end
        protect(g,o,depth,work)
    end
end
protect=function(g,o,depth,work)
    if not o or A.ownedFrames[o] or not visible(o) then return end
    if o:GetObjectType()=="MaskTexture" then return end
    local w,h=o:GetSize()
    if w>0 and h>0 then
        local rect=obstructionBounds(g,o,.75,work)
        if rect then block(g,rect,work) end
    end
    if depth>0 and o.GetChildren then
        protectAll(g,work,0,o:GetRegions())
        protectAll(g,work,depth-1,o:GetChildren())
    end
end

local neighbors={"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight","MultiBarLeft","MultiBarRight",
    "MultiBar5","MultiBar6","MultiBar7","StanceBar","PetActionBar","PossessActionBar",
    "MultiCastActionBarFrame","ExtraAbilityContainer","ExtraActionBarFrame","MicroMenuContainer","BagsBar",
    "MainStatusTrackingBarContainer","SecondaryStatusTrackingBarContainer","SpellFlyout"}
local extensions={"Arrow","HotKey","Count","Name","SpellActivationAlert","SpellCastAnimFrame",
    "CooldownFlash","TargetReticleAnimFrame","AssistedCombatHighlightFrame","AssistedCombatRotationFrame"}
local function protectNeighbors(g,work)
    for _,name in ipairs(neighbors) do
        local other=_G[name]
        if other~=g.owner and other~=g.container and visible(other) then
            local rect=obstructionBounds(g,other,2,work)
            -- Includes the 128-unit cast/assisted-combat animation frames.
            if rect and near(g.rim,rect,120) then
                -- Additional action bars can retain a twelve-slot layout
                -- rectangle when all their buttons are hidden. Only their
                -- visible artwork and buttons can occlude this weather.
                if not other.actionButtons then block(g,rect,work) end
                protect(g,other.BorderArt,0,work)
                if visible(other.EndCaps) then
                    protect(g,other.EndCaps.LeftEndCap,1,work)
                    protect(g,other.EndCaps.RightEndCap,1,work)
                end
                protect(g,other.ActionBarPageNumber,1,work)
                protect(g,other.BarFrameTexture,0,work)
                if other.bars then
                    for _,track in pairs(other.bars) do
                        if visible(track) then
                            protect(g,track.ExhaustionTick,0,work)
                            protect(g,track.OverlayFrame and track.OverlayFrame.Text,0,work)
                        end
                    end
                end
                if other.actionButtons then
                    for _,b in ipairs(other.actionButtons) do
                        if visible(b) then
                            block(g,assert(measure(work,b,g.anchor,1)),work)
                            protect(g,b.NormalTexture,0,work)
                            for _,key in ipairs(extensions) do protect(g,b[key],1,work) end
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
local function emptySpacer(...)
    for i=1,select("#",...) do
        local r=select(i,...)
        if r==nil then break end
        if visible(r) then return false end
    end
    return true
end
local function onlyButton(button,...)
    for i=1,select("#",...) do
        local child=select(i,...)
        if child==nil then break end
        if child~=button and not A.ownedFrames[child] and visible(child) then return false end
    end
    return true
end

-- The stock layout uses a stable container even for an empty hidden slot.
-- Measure those containers at their effective scale and verify the art still
-- wraps the actual grid. No default count, button width or orientation is used
-- to construct the rim.
local function inspectButtons(g,bar,body,work,checkButton,names,edges)
    local shown=bar.shownButtonContainers
    if #shown==0 or #shown>12 or #bar.actionButtons~=12 then return false end
    local stride=math.ceil(#shown/bar.numRows)
    local rects,containers=work.grid,work.containers
    local active,layoutCount=0,0
    for i,b in ipairs(bar.actionButtons) do
        if b~=_G[names[i]] or b.bar~=bar or b.index~=i or b:GetObjectType()~="CheckButton"
            or b:GetParent()~=b.container or b.container:GetParent()~=bar then return false end
        containers[b.container]=true
        if visible(b.container) then
            layoutCount=layoutCount+1
            -- The stock spacer has exactly one button and no art. A foreign
            -- skin or a replacement button attached to it is unsupported.
            if not emptySpacer(b.container:GetRegions()) or not onlyButton(b,b.container:GetChildren()) then return false end
        end
        if visible(b) then
            local slot=assert(measure(work,b,g.anchor,nil,work.slot))
            local containerBox=assert(measure(work,b.container,g.anchor,nil,work.holder))
            if checkButton then
                if not checkButton(b,g,slot,containerBox) then return false end
            elseif not stockButton(b,slot,containerBox) then return false end
            active=active+1
            if edges then
                local border=b.FlareUI_Bordered and b.FlareUI_Border or b.NormalTexture
                local rect=assert(measure(work,border,g.anchor))
                -- Stand just outside both the painted border and the button's
                -- clickable bounds, also on scaled or closely spaced buttons.
                local out=pooled(work.edges,active)
                out.left,out.right=min(slot.left,rect.left)-1,max(slot.right,rect.right)+1
                out.bottom,out.top=min(slot.bottom,rect.bottom)-1,max(slot.top,rect.top)+1
            end
            protect(g,b,2,work)
        end
    end
    if active==0 or layoutCount~=#shown then return false end
    local left,right,bottom,top=math.huge,-math.huge,math.huge,-math.huge
    for i,c in ipairs(shown) do
        if not containers[c] or not visible(c) then return false end
        local r=assert(measure(work,c,g.anchor,nil,pooled(rects,i)))
        if r.left>=r.right or r.bottom>=r.top then return false end
        local along=(i-1)%stride
        local laneStart,firstLane=rects[i-along],rects[along+1]
        if bar.isHorizontal then
            if abs(r.bottom-laneStart.bottom)>1 or abs(r.left-firstLane.left)>1 then return false end
        elseif abs(r.left-laneStart.left)>1 or abs(r.top-firstLane.top)>1 then return false end
        for j=1,i-1 do
            if near(rects[j],r,-1) then return false end
        end
        left,right=min(left,r.left),max(right,r.right)
        bottom,top=min(bottom,r.bottom),max(top,r.top)
    end
    if abs(body.left-left)<=1.5 and abs(body.right-right)<=1.5 and abs(body.bottom-bottom)<=1.5 and abs(body.top-top)<=1.5 then return active end
end

local function exposedButtons(g,edges,count,scratch)
    -- Only the visible buttons define the perimeter. Hidden spacers and
    -- unfilled ends of short rows do not provide a ledge.
    for i=1,count do
        local r=edges[i]
        local top,bottom,left,right=true,true,true,true
        for j=1,count do
            local q=edges[j]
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
        if top then line(g,scratch,r.left+3,r.top,r.right-3,r.top,0,1,"top") end
        if bottom then line(g,scratch,r.left+3,r.bottom,r.right-3,r.bottom,0,-1,"bottom") end
        if left then line(g,scratch,r.left,r.bottom+3,r.left,r.top-3,-1,0,"side") end
        if right then line(g,scratch,r.right,r.bottom+3,r.right,r.top-3,1,0,"side") end
    end
end

local function barRegions(g,work,art,body,...)
    for i=1,select("#",...) do
        local r=select(i,...)
        if r==nil then break end
        if r~=art and visible(r) then
            if contains(assert(measure(work,r,art,.75)),body) then return false end
            protect(g,r,0,work)
        end
    end
    return true
end
local function barChildren(g,work,bar,art,body,...)
    for i=1,select("#",...) do
        local child=select(i,...)
        if child==nil then break end
        if not art then
            if child==bar.EndCaps then
                protect(g,child.LeftEndCap,1,work); protect(g,child.RightEndCap,1,work)
            elseif not work.containers[child] then protect(g,child,1,work) end
        elseif not (work.containers[child] or child==bar.EndCaps or child==bar.ActionBarPageNumber or A.ownedFrames[child])
            and visible(child) then
            -- A replacement overlay spanning the bar is ambiguous.
            if contains(assert(measure(work,child,art,.75)),body) then return false end
            protect(g,child,1,work)
        end
    end
    return true
end
local function actionEdges(key,work,scratch,checkButton)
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
        local g=beginGeometry(work,bar,bar,scratch)
        if not g then return end
        g.uiShape="segments"
        local body=assert(measure(work,bar,bar,nil,g.rim))
        local count=inspectButtons(g,bar,body,work,checkButton,buttonNames[key],true)
        if not count then return end
        -- On a one-button layout the button fills its own holder. Its inner
        -- rectangle blocks the icon but leaves the exterior edges usable.
        g.covered=nil
        exposedButtons(g,work.edges,count,scratch)
        protectAll(g,work,0,bar:GetRegions())
        barChildren(g,work,bar,nil,nil,bar:GetChildren())
        protectNeighbors(g,work)
        if not g.covered then return g end
        return
    end
    local art=bar.BorderArt
    if not visible(art) or art:GetParent()~=bar or not stockAtlas(art,frameAtlas)
        or not (bar.EndCaps and bar.EndCaps:GetParent()==bar and bar.ActionBarPageNumber
        and bar.ActionBarPageNumber:GetParent()==bar) then return end
    local g=beginGeometry(work,bar,art,scratch)
    if not g then return end
    local body=assert(measure(work,bar,art,nil,work.body))
    local border=assert(measure(work,art,art))
    -- MainActionBar.xml anchors BorderArt at (-6,+6) and (+4,-5).
    if abs(border.left-(body.left-6))>1.5 or abs(border.right-(body.right+4))>1.5
        or abs(border.bottom-(body.bottom-5))>1.5 or abs(border.top-(body.top+6))>1.5 then return end
    -- The painted lip of the native nine-slice starts about three logical
    -- units inside its texture. Stop short of the rounded corners.
    local l,r,b,t=border.left+3,border.right-3,border.bottom+3,border.top-3
    local corner=6
    if r-l<=2*corner or t-b<=2*corner then return end
    g.rim.left,g.rim.right,g.rim.bottom,g.rim.top=l,r,b,t
    g.blocks[1]=assert(measure(work,bar,art,.75,pooled(scratch and scratch.boxes,1)))
    line(g,scratch,l+corner,t,r-corner,t,0,1,"top")
    line(g,scratch,l+corner,b,r-corner,b,0,-1,"bottom")
    line(g,scratch,l,b+corner,l,t-corner,-1,0,"side")
    line(g,scratch,r,b+corner,r,t-corner,1,0,"side")
    if not inspectButtons(g,bar,body,work,checkButton,buttonNames[key]) then return end
    -- EndCaps itself fills the complete bar. Camelot allows each sculpture
    -- to move separately; protect the two actual cap frames (and their art).
    if visible(bar.EndCaps) then
        protect(g,assert(bar.EndCaps.LeftEndCap),1,work)
        protect(g,assert(bar.EndCaps.RightEndCap),1,work)
    end
    protect(g,bar.ActionBarPageNumber,1,work)
    if not barRegions(g,work,art,body,bar:GetRegions()) or not barChildren(g,work,bar,art,body,bar:GetChildren()) then return end
    protectNeighbors(g,work)
    if not g.covered then return g end
end

function A.actionEdges(checkButton,key,scratch)
    return scan(actionEdges,key or "actionbar",scratch,checkButton)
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
local capAtlases={}
for _,figure in ipairs({"gryphon","wyvern"}) do
    for _,side in ipairs({"left","right"}) do
        local base="ui-hud-actionbar-"..figure.."-"..side
        local stock={side=side,ridges=capRidges[figure],classic=capRidges[figure.."Classic"],inset=figure=="gryphon" and .025 or .0125}
        local classic={side=side,ridges=stock.classic,classic=stock.classic,inset=0}
        capAtlases[base],capAtlases[base.."-2x"]=stock,stock
        capAtlases[base.."-c60"],capAtlases[base.."-c60-2x"]=classic,classic
    end
end
local function actionCapEdges(key,work,scratch)
    local bar=MainActionBar
    if InCombatLockdown and InCombatLockdown() or not visible(bar) or A.specialActionMode()
        or bar:GetParent()~=UIParent or not visible(bar.EndCaps) then return end
    local cap=bar.EndCaps[A.actionCaps[key]]
    if not visible(cap) or cap:GetParent()~=bar.EndCaps or not visible(cap.Texture)
        or cap.Texture:GetParent()~=cap or visible(cap.Selection) then return end
    local art=cap.Texture
    local left=key=="actioncapleft"
    local design=capAtlases[A.edgeAtlas(art)]
    if not design or design.side~=(left and "left" or "right") then return end
    local sheet=art.GetTextureFileID and art:GetTextureFileID()
    local classic=design.inset==0 or sheet==7948328 or sheet==7948326
    local ridges=classic and design.classic or design.ridges
    local w,h=art:GetSize()
    if not (A.finite(w) and A.finite(h) and w>0 and h>0) then return end
    local g=beginGeometry(work,cap,art,scratch)
    if not g then return end
    g.container,g.uiShape=bar,"segments"
    assert(measure(work,art,art,nil,g.rim))
    for _,ridge in ipairs(ridges) do
        local x1,y1=(ridge[1]-.5)*w,(.5-ridge[2])*h
        local x2,y2=(ridge[3]-.5)*w,(.5-ridge[4])*h
        if not left then
            -- The older right-hand atlas has a slightly different crop.
            local inset=classic and 0 or design.inset*w
            x1,x2,y1,y2=-x2-inset,-x1-inset,y2,y1
        end
        local dx,dy=x2-x1,y2-y1
        local length=math.sqrt(dx*dx+dy*dy)
        line(g,scratch,x1,y1,x2,y2,-dy/length,dx/length,"top")
    end
    protect(g,bar.ActionBarPageNumber,1,work)
    protect(g,bar.EndCaps[left and "RightEndCap" or "LeftEndCap"],1,work)
    protect(g,bar.BorderArt,0,work)
    protectNeighbors(g,work)
    if not g.covered then return g end
end
function A.actionCapEdges(key,scratch)
    return scan(actionCapEdges,key,scratch)
end

-- Split a horizontal lip where a neighbouring frame changes the free height.
-- Sampling by exposed length keeps a short uncovered end alive even when a
-- long stretch of this bar sits immediately below a second row.
local function appendLedge(group,pool,x1,y1,x2,y2,nx,ny,room)
    local dx,dy=x2-x1,y2-y1
    local length=abs(dx)+abs(dy)
    if length<2 then return end
    local i=#group+1
    local s=pooled(pool,i)
    local inv=1/length
    s.x1,s.y1,s.x2,s.y2,s.nx,s.ny,s.room=x1,y1,x2,y2,nx,ny,room
    s.dx,s.dy,s.len,s.invLen,s.tx,s.ty=dx,dy,length,inv,dx*inv,dy*inv
    group[i]=s
    group.length=group.length+length
end
local function clearList(list)
    for i=#list,1,-1 do list[i]=nil end
end
function A.actionSnowGroup(g,scratch)
    local buffers=scratch and scratch.actionSnow
    if not buffers then
        buffers={group={},cuts={},above={},rows={}}
        if scratch then scratch.actionSnow=buffers end
    end
    local group,cuts,above=buffers.group,buffers.cuts,buffers.above
    clearList(group)
    group.length,group.lastPosition,group.lastSegment,group.lastDistance=0,nil,nil,nil
    for _,s in ipairs(g.groups.top) do
        if s.ny~=1 or s.x2<=s.x1 then return end
        clearList(cuts)
        clearList(above)
        cuts[1],cuts[2]=s.x1,s.x2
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
                    if lastRoom and lastRoom>=1 then appendLedge(group,buffers.rows,start,s.y1,cuts[i-1],s.y1,0,1,lastRoom) end
                    start,lastRoom=cuts[i-1],room
                end
            end
        end
        if lastRoom and lastRoom>=1 then appendLedge(group,buffers.rows,start,s.y1,s.x2,s.y1,0,1,lastRoom) end
    end
    -- Flush rows have no horizontal gap. Their exposed end rims still catch
    -- a narrow strip of windblown snow and flakes descending alongside them.
    if #group==0 then
        for _,s in ipairs(g.groups.side) do
            local low,high=min(s.y1,s.y2),max(s.y1,s.y2)
            local length=min((high-low)*.5,14)
            for sample=1,3 do
                local y=sample==1 and high-length*.5 or sample==2 and (low+high)*.5 or low+length*.5
                local found
                for step=0,3 do
                    -- The outermost normal texture can extend one pixel past
                    -- the nine-slice even when the native buttons are square.
                    local x=s.x1+s.nx*.5*step
                    if A.edgeClear(g,x+s.nx*1.25,y,s.nx,0,length*.5,1.25) then
                        appendLedge(group,buffers.rows,x,y-length*.5,x,y+length*.5,s.nx,0,2.5)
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

local experienceContainers={"MainStatusTrackingBarContainer","SecondaryStatusTrackingBarContainer"}
local function experience(container,work,scratch)
    if not visible(container) or visible(container.Selection) then return end
    local track=container.GetShownBar and container:GetShownBar()
    if not track and container.bars then
        for _,candidate in pairs(container.bars) do
            if candidate.isExpBar and visible(candidate) then track=candidate; break end
        end
    end
    if not track or not track.isExpBar or track:GetParent()~=container or not visible(track) then return end
    -- The status manager resizes the progress track independently of the
    -- fixed-size frame texture. Follow its painted extent at custom widths.
    local anchor=track
    local art=container.BarFrameTexture
    if visible(art) and art:GetParent()==container and A.edgeAtlas(art)=="ui-hud-experiencebar-frame" then
        local border=measure(work,art,track,nil,work.body)
        if border and sameRect(border,assert(measure(work,track,track)),8) then anchor=art end
    end
    local g=A.uiOuterEdge(track,anchor,"rect",4,scratch)
    if not g then return end
    if scratch then work.output,work.ax,work.ay,work.scale=scratch,scratch.ax,scratch.ay,scratch.scale end
    g.container=container
    protect(g,track.ExhaustionTick,1,work)
    protect(g,track.OverlayFrame and track.OverlayFrame.Text,0,work)
    protectNeighbors(g,work)
    if not g.covered then return g end
end
function A.experienceEdges(scratch)
    if InCombatLockdown and InCombatLockdown() then return end
    for _,name in ipairs(experienceContainers) do
        local g=scan(experience,_G[name],scratch)
        if g then return g end
    end
end
