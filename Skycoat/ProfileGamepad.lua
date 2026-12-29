local _,A=...
local available,readable=A.availableWeatherRegion,A.readableProfileValue
local layout="Blizzard-Gamepad-DPad"
local square="gamepad-actionbar-squareslot-border-normal"
local circle="gamepad-actionbar-circleslot-border-normal"
local pressedAtlas={
    [square]="gamepad-actionbar-squareslot-border-pressed",
    [circle]="gamepad-actionbar-circleslot-border-pressed",
}

-- PageUnit retains the actual bar objects as they move between sockets.
-- In particular, the right group in the Studio capture is the stance bar.
local function nativeBar(name)
    local root=GamepadMainActionBarFrame
    if not available(root) then return end
    local page=root.PageUnit
    if not available(page) or not rawequal(page:GetParent(),root) then return end
    local bars=page.actionBars
    if not readable(bars) or type(bars)~="table" then return end
    local bar=bars[name:lower().."Bar"]
    if not available(bar) then return end
    local socket=bar:GetParent()
    if available(socket) and rawequal(socket:GetParent(),page) then return bar end
end

local function near(a,b)
    return A.finite(a) and math.abs(a-b)<.75
end

local function nativeRim(button,atlas,inspect)
    local normal=button.NormalTexture
    if not readable(normal) then return end
    if not normal and button.GetNormalTexture then normal=button:GetNormalTexture() end
    if not available(normal) or not rawequal(normal:GetParent(),button) or A.edgeAtlas(normal)~=atlas then return end
    if inspect(normal) then return normal,false end
    -- Button state changes can temporarily replace the normal border.
    local pushed=button.PushedTexture
    if not readable(pushed) then return end
    if not pushed and button.GetPushedTexture then pushed=button:GetPushedTexture() end
    if inspect(pushed) and rawequal(pushed:GetParent(),button) and A.edgeAtlas(pushed)==pressedAtlas[atlas] then
        return pushed,true
    end
end

-- The native array contains the D-pad followed by the four round buttons.
-- Static commands and unassigned slots can have an intentionally hidden icon.
local function matchesGroup(bar,group,offset,contacts,size,atlas,inspect,measure)
    if not contacts or not size or not inspect(group) or not rawequal(group:GetParent(),bar) then return false end
    for i=1,4 do
        local b=bar.actionButtons[offset+i]
        if not inspect(b) or not rawequal(b,group["ActionButton"..i])
            or not rawequal(b:GetParent(),group) then return false end
        if b.IsPopupOpen then
            local popup=b:IsPopupOpen()
            -- OnHide precedes clearing the button's popup association.
            if not readable(popup) or popup and (not b.GetPopup or A.actionRegionVisible(b:GetPopup())) then return false end
        end
        local rim,pushed=nativeRim(b,atlas,inspect)
        if not rim or not A.weatherRegionPainted(rim) then return false end
        -- ApplyExtraButtonStyles lowers a pressed button by two units and
        -- shrinks it by four in compact mode only. Keep the panel stationary.
        local w,h=b:GetSize()
        local compactPress=size<=32 and near(w,size-4)
        local side=compactPress and size-4 or size
        if not near(w,side) or not near(h,side) then return false end
        -- Absolute bounds are inspected only during a safe layout bind.
        if measure then
            local box=A.edgeBox(rim,bar)
            local contact,half=contacts[i],side/2
            if not box or not contact then return false end
            local y=contact.y
            if compactPress or not near(box.top,y+half) then
                if not compactPress and not pushed then
                    local state=b.GetButtonState and b:GetButtonState()
                    if not readable(state) or state~="PUSHED" then return false end
                end
                y=y-2
            end
            if not near(box.left,contact.x-half) or not near(box.right,contact.x+half)
                or not near(box.top,y+half) or not near(box.bottom,y-half)
                or not A.originalEdgeUV(rim,side,side) then return false end
        end
    end
    return true
end

local function matches(bar,profile,measure,dormant)
    -- In compact mode Blizzard hides whole groups. Validate their geometry
    -- while safe, then require actual visibility before showing weather.
    local inspect=dormant and available or A.edgeVisible
    if not profile or not inspect(bar) or A.actionRegionVisible(GamepadActionBarEditFrame)
        or A.specialActionMode(true) then return false end
    local w,h=bar:GetSize()
    if not near(w,profile.barWidth) or not near(h,profile.barHeight) then return false end
    local buttons=bar.actionButtons
    if not readable(buttons) or type(buttons)~="table" then return false end
    return matchesGroup(bar,bar.Left,0,profile.contacts,profile.size,square,inspect,measure)
        and matchesGroup(bar,bar.Right,4,profile.circles,profile.diameter,circle,inspect,measure)
