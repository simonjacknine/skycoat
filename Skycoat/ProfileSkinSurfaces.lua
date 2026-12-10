local _, A = ...
local S = A.skinSurface
local checked, field, parent = S.checked, S.field, S.parent
local child, visible, attached, rect, near = S.child, S.visible, S.attached, S.rect, S.near
local white = "interface\\buttons\\white8x8"
local xpID = "FlareUI-7.2.7-XP-Thin-568"
local trackerID = "FlareUI-7.2.7-Tracker-Title-250"
local ruleID, boxID = "DaylightUI-2.6.3-Tracker-Quest-Rule", "DaylightUI-2.6.3-Tracker-Box-Top"
local flareBar = "FlareUI-7.2.7-ActionBar-Frames-"
local dayBar = "DaylightUI-2.6.3-ActionBar-Panel-"
local daySquare = "DaylightUI-2.6.3-ActionBar-Square70-"
local barKeys = {"main","bar2","left","right","bar5","bar6","bar7","bar8"}
local action, keys = {}, {xp=true,tracker=true}
for i, barKey in ipairs(barKeys) do
    local key = i == 1 and "actionbar" or "actionbar"..i
    action[key] = {dayKey=barKey, dayFrame="DaylightUIBar"..i,
        first=i==1 and "ActionButton1" or A.actionBarNames[key].."Button1"}
    keys[key] = true
end

local function methodSignals(key, object, methods)
    A.watchWeatherMethods(key, object, methods, S.callback(key).signal)
end

local backdropMethods, tint = {"SetBackdrop","ClearBackdrop"}, {"SetBackdropBorderColor"}
local borderAlphas, borderCallbacks = {}, {}
local function paintedBorder(frame)
    local _,_,_,a = frame:GetBackdropBorderColor()
    return A.finite(a) and a > .002
end
local function watchBorderTint(key, frame)
    local painted = paintedBorder(frame)
    if not borderCallbacks[key] then
        local values = setmetatable({}, {__mode="k"})
        borderAlphas[key] = values
        borderCallbacks[key] = function(edge)
            if not S.callback(key).watching(edge) then return end
            local ok, on = pcall(paintedBorder,edge)
            on = ok and on
            if on ~= values[edge] then
                values[edge] = on
                S.callback(key).signal()
            end
        end
    end
    borderAlphas[key][frame] = painted
    A.watchWeatherMethods(key,frame,tint,borderCallbacks[key])
    return painted
end
local function border(key, frame, file, size)
    if not visible(frame) then return false end
    A.watchWeatherMethods(key, frame, backdropMethods, S.callback(key).changed)
    local bd = checked(frame:GetBackdrop())
    local path = field(bd,"edgeFile")
    if type(path) ~= "string" or path:lower():gsub("/", "\\") ~= file or not near(field(bd,"edgeSize"),size) then return false end
    return watchBorderTint(key,frame)
end
local thin = "interface\\addons\\flareui\\media\\borders\\flareui-thin.tga"
local frames = "interface\\addons\\flareui\\media\\borders\\flareui-frames.tga"

local function coincides(object, host)
    local x,y,w,h = rect(object, host)
    local hx,hy,hw,hh = rect(host,host)
    return near(x,hx) and near(y,hy) and near(w,hw) and near(h,hh)
end

-- Modules/XPBar.lua, BuildParts / UpdateFlare. XP occupies the full inset
-- only in the single-section layout. Neither a split nor a double bar shares it.
local xpLayout = {FULL=xpID, LEFT=xpID.."-Left", RIGHT=xpID.."-Right"}
local function flareXP(mod, key, span)
    if not S.version("FlareUI","7.2.7") or not A.hasWeatherProfile(key,xpLayout[span or "FULL"]) then return end
    local f = S.watch(key,S.region(checked(FlareUI_XPBar)))
    if not mod or not visible(f) or checked(mod:GetFrame()) ~= f or parent(f) ~= UIParent or field(f,"fuiSample") then return end
    local left,right = child(key,f,"Left"),child(key,f,"Right")
    local edge,pip = child(key,f,"Border"),child(key,f,"Pip")
    if parent(left) ~= f or parent(right) ~= f or parent(edge) ~= f or not pip
        or not visible(left) or visible(right) or visible(pip) or field(field(left,"info"),"kind") ~= "xp"
        or not attached(left,f) or not attached(edge,f) or not border(key,edge,thin,8) then return end
    local x,y,w,h = rect(f,edge)
    local lx,ly,lw,lh = rect(left,edge)
    if near(w,568) and near(h,22) and near(lx,x) and near(ly,y) and near(lw,560) and near(lh,14)
        and coincides(f,edge) then return xpID, edge, edge, w, h end
