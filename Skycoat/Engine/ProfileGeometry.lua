local _, A = ...
local abs = math.abs

local function readable(value)
    if issecretvalue and issecretvalue(value) then return false end
    return type(value) ~= "table" or ((not issecrettable or not issecrettable(value))
        and (not canaccesstable or canaccesstable(value)))
end
A.readableProfileValue = readable

local function available(region)
    if not readable(region) or (type(region) ~= "table" and type(region) ~= "userdata") then return false end
    local forbidden = region.IsForbidden and region:IsForbidden()
    return readable(forbidden) and not forbidden
end

A.availableWeatherRegion = available

function A.weatherRegionPainted(region)
    if not available(region) then return false end
    local alpha = (region.GetEffectiveAlpha or region.GetAlpha)(region)
    if not A.finite(alpha) or alpha <= .002 then return false end
    if region.GetVertexColor then
        local _,_,_,vertex = region:GetVertexColor()
        return A.finite(vertex) and vertex > .002
    end
    return true
end

A.moduleNames={minimap="Minimap",tracker="Quest Tracker",player="Player Frame",target="Target Frame",actionbar="Action Bars",xp="Experience Bar",
    chat="Chat Windows"}

-- An unavailable region differs from an ordinary hidden region when deciding
-- whether an override bar or an obstruction can cover an existing frame.
local function visibility(region)
    if not available(region) then return end
    local shown = region:IsVisible()
    if not readable(shown) then return end
    if not shown then return false end
    local alpha = (region.GetEffectiveAlpha or region.GetAlpha)(region)
    if A.finite(alpha) then return alpha > .002 end
end

function A.edgeVisible(region)
    return visibility(region) == true
end

function A.actionRegionVisible(region)
    if readable(region) and not region then return false end
    local shown = visibility(region)
    if shown == nil then error("inaccessible HUD visibility") end
    return shown
end

function A.edgeAtlas(obj)
    if not available(obj) or not obj.GetAtlas then return end
    local name=obj:GetAtlas()
    if (not issecretvalue or not issecretvalue(name)) and type(name)=="string" then return name:lower() end
end

-- Read positions in one coordinate system, including independently scaled button
-- containers in Edit Mode. The resulting box is local to the decorative anchor.
function A.edgeBox(obj,anchor,pad,ax,ay,as,out)
    if not available(obj) or not available(anchor) or not obj.GetRect then return end
    local x,y,w,h=obj:GetRect()
    if not readable(as) then return end
    if as==nil then ax,ay=anchor:GetCenter(); as=anchor:GetEffectiveScale() end
    local os=obj:GetEffectiveScale()
    if not (A.finite(x) and A.finite(y) and A.finite(w) and A.finite(h) and A.finite(ax) and A.finite(ay)
        and A.finite(os) and A.finite(as) and as>0 and os>0 and w>=0 and h>=0) then return end
    local k=os/as
    pad=pad or 0
    out=out or {}
    out.left,out.bottom,out.right,out.top=x*k-ax-pad,y*k-ay-pad,(x+w)*k-ax+pad,(y+h)*k-ay+pad
    return out
end

local function close(a,b,tolerance)
    return A.finite(a) and A.finite(b) and abs(a-b)<=tolerance
end
local function matchesUV(left,right,top,bottom,w,h,x1,x2,y1,y2)
    local du,dv=abs(x2-x1)*.25/w,abs(y2-y1)*.25/h
    return abs(left-x1)<=du and abs(right-x2)<=du and abs(top-y1)<=dv and abs(bottom-y2)<=dv
end
function A.originalEdgeUV(art,w,h,x1,x2,y1,y2)
    if art.GetRotation and not close(art:GetRotation(),0,.0001) then return false end
    if not art.GetTexCoord then return true end
    local left,top,l2,bottom,right,t2,r2,b2 = art:GetTexCoord()
    if not (close(left,l2,.00001) and close(top,t2,.00001)
        and close(right,r2,.00001) and close(bottom,b2,.00001)) then return false end
    -- A file-backed crop has no atlas on the region. Only accept the
    -- explicitly supplied rectangle, never the default full texture too.
    if x1 then return matchesUV(left,right,top,bottom,w,h,x1,x2,y1,y2) end
    if matchesUV(left,right,top,bottom,w,h,0,1,0,1) then return true end
    local atlas = art:GetAtlas()
    if not readable(atlas) or type(atlas) ~= "string" then return false end
    local info = C_Texture.GetAtlasInfo(atlas)
    return readable(info) and info and A.finite(info.leftTexCoord) and A.finite(info.rightTexCoord)
        and A.finite(info.topTexCoord) and A.finite(info.bottomTexCoord)
        and matchesUV(left,right,top,bottom,w,h,info.leftTexCoord,info.rightTexCoord,info.topTexCoord,info.bottomTexCoord)
end

local function active(query,...)
    if not query then return false end
    local value = query(...)
    return not readable(value) or not not value
end

function A.gamepadInterface()
    if not InputUtil or not InputUtil.IsGamepadUIEnabled then return false end
    local ok,pad=pcall(InputUtil.IsGamepadUIEnabled)
    if ok and readable(pad) and type(pad)=="boolean" then return pad end
end

function A.specialActionMode(gamepad)
    if A.actionRegionVisible(OverrideActionBar) or A.actionRegionVisible(PetBattleFrame) then return true end
    if not readable(EditModeManagerFrame) then return true end
    if EditModeManagerFrame and active(EditModeManagerFrame.IsEditModeActive,EditModeManagerFrame) then return true end
    if A.gamepadInterface()~=(gamepad==true) then return true end
    if active(KeybindFrames_InQuickKeybindMode) then return true end
    if ActionBarController_GetCurrentActionBarState then
        local state = ActionBarController_GetCurrentActionBarState()
        if not readable(state) or state ~= LE_ACTIONBAR_STATE_MAIN then return true end
    end
    if C_PetBattles and active(C_PetBattles.IsInBattle) then return true end
    return C_ActionBar and (active(C_ActionBar.HasOverrideActionBar) or active(C_ActionBar.HasVehicleActionBar)
        or active(C_ActionBar.HasTempShapeshiftActionBar))
end