end

-- Forever updates focus before its protected interact-target call and
-- resizes buttons before a secure click. Keep addon callbacks out of both
-- paths. Observe only the settled layout from Skycoat's own driver.
local observations={}
A.nextGamepadPoll=math.huge
local pollInterval,buttonInterval=.05,.25

local function flyoutState()
    if A.actionRegionVisible(GamepadActionBarEditFrame) then return end
    return A.actionRegionVisible(GamepadSpellFlyout or SpellFlyout)
        or A.actionRegionVisible(GamepadPetActionFlyout) or A.actionRegionVisible(GamepadPetSpellFlyout)
end

local function groupReady(group,size,flyout)
    for i=1,4 do
        local b=group["ActionButton"..i]
        if not available(b) then return false end
        local shown=b:IsShown()
        if not readable(shown) or not shown then return false end
        if flyout and b.IsPopupOpen then
            local open=b:IsPopupOpen()
            if not readable(open) or open then return false end
        end
        -- A held compact key is still the same layout. A partially
        -- resized group needs another check when the last button settles.
        local w,h=b:GetSize()
        if not (near(w,size) and near(h,size) or size<=32 and near(w,size-4) and near(h,size-4)) then
            return false
        end
    end
    return true
end

local function sample(name,last,now,flyout)
    local bar=nativeBar(name)
    if flyout==nil or not bar or not A.edgeVisible(bar)
        or not A.edgeVisible(bar.Left) or not A.edgeVisible(bar.Right) then return bar end
    local w,h=bar:GetSize()
    local expanded=near(w,266) and near(h,86)
    if not expanded and not (near(w,208) and near(h,68)) then return bar end
    local scale=bar:GetEffectiveScale()
    if not A.finite(scale) then return bar end
    -- Sample focus promptly. Inspect individual buttons less often while
    -- settled, unless a flyout can temporarily take one out of the group.
    if flyout or not rawequal(last.bar,bar) or last.width~=w or last.scale~=scale or now>=last.buttonsAt then
        if not groupReady(bar.Left,expanded and 40 or 32,flyout)
            or not groupReady(bar.Right,expanded and 38 or 30,flyout) then return bar end
        last.buttonsAt=now+buttonInterval
    end
    return bar,w,scale
end

local function observe(key,name,now,flyout)
    local last=observations[key]
    if not last then last={}; observations[key]=last end
    local ok,bar,width,scale=pcall(sample,name,last,now,flyout)
    if not ok then bar=nil end
    local changed=not rawequal(last.bar,bar) or last.width~=width or last.scale~=scale
    last.bar,last.width,last.scale=bar,width,scale
    return changed
end

function A.pollGamepad(now)
    A.nextGamepadPoll=math.huge
    local active=A.gamepadInterface()
    local ok,flyout=pcall(flyoutState)
    if not ok then flyout=nil end
    for key in pairs(observations) do
        if active and A.builtinWeatherTargetActive(key) then
            A.nextGamepadPoll=now+pollInterval
            if observe(key,A.gamepadBars[key],now,flyout) then A.weatherProfileChanged(key) end
        else
            observations[key]=nil
        end
    end
end

A.gamepadBars,A.gamepadBarKeys={},{}
for i,name in ipairs({"Top","Left","Right","Bottom","Stance"}) do
    local key="gamepad"..name:lower()
    A.gamepadBars[key],A.gamepadBarKeys[i]=name,key
    A.edgeSettings[key]="actionbar"
    A.profileVisibilityChecks[key]=function(bar,anchor,_,profile)
        return rawequal(bar,nativeBar(name)) and rawequal(anchor,bar) and matches(bar,profile,false)
    end
    A.registerBuiltinWeatherTarget(key,function(_,layouts,prepare)
        if not A.gamepadInterface() then return end
        if prepare then
            local now=GetTime()
            if A.nextGamepadPoll==math.huge then A.nextGamepadPoll=now+pollInterval end
            observe(key,name,now,flyoutState())
        end
        local bar=nativeBar(name)
        if not bar then return end
        local profile,other=layouts[layout.."-32"],layouts[layout.."-40"]
        if near(bar:GetWidth(),266) then profile,other=other,profile end
        local dormant=prepare and not A.edgeVisible(bar) and A.edgeVisible(bar:GetParent())
        if not matches(bar,profile,true,dormant) then return end
        A.nativeBarHosts[bar]=true
        -- Both focus states use the same centre and reference canvas.
        -- Pre-bind the alternate panel for modifier changes in lockdown.
        return profile.layoutID,bar,bar,profile.width,profile.height,nil,nil,dormant,prepare and other
    end)
end