end

-- Modules/ObjectiveTracker.lua, Build.Header / PlaceStrip. The header consists
-- of two unstretched end caps and a one-percent slice of the atlas between them.
local function flareTracker(ot,key)
    if not (A.hasWeatherProfile(key,trackerID) or A.hasWeatherProfile(key,trackerID.."-C60"))
        or not S.version("FlareUI","7.2.7") then return end
    local parts = checked(ot.Pad.Parts())
    local f = child(key,parts,"holder")
    local head = child(key,parts,"header")
    if f ~= checked(FlareUI_ObjectiveTracker) or parent(f) ~= UIParent or parent(head) ~= f
        or not visible(head) or not attached(head,f) then return end
    local x,y,w,h = rect(head,f)
    local fx,fy,fw,fh = rect(f,f)
    if not (near(fw,250) and near(w,234) and near(h,27) and near(x,fx) and near(y+h/2,fy+fh/2-3)) then return end
    local info = checked(C_Texture.GetAtlasInfo("ui-questtracker-primary-objective-header"))
    if not info or not (near(info.width,300) and near(info.height,40) and A.finite(info.leftTexCoord)
        and A.finite(info.rightTexCoord) and A.finite(info.topTexCoord) and A.finite(info.bottomTexCoord)) then return end
    local strip = field(head,"ftStrip")
    local l,m,r = child(key,strip,"L",true), child(key,strip,"M",true), child(key,strip,"R",true)
    local file = checked(info.file)
    local id
    if file == 5320671 or file == 5320674 then id = trackerID
    elseif file == 8268356 or file == 8268353 then id = trackerID.."-C60" end
    if not id or not A.hasWeatherProfile(key,id) or parent(l) ~= head or parent(m) ~= head or parent(r) ~= head or not attached(l,head) or not attached(r,head)
        or checked(m:GetNumPoints()) ~= 2 then return end
    local _,ml = m:GetPoint(1)
    local _,mr = m:GetPoint(2)
    if checked(ml) ~= l or checked(mr) ~= r then return end
    local cap = math.floor(info.width*.3+.5)
    local reach = math.max(0,(info.width-260)/2)
    local u,v = info.leftTexCoord,info.rightTexCoord
    local span = v-u
    local function slice(piece, u0, u1, left, right)
        if not S.cleanTexture(piece) or checked(piece:GetTexture()) ~= file or checked(piece:GetAtlas())
            or not S.uv(piece,u0,info.topTexCoord,u1,info.bottomTexCoord) then return end
        local px,py,pw,ph = rect(piece,head)
        return near(px-pw/2,left) and near(px+pw/2,right) and near(py,y+.5) and near(ph,info.height)
    end
    local left,right = x-w/2-reach+1, x+w/2+reach+5
    if slice(l,u,u+span*cap/info.width,left,left+cap)
        and slice(r,v-span*cap/info.width,v,right-cap,right)
        and slice(m,u+span*.495,u+span*.505,left+cap,right-cap) then
        return id,head,head,w,h
    end
end

-- Style.LayoutShell sets TOP between the actual corner radii. Its coordinate
-- system is the box's own; clipping, an angled end or a masked strip changes it.
local function shellTop(key, back)
    if not visible(back) then return end
    local sh = S.watch(key,S.region(checked(DaylightUI.Style.GetShell(back))))
    if parent(sh) ~= back or not visible(sh) or not attached(sh,back) or not coincides(sh,back)
        or field(sh,"cutEdge") or field(field(sh,"angled"),"left") or field(field(sh,"angled"),"right") then return end
    local radius = field(sh,"radius")
    local top = child(key,field(sh,"border"),"TOP",true)
    if not A.finite(radius) or radius < 0 or parent(top) ~= sh or not attached(top,sh) or not S.image(top,white,false) then return end
    local x,y,w,h = rect(sh,sh)
    local tx,ty,tw,th = rect(top,sh)
    if near(tx,x) and near(ty+th/2,y+h/2) and near(tw,w-2*radius) and th<h then return sh,top,tw,th end
end

