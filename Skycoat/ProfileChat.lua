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
local sillFile = "Interface\\ChatFrame\\UI-ChatFrame-BorderTop"
-- Forever UI Studio, ChatFrame1 native, build 71346. File paths are
-- nullable even when the stock border has a readable FileDataID.
local measuredFiles = {[backgroundFile]=130937, [cornerFile]=374189, [railFile]=374190, [sillFile]=374191}

local function stockFile(texture, path)
    if texture:GetObjectType() ~= "Texture" or texture:GetAtlas() then return false end
    local actual = texture.GetTextureFilePath and texture:GetTextureFilePath()
    if not readable(actual) then return false end
    if type(actual) == "string" and actual ~= "" and not tonumber(actual) then
        return actual:lower():gsub("/", "\\"):gsub("%.blp$", "") == path:lower()
    end
    if texture.GetTextureFileID then
        local file = texture:GetTextureFileID()
        if not A.finite(file) or file <= 0 then return false end
        if file == measuredFiles[path] then return true end
        local id = GetFileIDFromPath and GetFileIDFromPath(path..".blp")
        return A.finite(id) and file == id
    end
    return false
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
    if profile.chatSill then
        return available(rail) and rawequal(rail:GetParent(),owner) and rail:IsVisible()
    end
    if A.edgeVisible(rail) then return painted(rail) end
    -- Never revive a removed border, a hidden tab or a recolored skin.
    return profile.chatExterior and rawequal(rail:GetParent(),owner) and
        fadedBorder(rail) and fadedBorder(owner.Background)
end

