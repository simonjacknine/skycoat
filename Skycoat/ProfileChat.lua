local _, A = ...
local readable, available = A.readableProfileValue, A.availableWeatherRegion
local dockedID, undockedID = "Blizzard-Chat-Docked", "Blizzard-Chat-Undocked"
local ownerChanges = {"SetParent","SetScale","SetClipsChildren","SetFrameLevel","SetFrameStrata"}
local placement = {"SetPoint","SetAllPoints","ClearAllPoints","SetParent","SetScale"}
local artChanges = {"SetTexture","SetAtlas","SetColorTexture","SetRotation","SetTexCoord",
    "SetVertTile","AddMaskTexture","RemoveMaskTexture"}
local opacity = {"SetAlpha","SetVertexColor"}
local focusScripts = {"OnEditFocusGained","OnEditFocusLost"}
local backgroundFile = "Interface\\ChatFrame\\ChatFrameBackground"
local cornerFile = "Interface\\ChatFrame\\UI-ChatFrame-BorderCorner"
local railFile = "Interface\\ChatFrame\\UI-ChatFrame-BorderLeft"
local topFile = "Interface\\ChatFrame\\UI-ChatFrame-BorderTop"
-- Forever UI Studio, ChatFrame1 native, build 71346. File paths are
-- nullable even when the stock border has a readable FileDataID.
local measuredFiles = {[backgroundFile]=130937, [cornerFile]=374189, [railFile]=374190, [topFile]=374191}

local function stockFile(texture, path, allowEmpty)
    if texture:GetObjectType() ~= "Texture" then return false end
    local atlas=texture:GetAtlas()
    if not readable(atlas) or atlas and atlas~="" then return false end
    -- Match the source used by Forever UI Studio's native capture. Some
    -- file-backed regions only return a numeric ID through GetTexture.
    local file = texture.GetTextureFileID and texture:GetTextureFileID()
    if not readable(file) then return false end
    if (file==nil or file==0) and texture.GetTexture then
        file=texture:GetTexture()
        if not readable(file) then return false end
    end
    if A.finite(file) and file>0 then
        if file == measuredFiles[path] then return true end
        local id = GetFileIDFromPath and GetFileIDFromPath(path..".blp")
        return A.finite(id) and file == id
    end
    local actual = texture.GetTextureFilePath and texture:GetTextureFilePath() or file
    if allowEmpty and readable(actual) and (actual==nil or actual=="" or actual==0) then return true end
    return readable(actual) and type(actual)=="string"
        and actual:lower():gsub("/", "\\"):gsub("%.blp$", "")==path:lower()
end

local function tinted(region)
    if region.GetVertexColor then
        local _,_,_,vertex = region:GetVertexColor()
        return A.finite(vertex) and vertex > .002
    end
    return true
end

local function painted(region)
    local alpha = region:GetAlpha()
    return A.finite(alpha) and alpha > .002 and tinted(region)
end

local function fadedBorder(region)
    if not available(region) then return false end
    local shown,alpha=region:IsVisible(),region:GetAlpha()
    return readable(shown) and shown and A.finite(alpha) and alpha<=.002 and tinted(region)
end

local function railVisible(owner,rail,profile)
    if profile.chatFrame then
        local dock=GENERAL_CHAT_DOCK
        return rawequal(owner,rail) and not owner.minimized
            and (not profile.docked or available(dock) and rawequal(dock.selected,owner))
    end
    if A.edgeVisible(rail) then return painted(rail) end
    -- Never revive a removed border, a hidden tab or a recolored skin.
    return profile.chatExterior and rawequal(rail:GetParent(),owner) and
        fadedBorder(rail) and fadedBorder(owner.Background)
end