local function dayTracker(t,key)
    if not S.version("DaylightUI","2.6.3") or not (A.hasWeatherProfile(key,ruleID) or A.hasWeatherProfile(key,boxID))
        or not field(t,"built") then return end
    local holder,view,box = child(key,t,"holder"),child(key,t,"view"),child(key,t,"box")
    if holder ~= checked(DaylightUIQuestTracker) or parent(holder) ~= UIParent or parent(view) ~= holder
        or parent(box) ~= holder or not visible(view) then return end
    local vx,vy,vw,vh = rect(view,holder)
    if visible(box) then
        if not A.hasWeatherProfile(key,boxID) or not attached(box,view) then return end
        local bx,by,bw,bh = rect(box,holder)
        if not (near(bx,vx) and near(by,vy+2) and near(bw,vw+16) and near(bh,vh+16)) then return end
        local sh,top,w,h = shellTop(key,box)
        if top then return boxID,sh,top,w,h end
    elseif A.hasWeatherProfile(key,ruleID) then
        local content = child(key,t,"content")
        local header = child(key,field(t,"frames"),"section:quests")
        local rule = child(key,header,"rule",true)
        if parent(content) ~= view or parent(header) ~= content or parent(rule) ~= header
            or not attached(header,content) or not attached(rule,header) or not S.image(rule,white,false) then return end
        local x,y,w,h = rect(rule,holder)
        local hx,hy,hw,hh = rect(header,holder)
        if near(w,hw) and near(w,vw) and near(x,hx) and near(x,vx) and near(h,2)
            and y+h/2 <= hy+hh/2 and y-h/2 >= hy-hh/2 and y+h/2 <= vy+vh/2 and y-h/2 >= vy-vh/2 then
            return ruleID,header,rule,w,h
        end
    end
end

local function barArt(key, family)
    return A.hasWeatherProfile(key,family.."Horizontal") or A.hasWeatherProfile(key,family.."Vertical")
end
local function orientation(w,h)
    if w>h then return "Horizontal" elseif h>w then return "Vertical" end
end
-- A whole strip needs one unbroken twelve-slot row or column. DaylightUI
-- scales each 45-unit button to 70%; FlareUI's unscaled variant uses 100%.
-- Both put two holder units between buttons. The palette anchors once.
local function grid(key,holder,list,family,scale,readBacking,skin)
    local x,y,w,h = rect(holder,holder)
    local dir = orientation(w,h)
    if not dir then return end
    local horizontal = dir=="Horizontal"
    local id = family..dir
    local size = 45*scale
    if not A.hasWeatherProfile(key,id) or not list or #list~=12 or not near(horizontal and h or w,size)
        or not near(horizontal and w or h,12*size+22) then return end
    local holderScale = checked(holder:GetEffectiveScale())
    local previous,direction
    for i=1,12 do
        local btn = child(key,list,i)
        local edge = readBacking(key,btn,holder,skin)
        if not edge or not near(edge:GetEffectiveScale(),holderScale*scale) then return end
        local ex,ey,ew,eh = rect(edge,edge)
        if not near(ew,45) or not near(eh,45) or not near(horizontal and ey*scale or ex*scale,horizontal and y or x) then return end
        local pos = horizontal and ex*scale-x or ey*scale-y
        if i==1 then
            if not near(math.abs(pos),5.5*(size+2)) then return end
            direction = pos<0 and 1 or -1
        elseif not near(pos,previous+(size+2)*direction) then return end
        previous = pos
    end
    return id,holder,holder,w,h
end

local function squareShell(key,back)
    local sh,top,_,th = shellTop(key,back)
    if not top or not near(field(sh,"radius"),0) then return end
    local x,y,w,h = rect(sh,sh)
    local borders = field(sh,"border")
    local function side(name, sign)
        local edge = child(key,borders,name,true)
        if parent(edge) ~= sh or not attached(edge,sh) or not S.image(edge,white,false) then return end
        local ex,ey,ew,eh = rect(edge,sh)
        return near(ex,x+sign*(w-th)/2) and near(ey,y) and near(ew,th) and near(eh,h)
    end
    if side("LEFT",-1) and side("RIGHT",1) then return sh end
end

local function dayBacking(key,btn,holder,skin)
    if parent(btn) ~= holder or not attached(btn,holder) or not visible(btn) then return end
    local parts = checked(skin.GetParts(btn))
    if not parts or field(parts,"shape") or field(field(parts,"L"),"borderStyle")=="none" then return end
    local sh = squareShell(key,btn)
    if sh == field(parts,"back") then return sh end
end