local function near(a,b)
    return A.finite(a) and A.finite(b) and math.abs(a-b) < .02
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
local function fits(key,profile,w,h,guards)
    if not readable(profile) or type(profile) ~= "table" or not A.finite(profile.width) or profile.width <= 0
        or not A.finite(profile.height) or profile.height <= 0 then return false end
    local variant=A.profileVariant(profile,key)
    if variant==nil then return false end
    local sx, sy = w/profile.width, h/profile.height
    local blocked
    local function free(left,right,bottom,top)
        if left < -w/2 or right > w/2 or bottom < -h/2 or top > h/2 then return false end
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
    local function side(owner,edit,dock,layout,layouts)
        if owner.DoesClipChildren then
            local clipped=owner:DoesClipChildren()
            if not readable(clipped) then return end
            if clipped and layouts[layout.."-Exterior"] then layout=layout.."-Exterior" end
        end
        local profile = layouts[layout]
        if not profile then return end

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

        local guards = {}
        local function guard(region,padding)
            if not watch(region) then return false end
            local visible = region:IsVisible()
            if not readable(visible) then return false end
            if visible then
                local box = A.edgeBox(region,rail,padding)
                if not box then return false end
                guards[#guards+1] = box
            end
            return true
        end
        if dock then
            local overflow = dock.overflowButton
            if not guard(dock,2) or not guard(overflow,1) or not readable(overflow.list)
                or overflow.list and not guard(overflow.list,1) then return end
        end
        if not guard(_G[name.."Tab"],2) or filters and not guard(filters,1)
            or not guard(owner.ScrollBar,1) or not guard(owner.ResizeButton,1)
            or not guard(owner.ScrollToBottomButton,1) or not guard(owner.buttonFrame,2)
            or not guard(edit,1) then return end
        local fitsRail,blocked=fits(key,profile,w,h,guards)
        if fitsRail then return layout,owner,rail,w,h,blocked end
    end
    -- The horizontal trim is independently measured. Neither a tiled
    -- side's UVs nor a faded scrollbar decides whether the sill can draw.
    local fitted
    local function bottom(owner,profile)
        if not profile or not profile.chatSill then return end
        local sill=_G[name.."BottomTexture"]
        if not watch(sill) or not rawequal(sill:GetParent(),owner) then return end
        A.watchWeatherMethods(key,sill,artChanges,changed)
        if not sill:IsVisible() or not stockFile(sill,sillFile) then return end
        local x,y,w,h=owner:GetRect()
        local sx,sy,sw,sh=sill:GetRect()
        if not (A.finite(x) and A.finite(y) and A.finite(w) and w>0 and A.finite(h) and h>0
            and near(owner:GetEffectiveScale(),sill:GetEffectiveScale()) and near(sx,x+2)
            and near(sy,y-10) and near(sw,w+9) and near(sh,16)) then return end
        local guards={}
        local left,right=4,16
        for _,field in ipairs({"ResizeButton","ScrollToBottomButton","ScrollBar","buttonFrame"}) do
            local control=owner[field]
            -- A missing optional control occupies no space. An existing
            -- control with restricted bounds must still block the edge.
            if not readable(control) or control~=nil and not watch(control) then return end
            local visible=control~=nil and control:IsVisible()
            if not readable(visible) then return end
            if visible then
                local box=A.edgeBox(control,sill,1)
                if not box then return end
                guards[#guards+1]=box
                -- Keep clearances in UI units even on narrow chat windows.
                -- A control across the middle is still a hard obstruction.
                if box.bottom<2 and box.top>-8 then
                    if box.left>sw/2-36 then right=math.max(right,sw/2-box.left+1)
                    elseif box.right<36-sw/2 then left=math.max(left,sw/2+box.right+1) end
                end
            end
        end
        if sw-left-right<32 then return end
        if not fitted or fitted.base~=profile or fitted.width~=sw or fitted.height~=sh
            or fitted.left~=left or fitted.right~=right then
            local rows={}
            for i,source in ipairs(profile.layers) do
                local row={}
                for k,v in pairs(source) do row[k]=v end
                row.x,row.width=left,sw-left-right
                rows[i]=row
            end
            fitted={base=profile,width=sw,height=sh,left=left,right=right,
                layers=rows,chatSill=true,chatExterior=true,detached=true}
        end
        if fits(key,fitted,sw,sh,guards) then return sill,sw,sh,fitted end
    end
    local combined
    local function resolve(_,layouts)
        for region in pairs(current) do current[region] = nil end
        A.chatLayoutStatus[key]="window hidden or unavailable"
        local owner = _G[name]
        if not watch(owner,ownerChanges) then return end
        current[owner] = painted(owner)
        A.watchWeatherMethods(key,owner,opacity,faded)
        if not A.edgeVisible(owner) or owner:GetObjectType() ~= "ScrollingMessageFrame"
            or owner:GetID() ~= id or not rawequal(owner:GetParent(),UIParent)
            or not readable(owner.minimized) or owner.minimized or not readable(owner.isDocked) then return end
        A.chatLayoutStatus[key]="inactive dock tab"
        local dock = owner.dock
        if not readable(dock) then return end
        local layout = undockedID
        if owner.isDocked then
            if not available(dock) or not rawequal(dock,GENERAL_CHAT_DOCK)
                or not readable(dock.selected) or not rawequal(dock.selected,owner) then return end
            layout = dockedID
        elseif dock then return end
        A.chatLayoutStatus[key]="input unavailable"
        local edit=owner.editBox
        if not watch(edit) or not rawequal(edit,_G[name.."EditBox"]) or edit:GetObjectType()~="EditBox"
            or not rawequal(edit.chatFrame,owner) then return end
        watchFocus(edit)
        local shown,focus=edit:IsVisible(),edit:HasFocus()
        if not readable(shown) or not readable(focus) then return end
        if shown and focus then layout=layout.."-Typing" end
        A.chatLayoutStatus[key]=shown and "input visible" or "no free stock edge"
        local ok,idSide,_,rail,rw,rh,blocked=pcall(side,owner,edit,dock,layout,layouts)
        local sillID=layout.."-Sill"
        if not shown then
            local safe,anchor,w,h,base=pcall(bottom,owner,layouts[sillID])
            if safe and anchor then
                local trim=ok and idSide and layouts[idSide]
                local visible,painted=false,false
                if trim and trim.chatExterior and not blocked then
                    visible,painted=pcall(railVisible,owner,rail,trim)
                end
                if not visible or not painted then
                    return sillID.."-Fit",owner,anchor,w,h,nil,base
                end
                -- A single detached panel, positioned once. Side origin is
                -- eight units left of the sill's right and rh - 8 above it.
                if not combined or combined.base~=base or combined.trim~=trim
                    or combined.width~=w or combined.rh~=rh then
                    local rows={unpack(base.layers)}
                    for _,source in ipairs(trim.layers) do
                        local row={}
                        for k,v in pairs(source) do row[k]=v end
                        row.relativePoint="TOPRIGHT"
                        row.x,row.y=source.x-8,rh-8+source.y*rh/trim.height
                        row.height=source.height*rh/trim.height
                        rows[#rows+1]=row
                    end
                    combined={base=base,trim=trim,width=w,height=h,rh=rh,layers=rows,
                        chatSill=true,chatExterior=true,detached=true}
                end
                return sillID.."-Right",owner,anchor,w,h,nil,combined
            end
        end
        if ok and idSide then return idSide,owner,rail,rw,rh,blocked end
    end
    A.registerBuiltinWeatherTarget(key, resolve)
end

for id,key in ipairs(A.chatWindowKeys) do register(id,key) end