local function near(a,b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .02
end

-- Forever's FloatingChatFrame_UpdateBackgroundAnchors reserves eight units
-- because MinimalScrollBar sometimes has no evaluated rectangle. Only use
-- that reservation for FCF_UpdateScrollbarAnchors' stock placement. Reserve
-- the whole column so neither the rail nor the top edge can cover the control.
local function controlBox(owner,control,anchor,pad)
    local box=A.edgeBox(control,anchor,pad)
    if box or not rawequal(control,owner.ScrollBar) then return box end
    local x,y,w,h=control:GetRect()
    if not (readable(x) and readable(y) and readable(w) and readable(h)) or w~=nil
        or y~=nil and not A.finite(y) or h~=nil and (not A.finite(h) or h<0) then return end
    if not rawequal(control:GetParent(),owner) or not near(control:GetEffectiveScale(),owner:GetEffectiveScale())
        or control:GetNumPoints()~=2 then return end
    local point,parent,relative,dx,dy=control:GetPoint(1)
    if not (readable(point) and readable(parent) and readable(relative) and point=="TOPLEFT"
        and rawequal(parent,owner) and relative=="TOPRIGHT" and near(dx,0) and near(dy,0)) then return end
    point,parent,relative,dx,dy=control:GetPoint(2)
    if not (readable(point) and readable(parent) and readable(relative) and near(dx,0)) then return end
    if not (point=="BOTTOMLEFT" and rawequal(parent,owner) and relative=="BOTTOMRIGHT" and near(dy,0)
        or point=="BOTTOMLEFT" and rawequal(parent,owner.ScrollToBottomButton) and relative=="TOPLEFT" and near(dy,2)
        or point=="BOTTOM" and rawequal(parent,owner.ResizeButton) and relative=="TOP" and near(dy,0)) then return end
    local width=control:GetWidth(true)
    if not readable(width) or width~=nil and (not A.finite(width) or width<0) then return end
    local left,_,size=owner:GetRect()
    local center=anchor:GetCenter()
    if not (A.finite(left) and A.finite(size) and A.finite(center)) or x~=nil and not near(x,left+size) then return end
    local edge=left+size-center
    return {left=edge-pad,right=edge+math.max(8,width or 0)+pad,bottom=-math.huge,top=math.huge}
end

-- Matching bounds alone cannot tell whether the rail will follow a drag.
local function attached(region, count, first, second)
    if region:GetNumPoints() ~= count then return false end
    for i=1,count do
        local _,relative = region:GetPoint(i)
        if not readable(relative) or not relative or
            not (rawequal(relative,first) or rawequal(relative,second)) then return false end
    end
    return true
end

-- FloatingBorderedFrame mirrors the vertically tiled left rail on the right.
-- Its corners are 8 units square with a 4-unit outset from Background.
local function railSize(owner, background, rail, top, bottom, filterHeight)
    if not rawequal(background:GetParent(), owner) or not rawequal(rail:GetParent(), owner)
        or not rawequal(top:GetParent(),owner) or not rawequal(bottom:GetParent(),owner)
        or not attached(background,4,owner) or not attached(top,1,background) or not attached(bottom,1,background)
        or not attached(rail,2,top,bottom) or not stockFile(top,cornerFile) or not stockFile(bottom,cornerFile)
        or not stockFile(background, backgroundFile) or not stockFile(rail, railFile)
        or rail:GetNumMaskTextures() ~= 0 or not near(rail:GetRotation(), 0)
        or rail:GetVertTile() ~= true then return end
    local a,b,c,d,e,f,g,h = rail:GetTexCoord()
    if not (near(a,1) and near(b,0) and near(c,1) and near(d,1)
        and near(e,0) and near(f,0) and near(g,0) and near(h,1)) then return end
    local scale = owner:GetEffectiveScale()
    if not (A.finite(scale) and scale > 0 and near(rail:GetEffectiveScale(), scale)
        and near(background:GetEffectiveScale(), scale)) then return end
    local x,y,w,height = owner:GetRect()
    local bx,by,bw,bh = background:GetRect()
    local rx,ry,rw,rh = rail:GetRect()
    if not (A.finite(x) and A.finite(y) and A.finite(w) and w > 0 and A.finite(height) and height > 0
        and near(bx,x-2) and near(by,y-6) and near(bw,w+17) and near(bh,height+9+filterHeight)
        and near(rx,bx+bw-12) and near(ry,by+4) and near(rw,16) and near(rh,bh-8) and rh > 0) then return end
    return rw,rh
end

-- ProfilePlayback positions each layer in the anchor's local coordinate space.
-- Check the entire painted rectangle once, including at the user's actual
-- height. This also protects hyperlinks and the caret without reading text.
local fractions = { TOPLEFT={0,1}, TOP={.5,1}, TOPRIGHT={1,1}, LEFT={0,.5}, CENTER={.5,.5},
    RIGHT={1,.5}, BOTTOMLEFT={0,0}, BOTTOM={.5,0}, BOTTOMRIGHT={1,0} }
local function fits(key,profile,w,h,guards,dx,dy)
    if not readable(profile) or type(profile) ~= "table" or not A.finite(profile.width) or profile.width <= 0
        or not A.finite(profile.height) or profile.height <= 0 then return false end
    local variant=A.profileVariant(profile,key)
    if variant==nil then return false end
    local sx, sy = w/profile.width, h/profile.height
    local blocked
    local function free(left,right,bottom,top)
        if left < -w/2 or right > w/2 or bottom < -h/2 or top > h/2 then return false end
        if dx then left,right,bottom,top=left+dx,right+dx,bottom+dy,top+dy end
        for _,box in ipairs(guards) do
            if left < box.right and right > box.left and bottom < box.top and top > box.bottom then return false end
        end
        return true
    end
    local function fitsLayer(layer)
        if not readable(layer) or type(layer) ~= "table" or not readable(layer.point)
            or not readable(layer.relativePoint) then return false end
        local point, relative = fractions[layer.point], fractions[layer.relativePoint]
        if not point or not relative or not A.finite(layer.x) or not A.finite(layer.y)
            or not A.finite(layer.width) or layer.width <= 0 or not A.finite(layer.height) or layer.height <= 0 then return false end
        local lw,lh = layer.width*sx, layer.height*sy
        local left = (relative[1]-.5)*w + layer.x*sx - point[1]*lw
        local bottom = (relative[2]-.5)*h + layer.y*sy - point[2]*lh
        local right,top = left+lw, bottom+lh
        if not free(left,right,bottom,top) then return false end
        local fall=layer.fall
        if not readable(fall) then return false end
        if not fall then fall=A.profileFracture(layer) end
        if not fall then return true end
        if type(fall)~="table" or not A.finite(fall.x) or not A.finite(fall.y) then return false end
        local dx,dy=fall.x*sx,fall.y*sy
        left,right=left+math.min(0,dx),right+math.max(0,dx)
        bottom,top=bottom+math.min(0,dy),top+math.max(0,dy)
        if readable(fall.flipbook) and fall.flipbook == nil and free(left,right,bottom,top) then return true end
        if layer.fall then return false end
        blocked=blocked or {}
        blocked[layer]=true
        return true
    end
    if profile.layers then
        for _,layer in ipairs(profile.layers) do if not fitsLayer(layer) then return false end end
    end
    if variant>0 then
        for _,layer in ipairs(profile.variants[variant]) do if not fitsLayer(layer) then return false end end
    end
    return true,blocked
end

A.chatLayoutStatus={}
local function register(id,key)
    A.profileAnchorChecks[key]=railVisible
    local name = "ChatFrame"..id
    local current = {}
    local focusHooks = setmetatable({}, {__mode="k"})
    local function changed(region)
        if current[region] ~= nil and A.builtinWeatherTargetActive(key) then A.weatherProfileChanged(key) end
    end
    local function faded(region)
        if current[region] == nil or not A.builtinWeatherTargetActive(key) then return end
        if rawequal(region,_G[name]) then A.profileRenderer:syncBarAlpha(key,region) end
        local ok, visible = pcall(painted,region)
        visible = ok and visible
        if current[region] ~= visible then
            current[region] = visible
            changed(region)
        end
    end
    local function watch(region,methods)
        if not available(region) then return false end
        current[region] = true
        A.watchWeatherRegion(key,region,changed)
        A.watchWeatherMethods(key,region,methods or placement,changed)
        return true
    end
    local function watchFocus(edit)
        if not focusHooks[edit] and edit.HookScript then
            for _,script in ipairs(focusScripts) do edit:HookScript(script,changed) end
            focusHooks[edit] = true
        end
    end
    local function stockRail(owner)
        local background,rail = owner.Background, _G[name.."RightTexture"]
        if not watch(background) or not rawequal(background,_G[name.."Background"]) or not watch(rail) then return end
        local top,bottom = _G[name.."TopRightTexture"],_G[name.."BottomRightTexture"]
        if not watch(top) or not watch(bottom) then return end
        A.watchWeatherMethods(key,top,artChanges,changed)
        A.watchWeatherMethods(key,bottom,artChanges,changed)
        A.watchWeatherMethods(key,rail,artChanges,changed)
        A.watchWeatherMethods(key,background,artChanges,changed)
        current[rail] = painted(rail)
        A.watchWeatherMethods(key,rail,opacity,faded)
        current[background] = painted(background)
        A.watchWeatherMethods(key,background,opacity,faded)
        local filters = owner.CombatLogQuickButtonFrame
        if not readable(filters) or filters and (id ~= 2 or not watch(filters)) then return end
        local filterHeight = filters and filters:GetHeight() or 0
        if not A.finite(filterHeight) or filterHeight < 0 then return end
        local w,h = railSize(owner,background,rail,top,bottom,filterHeight)
        if not w then return end
        return rail,w,h,filters
    end
    local function side(owner,edit,dock,layout,layouts,primary)
        if not primary and owner.DoesClipChildren then
            local clipped=owner:DoesClipChildren()
            if not readable(clipped) then return end
            if clipped and layouts[layout.."-Exterior"] then layout=layout.."-Exterior" end
        end
        local profile = layouts[layout]
        if not profile then return end
        local rail,w,h,filters,dx,dy
        if primary then
            -- Studio: the right rail starts three units past the message
            -- area and one unit below its top. Use the actual frame as
            -- the guide even when the decorative regions are faded out.
            if not profile.chatExterior or not owner.ScrollBar then return end
            rail,w,h=owner,16,owner:GetHeight()+1
            dx,dy=owner:GetWidth()/2+11,-1.5
        else
            rail,w,h,filters=stockRail(owner)
            if not rail then return end
        end
        local guards = {}
        local function guard(region,padding)
            if primary and readable(region) and region==nil then return true end
            if not watch(region) then return false end
            local visible = region:IsVisible()
            if not readable(visible) then return false end
            if visible then
                local box = controlBox(owner,region,rail,padding)
                if not box then return false end
                guards[#guards+1] = box
            end
            return true
        end
        if dock then
            local overflow = dock.overflowButton
            if not guard(dock,2) or not guard(overflow,1) or overflow and (not readable(overflow.list)
                or overflow.list and not guard(overflow.list,1)) then return end
        end
        if not guard(_G[name.."Tab"],2) or filters and not guard(filters,1)
            or not guard(owner.ScrollBar,1) or not guard(owner.ResizeButton,1)
            or not guard(owner.ScrollToBottomButton,1) or not guard(owner.buttonFrame,2)
            or not guard(edit,1) then return end
        local fitsRail,blocked=fits(key,profile,w,h,guards,dx,dy)
        if fitsRail then return layout,owner,rail,w,h,blocked end
    end
    -- The stock TopTexture starts at (+2,+7) from the message frame's
    -- TOPLEFT and is 16 units high. The contact line is four units below
    -- its top. The combat log's filter row also raises this edge.
    local fitted
    local function header(owner,profile,primary)
        A.chatLayoutStatus[key]="upper palette unavailable"
        if not profile or not profile.chatHeader then return end
        A.chatLayoutStatus[key]="upper texture unavailable"
        local art=_G[name.."TopTexture"]
        local x,y,w,h=owner:GetRect()
        if not (A.finite(x) and A.finite(y) and A.finite(w) and w>0 and A.finite(h) and h>0
            and readable(owner.ScrollBar) and readable(art)) then return end
        local filters=owner.CombatLogQuickButtonFrame
        if not readable(filters) or filters and (id~=2 or not watch(filters)) then return end
        local offset=filters and filters:GetHeight() or 0
        if not A.finite(offset) or offset<0 then return end
        local extension=owner.ScrollBar and 9 or 1
        local sw,sh=w+extension,profile.height
        if art or not primary then
            if not watch(art) or not rawequal(art:GetParent(),owner) then return end
            A.watchWeatherMethods(key,art,artChanges,changed)
            local shown=art:IsVisible()
            if not readable(shown) then return end
            if shown then
                local faded=primary and fadedBorder(art)
                if not stockFile(art,topFile,faded) then return end
                A.chatLayoutStatus[key]="upper texture bounds"
                local sx,sy,width,height=art:GetRect()
                local empty=faded and readable(sx) and readable(sy) and readable(width) and readable(height)
                    and sx==nil and sy==nil and width==nil and height==nil
                if not empty and not (near(owner:GetEffectiveScale(),art:GetEffectiveScale())
                    and near(sx,x+2) and near(sy,y+h+offset-9) and near(width,sw) and near(height,16)) then return end
            elseif not primary then return end
        end
        -- The header is below the tabs in draw order. Only controls in
        -- the paint band itself need to shorten or block the strip.
        local guards={}
        local left,right=4,16
        local dx,dy=2+extension/2,h/2+offset+sh/2
        for _,field in ipairs({"ResizeButton","ScrollToBottomButton","ScrollBar","buttonFrame","editBox"}) do
            local control=owner[field]
            if not readable(control) or control~=nil and not watch(control) then
                A.chatLayoutStatus[key]=field.." unavailable"
                return
            end
            local visible=control~=nil and control:IsVisible()
            if not readable(visible) then return end
            if visible then
                local box=controlBox(owner,control,owner,1)
                if not box then
                    A.chatLayoutStatus[key]=field.." bounds unavailable"
                    return
                end
                box.left,box.right=box.left-dx,box.right-dx
                box.bottom,box.top=box.bottom-dy,box.top-dy
                guards[#guards+1]=box
                if box.bottom<sh/2 and box.top>-sh/2 then
                    if box.left>sw/2-36 then right=math.max(right,sw/2-box.left+1)
                    elseif box.right<36-sw/2 then left=math.max(left,sw/2+box.right+1) end
                end
            end
        end
        A.chatLayoutStatus[key]="upper edge obstructed"
        if sw-left-right<32 then return end
        if not fitted or fitted.base~=profile or fitted.width~=sw or fitted.offset~=offset
            or fitted.left~=left or fitted.right~=right then
            local rows={}
            for i,source in ipairs(profile.layers) do
                local row={}
                for k,v in pairs(source) do row[k]=v end
                row.x,row.width=left,sw-left-right
                rows[i]=row
            end
            fitted={base=profile,width=sw,height=sh,left=left,right=right,offset=offset,layers=rows,
                interior=offset==0 and profile.immersive}
        end
        if fits(key,fitted,sw,sh,guards) then return fitted end
    end

    -- One detached panel for both edges. Keep the vertical positions in
    -- UI units when chat is resized, scaling only the side rail.
    local panel
    local function bindEdges(owner,dock,layout,base,trim,rh)
        if not base and not trim then return end
        local w,h=owner:GetWidth(),owner:GetHeight()
        if not (A.finite(w) and w>0 and A.finite(h) and h>0) then return end
        if not panel or panel.base~=base or panel.trim~=trim or panel.docked~=(dock~=nil)
            or panel.width~=w or panel.height~=h or panel.rh~=rh then
            local rows={}
            local function append(source,edge,x,y,scale)
                for _,layer in ipairs(source.layers) do
                    local row={}
                    for k,v in pairs(layer) do row[k]=v end
                    row.relativePoint=edge
                    row.x,row.y=x+layer.x,y+layer.y*scale
                    row.height=layer.height*scale
                    rows[#rows+1]=row
                end
            end
            if base then append(base,"TOPLEFT",2,base.height+base.offset,1) end
            if trim then append(trim,"TOPRIGHT",3,rh-h-2,rh/trim.height) end
            panel={width=w,height=h,base=base,trim=trim,rh=rh,layers=rows,docked=dock~=nil,
                chatFrame=true,chatHeader=base~=nil,chatExterior=true,detached=true}
            -- The interior follows the validated sill, behind native text and
            -- tabs. Do not span the combat log filters or a shortened window.
            if base and base.interior and h>=64 then
                local interior={}
                for i,layer in ipairs(base.interior) do
                    local row={}
                    for k,v in pairs(layer) do row[k]=v end
                    row.x,row.width=2+base.left,base.width-base.left-base.right
                    row.y=3+layer.y
                    interior[i]=row
                end
                panel.immersive=interior
            end
        end
        local suffix=base and (trim and "-Top-Right" or "-Top") or "-Right"
        return layout..suffix.."-Frame",owner,owner,w,h,nil,panel
    end
    local function resolve(_,layouts)
        for region in pairs(current) do current[region] = nil end
        A.chatLayoutStatus[key]="window hidden or unavailable"
        local owner = _G[name]
        if not watch(owner,ownerChanges) then return end
        current[owner] = painted(owner)
        A.watchWeatherMethods(key,owner,opacity,faded)
        if not A.edgeVisible(owner) then return end
        -- FCF_SetFullScreenFrame can move the chat and its editor to a
        -- different parent. For ChatFrame1 the dock itself identifies its
        -- primary window, independently of GetID and the current host.
        A.chatLayoutStatus[key]="window identity"
        local primary=id==1 and available(GENERAL_CHAT_DOCK) and rawequal(GENERAL_CHAT_DOCK.primary,owner)
        if not primary and (owner:GetObjectType()~="ScrollingMessageFrame" or owner:GetID()~=id
            or not readable(owner.isDocked)) then return end
        A.chatLayoutStatus[key]="window parent unavailable"
        local host=owner:GetParent()
        if not available(host) or not primary and not rawequal(host,UIParent) then return end
        A.chatLayoutStatus[key]="window minimized"
        if not readable(owner.minimized) or owner.minimized then return end
        A.chatLayoutStatus[key]="inactive dock tab"
        local dock = primary and GENERAL_CHAT_DOCK or owner.dock
        if not readable(dock) then return end
        local layout = undockedID
        if primary or owner.isDocked then
            if not available(dock) or not rawequal(dock,GENERAL_CHAT_DOCK)
                or not readable(dock.selected) or not rawequal(dock.selected,owner) then return end
            layout = dockedID
        elseif dock then return end
        A.chatLayoutStatus[key]="input unavailable"
        local edit=owner.editBox or primary and _G[name.."EditBox"]
        if not watch(edit) or not rawequal(edit,_G[name.."EditBox"]) or edit:GetObjectType()~="EditBox"
            or not readable(edit.chatFrame) then return end
        -- ChatFrameEditBoxMixin reparents the input to UIParent during
        -- OnLoad. The named edit box and the owner's parentKey must agree.
        local editHost=edit:GetParent()
        if not rawequal(edit.chatFrame,owner) then
            if not (rawequal(editHost,UIParent) or primary and rawequal(editHost,host)) then return end
            if not (rawequal(edit.chatFrame,UIParent) or primary and (edit.chatFrame==nil
                or rawequal(edit.chatFrame,host))) then return end
        end
        watchFocus(edit)
        local shown=edit:IsVisible()
        if not readable(shown) then return end
        if shown then
            local focus=edit:HasFocus()
            if not readable(focus) then return end
            if focus then layout=layout.."-Typing" end
        end
        A.chatLayoutStatus[key]="no free stock edge"
        local ok,idSide,_,rail,rw,rh,blocked=pcall(side,owner,edit,dock,layout,layouts,primary)
        local safe,base=pcall(header,owner,layouts[layout.."-Top"],primary)
        if not safe then base=nil end
        if primary or base then
            local trim=ok and idSide and not blocked and layouts[idSide]
            if trim and not primary then
                local visible,painted=pcall(railVisible,owner,rail,trim)
                if not trim.chatExterior or not visible or not painted then trim=nil end
            end
            return bindEdges(owner,dock,layout,base,trim,rh)
        end
        if ok and idSide then
            A.chatLayoutStatus[key]="right edge inactive"
            return idSide,owner,rail,rw,rh,blocked
        end
    end
    A.registerBuiltinWeatherTarget(key, resolve)
end

for id,key in ipairs(A.chatWindowKeys) do register(id,key) end