local moverChanges = {"Unlock","Lock"}
local function dayAction(ns,key)
    local bars = field(ns,"Bars")
    if not S.version("DaylightUI","2.6.3") or not (barArt(key,dayBar) or barArt(key,daySquare)) or not field(bars,"built")
        or A.specialActionMode() then return end
    local movers = field(DaylightUI,"Movers")
    methodSignals(key,movers,moverChanges)
    if field(movers,"unlocked") then return end
    local def = action[key]
    local holder = child(key,field(bars,"holders"),def.dayKey)
    local back = child(key,field(bars,"backs"),def.dayKey)
    if holder ~= checked(_G[def.dayFrame]) or parent(holder) ~= UIParent or not visible(holder) then return end
    if not visible(back) then
        local skin = field(ns,"Skin")
        -- A hidden backing may belong to a larger merged group. In that case
        -- the group's owner supplies its entire panel.
        if barArt(key,daySquare) and field(skin,"LookFor") and field(checked(skin.LookFor(def.dayKey)),"back")==false then
            return grid(key,holder,field(field(bars,"buttons"),def.dayKey),daySquare,.7,dayBacking,skin)
        end
        return
    end
    if parent(back) ~= holder or not attached(back,holder) then return end
    local x,y,w,h = rect(back,holder)
    local hx,hy,hw,hh = rect(holder,holder)
    local dir = orientation(w,h)
    -- Bars.PaintBack merges neighbouring panels. Only the single-holder
    -- four-unit padding belongs to this layout.
    if not dir or not A.hasWeatherProfile(key,dayBar..dir)
        or not near(x,hx) or not near(y,hy) or not near(w,hw+8) or not near(h,hh+8) then return end
    local sh = squareShell(key,back)
    if sh and sh == field(back,"shell") then return dayBar..dir,sh,sh,w,h end
end

-- Modules/ActionBars.lua attaches a Frames backdrop to the icon in each
-- button's own scale. The Blizzard spacer remains its parent.
local function flareBacking(key,btn,bar)
    local container = child(key,btn,"container")
    local edge = child(key,btn,"FlareUI_Border")
    local icon = child(key,btn,field(btn,"icon") and "icon" or "Icon")
    if parent(container) == bar and parent(btn) == container and field(btn,"FlareUI_Bordered")
        and parent(icon) == btn and visible(icon) and parent(edge) == btn and attached(edge,icon)
        and border(key,edge,frames,16) and coincides(edge,icon) then return edge end
end
local function flareAction(bar,key)
    if not S.version("FlareUI","7.2.7") or not barArt(key,flareBar) or A.specialActionMode()
        or not visible(bar) or parent(bar) ~= UIParent or not field(bar,"isNormalBar")
        or field(bar,"numButtonsShowable") ~= 12 or field(bar,"numRows") ~= 1 or field(bar,"buttonPadding") ~= 2
        or visible(child(key,bar,"BorderArt")) or visible(child(key,bar,"Selection")) then return end
    local _,_,w,h = rect(bar,bar)
    local list = field(bar,"actionButtons")
    if field(bar,"isHorizontal") == (w>h) and field(list,1) == checked(_G[action[key].first]) then
        return grid(key,bar,list,flareBar,1,flareBacking)
    end
end

local flareUpdates, dayUpdates = {"Init","Refresh"}, {"Build","Refresh"}
local barUpdates, trackerUpdates = {"Build","PaintBacks"}, {"Build","Apply","Follow","Render"}
local function flareOwner(key, ui)
    if key == "xp" then
        local mod = field(ui,"XPBar")
        methodSignals(key,mod,flareUpdates)
        if field(mod,"initialized") or checked(FlareUI_XPBar) then return flareXP,mod end
    elseif key == "tracker" then
        local ot = field(ui,"ObjectiveTracker")
        methodSignals(key,ot,flareUpdates)
        local f = S.watch(key,S.region(checked(FlareUI_ObjectiveTracker)))
        if field(ot,"WantedInMode") and not checked(ot.WantedInMode()) and not visible(f)
            and visible(S.region(checked(ObjectiveTrackerFrame))) then return end
        if f or field(ot,"initialized") then return flareTracker,ot end
    elseif action[key] then
        local mod = field(ui,"ActionBars")
        methodSignals(key,mod,flareUpdates)
        local db = field(field(field(ui,"db"),"profile"),"actionbars")
        if field(db,"enabled") or field(mod,"RangeHooked") or field(mod,"CooldownHooked")
            or field(S.region(checked(_G[action[key].first])),"FlareUI_ButtonHooked") then
            return flareAction, S.watch(key,S.region(checked(_G[A.actionBarNames[key]])))
        end
    end
end

local function dayOwner(key, ui)
    if key == "xp" then return end
    local mod = checked(ui:GetModule(key=="tracker" and "Quests" or "ActionBars"))
    local ns = field(mod,"ns")
    methodSignals(key,ns,dayUpdates)
    if key == "tracker" then
        local t = field(ns,"Tracker")
        methodSignals(key,t,trackerUpdates)
        if field(ui,"questsOwnTracker") then return dayTracker, field(mod,"enabled") and t or nil end
    else
        local bars = field(ns,"Bars")
        methodSignals(key,bars,barUpdates)
        if field(bars,"built") or checked(_G[action[key].dayFrame]) then return dayAction, field(mod,"enabled") and ns or nil end
    end
end

A.skinSurfaceOwners = {keys=keys, flare=flareOwner, day=dayOwner}
