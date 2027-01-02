local _, A = ...
local min, huge = math.min, math.huge
local readable=A.readableProfileValue

-- Fixed minimum intervals for Lua draws. Native FlipBooks run on the client clock.
local intervals = {material=1/10, gentle=1/5, fast=1/15, flash=1/33}

-- Bindings survive between model samples. Only classes used by a bound profile
-- subscribe, and a class shared by multiple surfaces samples the model once.
local renderer = {nextDue=huge,nextAlpha=huge,intervals=intervals}
A.profileRenderer = renderer
local slots, groups, active, scheduled = {}, {}, {}, {}

-- Detached action bars cannot inherit a fade. Protected hosts have no
-- SetAlpha hook, and an alpha change need not fire OnShow or OnHide.
-- Share the driver's timer, including when both weather clocks are stopped.
local fades={}
local function watchAlpha(slot,watch)
    if watch and slot.player.detached and A.nativeBarHosts[slot.parent] then
        fades[slot]=true
        slot.opacity=slot.player.frame:GetAlpha()
        slot.alphaAt=GetTime()+.2
        renderer.nextAlpha=min(renderer.nextAlpha,slot.alphaAt)
    elseif fades[slot] then
        fades[slot]=nil
        slot.alphaAt,slot.opacity,slot.transparent,slot.fadeUntil=nil,nil,nil,nil
        if not next(fades) then renderer.nextAlpha=huge end
    end
end

local eventGroups = {}
local function advanceEvents(state, elapsed, freeze, warmth)
    local melted=0
    for _, group in pairs(eventGroups) do
        local liquid=group.definition.advance(state, elapsed, freeze, warmth)
        if A.finite(liquid) and liquid>0 then melted=melted+liquid end
    end
    return melted
end
local function deactivate(group)
    local key=group.key
    active[key], scheduled[key], eventGroups[key] = nil, nil, nil
    if not next(eventGroups) then A.advanceProfileEvents=nil end
end

local function activate(group)
    local id,key=group.id,group.key
    local def=A.profileClassDefinition(id)
    group.definition=def
    if not def or not intervals[def.category] or not A.profileClassEnabled(id) then return end
    if def.particle and def.material and not A.profileClassEnabled(def.material) then return end
    group.sampleNow = true
    active[key], scheduled[key], group.deadline = group, group, 0
    if def.advance then
        eventGroups[key] = group
        A.advanceProfileEvents = advanceEvents
    end
    renderer.nextDue = 0
end

-- XP and the two optional bars may bind in either order. Transfer the
-- wind lane on visibility changes without another scan of the buttons.
local function xpWind(slot,on)
    if slot.key~="actionbar2" and slot.key~="actionbar3" then return end
    local xp=slots.xp
    local layout=xp and not xp.suspended and xp.player.slotLayout
    if layout and layout.xp and slot.player.slotLayout then
        A.setXPWindOwner(layout,slot.key,slot.parent,on)
    end
end

-- Only these visual mixes depend on another class being visible. Share one
-- alternative sample among all surfaces hiding the same companion. Event
-- clocks and external callbacks always stay on their original subscription.
local function disconnect(slot,id,group)
    group.views[slot],slot.subscriptions[id]=nil,nil
    if not next(group.views) then deactivate(group); groups[group.key]=nil end
end

local function selectEffect(slot,id,settings)
    local previous=slot.subscriptions[id]
    if not A.localEffectEnabled(settings,id) then
        if previous then
            disconnect(slot,id,previous)
            slot.player:clearClass(id)
        end
        return
    end
    local def=A.profileClassDefinition(id)
    local source=def and def.companion
    local separate=source and settings and settings[source]==false
    local key=separate and id..":exposed" or id
    local noSplit=def and def.splitControl and settings and settings[def.splitControl]==false or false
    local noBank=id=="sandstorm" and settings and settings.sand==false or false
    if previous and previous.key==key then
        local view=previous.views[slot]
        if view.noSplit~=noSplit then
            slot.player:clearClass(id)
            view.noSplit=noSplit
        elseif view.noBank==noBank then return end
        view.noBank,view.fresh=noBank,true
        activate(previous)
        return
    end
    if previous then disconnect(slot,id,previous) end
    local group=groups[key]
    if not group then
        group={id=id,key=key,views={},at=0}
        if separate then
            local settings={[source]=false}
            group.settings=settings
            group.sample=function(state) return def.sample(state,settings) end
            if def.steady then
                group.steady=function(state,amount,thaw,serial,broken,pose)
                    return def.steady(state,amount,thaw,serial,broken,pose,settings)
                end
            end
        end
        groups[key]=group
    end
    slot.subscriptions[id]=group
    group.views[slot]={fresh=true,hidden=slot.blocked and slot.blocked[id]=="hide",
        noSplit=noSplit,noBank=noBank,lower=-huge,upper=1}
    activate(group)
end

local function applySettings(slot)
    local settings=A.surfaceEffectSettings(slot.key)
    slot.player.effectSettings=settings
    for id in pairs(slot.player.classes) do selectEffect(slot,id,settings) end
end

function renderer:surfaceEffectsChanged(key)
    if key then
        local slot=slots[key]
        if not slot or not slot.profile or slot.suspended then return end
        applySettings(slot)
    else
        for _,slot in pairs(slots) do
            if slot.profile and not slot.suspended then applySettings(slot) end
        end
    end
    if not next(active) then self.nextDue=huge end
    return true
end

local function subscribe(slot)
    slot.suspended=nil
    xpWind(slot,true)
    slot.subscriptions=slot.subscriptions or {}
    applySettings(slot)
end

local function unsubscribe(slot)
    xpWind(slot,false)
    for id,group in pairs(slot.subscriptions) do disconnect(slot,id,group) end
    slot.player.effectSettings=nil
    if not next(active) then renderer.nextDue = huge end
end

function renderer:unbind(key)
    local slot = slots[key]
    if not slot or not slot.profile then return false end
    watchAlpha(slot,false)
    if not slot.suspended then unsubscribe(slot) end
    slot.blocked,slot.suspended,slot.atlas,slot.contour,slot.surface=nil,nil,nil,nil,nil
    slot.player:bind(nil)
    if slot.peer then
        slot.peer:bind(nil)
        slot.peerContour,slot.peerLayout=nil,nil
    end
    slot.profile, slot.layout, slot.anchor, slot.parent, slot.side = nil, nil, nil, nil, nil
    return true
end

-- Lockdown permits reusing a prepared panel. Check visibility and artwork
-- identity only on notifications, without resolving or moving the layout.
local function stillVisible(key,slot,profile,layout)
    if not A.profileAnchorVisible(key,slot.parent,slot.anchor,profile,slot.surface) then return false end
    -- Only the stock target canvas validates a changing base/ornament pair
    -- in its visibility callback. All other surfaces need the bound atlas.
    if A.edgeAtlas(slot.anchor)~=slot.atlas then
        if key~="target" or profile.targetCanvas~=true or not A.targetFrame.visible(slot.parent,slot.anchor)
            or (slot.surface and not slot.surface.visible)
            or (not slot.surface and not A.builtinWeatherTargetActive(key)) then return false end
    end
    if slot.surface then return A.integrationVisible(slot.surface,slot.parent,slot.anchor,layout,profile) end
    local check=A.profileVisibilityChecks[key]
    if check and A.builtinWeatherTargetActive(key) then
        return check(slot.parent,slot.anchor,layout,profile)
    end
    return true
end

local function repaint(slot,classes)
    for id in pairs(classes) do
        local group=slot.subscriptions[id]
        local view=group and active[group.key] and group.views[slot]
        if view and not view.hidden then
            view.fresh,group.sampleNow,group.deadline=true,true,0
            scheduled[group.key],renderer.nextDue=group,0
        end
    end
    if A.wakeProfileDriver then A.wakeProfileDriver() end
end

local function repaintSlots(layout)
    local slot=layout.slot
    if not slot.suspended and layout==slot.player.slotLayout then repaint(slot,slot.player.classes) end
end

local function xpButtons(source)
    local slot=slots[source.key]
    local layout=slot and slot.player.slotLayout
    if layout and not slot.suspended and source.host==slot.parent and source.count==layout.grid.count then
        return layout.bits,true
    end
    return A.readActionSlots(source.host,source.count)
end

local function readSlots(slot,bits)
    local layout=slot.player.slotLayout
    if not layout then return end
    layout.slot,layout.repaint=slot,repaintSlots
    if layout.xp then return A.updateXPWeather(layout,xpButtons) end
    -- Never infer visible buttons when a known list becomes unavailable.
    local measured=slot.surface and A.measuredActionSlots(slot.profile)
    return A.updateSlotMasks(layout,bits or measured and measured.bits or A.readActionSlots(slot.parent,layout.grid.count) or 0)
end

function renderer:hasSlotXP()
    local slot=slots.xp
    return slot and slot.profile and slot.profile.xpSlots~=nil
end

function renderer:refreshActionSlots()
    for key in pairs(A.actionBarNames) do
        local slot=slots[key]
        if slot and not slot.suspended and readSlots(slot) then repaintSlots(slot.player.slotLayout) end
    end
    if self:hasSlotXP() then
        local slot=slots.xp
        if not slot.suspended and readSlots(slot) then repaintSlots(slot.player.slotLayout) end
    end
end

local function setVisible(slot,visible)
    if visible then
        if not slot.suspended then return false end
        slot.transparent=nil
        if slot.player.detached then slot.player:syncBarAlpha() end
        readSlots(slot)
        subscribe(slot)
        watchAlpha(slot,true)
    else
        if slot.suspended then return false end
        unsubscribe(slot)
        slot.suspended=true
        slot.player:hide()
        if not slot.transparent then watchAlpha(slot,false) end
    end
    return true
end

function renderer:pollAlpha(now)
    local due=huge
    for slot in pairs(fades) do
        if now+.000001>=slot.alphaAt then
            local alpha=slot.player:syncBarAlpha()
            if alpha~=slot.opacity then slot.fadeUntil=now+.4 end
            if alpha<=.002 then
                slot.transparent=true
                setVisible(slot,false)
            elseif slot.transparent then
                slot.transparent=nil
                self:checkVisibility(slot.key)
                if slot.suspended then watchAlpha(slot,false) end
            end
            if fades[slot] then
                slot.opacity=alpha
                slot.alphaAt=now+(slot.fadeUntil and now<slot.fadeUntil and .05 or .2)
            end
        end
        due=min(due,slot.alphaAt or huge)
    end
    self.nextAlpha=due
end

-- Only one prepared panel subscribes to the weather clock at a time.
local function swapPanel(slot)
    setVisible(slot,false)
    slot.player,slot.peer=slot.peer,slot.player
    slot.profile,slot.variant,slot.blocked=slot.player.profile,slot.player.variant,slot.player.blocked
    slot.contour,slot.peerContour=slot.peerContour,slot.contour
    slot.layout,slot.peerLayout=slot.peerLayout,slot.layout
end

function renderer:checkVisibility(key,layoutDirty)
    local slot=slots[key]
    if not slot or not slot.profile then return false end
    -- A generic bucket cannot validate its dimensions during lockdown.
    -- Suspend the prepared view without detaching masks or touching anchors.
    if layoutDirty and slot.surface and slot.surface.rig then return setVisible(slot,false) end
    local ok,visible,contour=pcall(stillVisible,key,slot,slot.profile,slot.layout)
    if not slot.profile then return true end
    local changed=false
    -- Targets can gain an ornament and gamepad groups can change focus.
    if ok and not visible and slot.peer and slot.peer.profile then
        ok,visible,contour=pcall(stillVisible,key,slot,slot.peer.profile,slot.peerLayout)
        if not slot.profile then return true end
        if ok and visible then swapPanel(slot) end
    end
    if ok and visible and slot.contour then
        -- Same geometry, different artwork. A suspended panel gets a fresh
        -- sample for every class when setVisible subscribes it again.
        if not readable(contour) then
            visible=false
        elseif contour~=nil and slot.contour~=contour then
            if type(contour)=="string" and slot.player:setContour(contour) then
                slot.contour,changed=contour,true
                local layouts=slot.profile.contourLayouts
                local layout=readable(layouts) and type(layouts)=="table" and layouts[contour]
                if readable(layout) and type(layout)=="string" then slot.layout=layout end
                if not slot.suspended and slot.player.contourClasses then repaint(slot,slot.player.contourClasses) end
            else
                visible=false
            end
        end
    end
    -- A visibility event can beat the next opacity sample. An alpha-only
    -- hide must keep its wake-up path even when no other weather is active.
    if fades[slot] and not (ok and visible) and slot.player:syncBarAlpha()<=.002 then
        slot.transparent=true
    end
    -- Lockdown can only reuse the currently prepared shape. A change in XP
    -- ownership invalidates the outer lip until the next safe layout pass.
    local covered=A.xpCoversBar(key,slot.parent)
    return setVisible(slot,ok and visible and covered==(slot.profile.coveredOnly==true)) or changed
end

function renderer:syncBarAlpha(key,bar)
    local slot=slots[key]
    if slot and (not bar or slot.parent==bar) and slot.player.detached then slot.player:syncBarAlpha() end
end

local function sameBlockedLayers(a,b)
    if a==b then return true end
    if not a or not b then return false end
    for layer,mode in pairs(a) do if b[layer]~=mode then return false end end
    for layer in pairs(b) do if not a[layer] then return false end end
    return true
end

-- A shared contour map identifies the same set of pre-baked layers.
-- BBF fits with a different self-target bank have their own map.
local function samePanel(a,b)
    if a==b then return true end
    if not a or not b then return false end
    if a.preparedContours then return a.preparedContours==b.preparedContours end
    return a.targetCanvas and b.targetCanvas and a.contourLayouts and a.contourLayouts==b.contourLayouts
end

local function bindResolved(self,key,parent,anchor,profile,width,height,layout,side,blocked,dormant,alternate,surface)
    local slot = slots[key]
    if not profile then return self:unbind(key) end
    local tier=A.profileEffectTier(key)
    local covered=A.xpCoversBar(key,parent)
    if not surface and tier==3 and A.actionBarNames[key] and A.builtinWeatherTargetActive(key) then
        profile=A.buttonWeatherProfile(profile,covered) or profile
    end
    dormant=covered and not profile.coveredOnly or dormant
    local variant=A.profileVariant(profile, key)
    if variant==nil then return self:unbind(key) end
    local otherVariant=alternate and A.profileVariant(alternate,key)
    if not otherVariant then alternate=nil end
    -- Switching gamepad focus or target artwork can reuse a prepared pair.
    -- The normal bind checks below still handle scale, tier or anchor changes.
    if alternate and slot and slot.peer and samePanel(slot.peer.profile,profile)
        and samePanel(slot.profile,alternate) and (A.gamepadBars[key] or key=="target"
            and (profile.alternateLayout or profile.preparedContours or alternate.preparedContours)) then
        swapPanel(slot)
    end
    local contour=readable(profile.contour) and type(profile.contour)=="string" and profile.contour or nil
    local compatible=slot and samePanel(slot.profile,profile)
    local scale=compatible and slot.player.snowScale and A.profileSnowScale(parent) or nil
    if compatible and slot.surface==surface and (slot.contour==contour or profile.targetCanvas or profile.preparedContours)
        and slot.player.snowScale==scale and slot.tier==tier and slot.variant==variant and slot.anchor == anchor and slot.parent == parent
        and samePanel(slot.peer and slot.peer.profile,alternate) and (not alternate or slot.peer.variant==otherVariant)
        and slot.width == width and slot.height == height and slot.side == side and sameBlockedLayers(slot.blocked,blocked) then
        local changed=slot.contour~=contour
        if changed then
            if not contour or not slot.player:setContour(contour) then return self:unbind(key) end
            slot.contour=contour
            if not slot.suspended and slot.player.contourClasses then repaint(slot,slot.player.contourClasses) end
        end
        slot.layout,slot.profile,slot.player.profile=layout,profile,profile
        if slot.player.detached then slot.player:syncBarFrame() end
        -- A focus change in combat can expose the prepared panel without
        -- another layout pass. Keep its rendering scale in sync as well.
        if alternate and slot.peer.detached then slot.peer:syncBarFrame() end
        slot.transparent=dormant=="transparent"
        if dormant then watchAlpha(slot,slot.transparent) end
        if not dormant and not slot.suspended and readSlots(slot) then repaintSlots(slot.player.slotLayout) end
        return setVisible(slot,not dormant) or changed
    end
    local replaced = self:unbind(key)
    if not slot then slot = {key=key,player=A.newProfilePlayback(key)}; slots[key] = slot end
    local grid=not surface and A.actionBarNames[key] and A.builtinWeatherTargetActive(key) and profile.slotGrid
    local measured=surface and A.measuredActionSlots(profile)
    local bits=grid and A.readActionSlots(parent,grid.count)
    if measured then grid,bits=measured.grid,measured.bits end
    if not slot.player:bind(parent, anchor, profile, width, height, side, tier, variant, blocked,scale,bits and grid,surface) then return replaced end
    if alternate then
        slot.peer=slot.peer or A.newProfilePlayback(key)
        slot.peer:bind(parent,anchor,alternate,width,height,side,tier,otherVariant,blocked and alternate.targetFoot or nil,scale,nil,surface)
        slot.peerContour,slot.peerLayout=alternate.contour,alternate.layoutID or layout
    end
    local clip=slot.player.activeClip
    if clip and clip.waiting then clip.slot,clip.repaint=slot,repaint end
    local air=slot.player.activeAir
    if air and air.waiting then air.slot,air.repaint=slot,repaint end
    slot.blocked,slot.surface=blocked,surface
    slot.parent, slot.anchor, slot.profile, slot.width, slot.height = parent, anchor, profile, width, height
    slot.layout, slot.side, slot.tier, slot.variant = layout, side, tier, variant
    slot.contour=contour
    local ok,atlas=pcall(A.edgeAtlas,anchor)
    slot.atlas=ok and atlas or nil
    if dormant then slot.suspended=true else readSlots(slot,bits); subscribe(slot) end
    slot.transparent=dormant=="transparent"
    watchAlpha(slot,not dormant or slot.transparent)
    return true
end

function renderer:bind(key, enabled, ordered)
    if not enabled then return self:unbind(key) end
    local parent,anchor,profile,w,h,layout,side,blocked,dormant,alternate,surface =
        A.resolveWeatherProfile(key,true,ordered)
    if not surface then
        return bindResolved(self,key,parent,anchor,profile,w,h,layout,side,blocked,dormant,alternate)
    end
    -- A getter can succeed and the host can still reject a scale or level
    -- read during preparation. Discard partial work before selecting again.
    local ok,changed=pcall(bindResolved,self,key,parent,anchor,profile,w,h,layout,side,blocked,dormant,alternate,surface)
    if ok then return changed end
    local slot=slots[key]
    if slot then
        if slot.profile then self:unbind(key)
        else
            slot.player:abortBinding()
            if slot.peer then slot.peer:abortBinding() end
        end
    end
    A.integrationFailed(surface,"bind",changed)
    return true
end

-- Mask entire classes on one surface without moving its frame or restarting
-- unrelated animations. The shared material clock continues behind the mask.
local supportedMotion={snow="snowslide",sand="sandstorm"}
function renderer:setClassMask(key, profile, mask)
    local slot=slots[key]
    -- The foot observer belongs to the target, whichever panel is active.
    local peer=slot and slot.peer
    if peer and peer.profile and (profile==peer.profile or profile==slot.profile) then
        local other=mask and peer.profile.targetFoot or nil
        if other~=peer.blocked then
            peer.blocked=other
            if peer.classes.icefringe then peer:setClassMode("icefringe",other and other.icefringe) end
        end
        profile,mask=slot.profile,mask and slot.profile.targetFoot or nil
    end
    if not slot or slot.profile~=profile or slot.blocked==mask then return end
    local prior=slot.blocked
    slot.blocked,slot.player.blocked=mask,mask
    local wake=false
    for id in pairs(slot.player.classes) do
        local before,after=prior and prior[id],mask and mask[id]
        if before~=after then
            if before=="compact" or after=="compact" then slot.player:setClassMode(id,after) end
            if not slot.suspended then
                local group=slot.subscriptions[id]
                local view=group and group.views[slot]
                if view then
                    view.hidden=after=="hide"
                    if view.hidden or after=="compact" then slot.player:clearClass(id) end
                    if view.hidden then
                        view.moving,view.lower,view.upper=false,-huge,1
                    elseif active[group.key] then
                        view.fresh,group.sampleNow,group.deadline=true,true,0
                        scheduled[group.key],self.nextDue,wake=group,0,true
                    end
                end
                local motion=supportedMotion[id]
                local dependent=slot.subscriptions[motion]
                if dependent and active[dependent.key] then
                    dependent.views[slot].fresh,dependent.sampleNow,dependent.deadline=true,true,0
                    scheduled[dependent.key],self.nextDue,wake=dependent,0,true
                end
            end
        end
    end
    if wake and A.wakeProfileDriver then A.wakeProfileDriver() end
end

function renderer:clear()
    for key in pairs(slots) do self:unbind(key) end
end

function renderer:invalidateVariants()
    for key,slot in pairs(slots) do
        if slot.profile and slot.profile.variants then A.weatherProfileChanged(key) end
    end
end

function renderer:isBound(key)
    local slot=slots[key]
    return slot and slot.profile~=nil and not slot.suspended and not (slot.player.slotLayout and slot.player.slotLayout.covered)
end

function renderer:boundLayout(key)
    if self:isBound(key) then return slots[key].layout end
end

-- Only the currently exposed panel can contribute to a diagnostic snapshot.
function renderer:boundPlayback(key)
    if self:isBound(key) then return slots[key].player,slots[key].blocked end
end

-- Settings can inspect a hidden prepared panel without calling its host.
function renderer:preparedEffects(key,result)
    local slot=slots[key]
    if not slot or not slot.profile then return end
    local caps=slot.surface and slot.surface.capabilities
    A.collectProfileEffects(result,slot.profile,caps)
    if not slot.surface and A.actionBarNames[key] then A.collectButtonFaceEffects(result,slot.profile) end
    if slot.peer and slot.peer.profile then A.collectProfileEffects(result,slot.peer.profile,caps) end
    return true
end

function renderer:boundSurface(key)
    local slot=slots[key]
    return slot and slot.surface
end

function renderer:boundIntegration(key)
    local surface=self:boundSurface(key)
    return surface and surface.owner.id
end

function renderer:matchesAnchor(key,layout,parent,anchor)
    local slot=slots[key]
    return self:boundLayout(key)==layout and rawequal(slot.parent,parent) and rawequal(slot.anchor,anchor)
end

-- Status can inspect a single surface without resolving its layout.
-- A scheduled lane in a transparent rest still owns an active region.
local function visibleRegions(slot,inspect)
    if not slot or not slot.profile or slot.suspended then return 0 end
    local player=slot.player
    if not A.edgeVisible(player.frame) then return 0 end
    local count = 0
    local function include(region)
        count=count+1
        if inspect then inspect(region.texture) end
    end
    for i = 1, player.used do
        local row=player.pool[i]
        if row.shown then include(row) end
        if row.wash and row.wash.shown then include(row.wash) end
        if row.mix and row.mix.overlap then include(row.mix) end
        if row.flight and row.flight.shown and not row.flight.pending then include(row.flight) end
    end
    return count
end

function renderer:visibleRegionCount(key,inspect)
    if key then return visibleRegions(slots[key],inspect) end
    local count=0
    for _,slot in pairs(slots) do count=count+visibleRegions(slot,inspect) end
    return count
end

function renderer:hasSubscribers()
    return next(active) ~= nil
end

local function toggleGroup(group, enabled)
    if enabled then
        group.at = 0
        for _, view in pairs(group.views) do view.fresh = true end
        activate(group)
    else
        deactivate(group)
        for slot, view in pairs(group.views) do
            slot.player:clearClass(group.id)
            view.moving = false
        end
    end
end

function renderer:classChanged(id, enabled)
    local changed=false
    -- Class registration can follow the binding of an external palette.
    -- Apply its newly known parent and companion before the first sample.
    local waiting=groups[id]
    if waiting and not waiting.definition then
        for slot in pairs(waiting.views) do selectEffect(slot,id,slot.player.effectSettings) end
    end
    -- Resolve dependencies at the switch, including during a paused simulation.
    -- The regular draw path never scans the set of other classes.
    for key,group in pairs(groups) do
        local class=group.id
        if class==id or group.definition and group.definition.particle and group.definition.material==id then
            toggleGroup(group,enabled and A.profileClassEnabled(class))
            changed=true
        elseif active[key] and (group.definition.companion==id or class=="sandstorm" and id=="sand") then
            -- A hidden deposit can expose the one underneath. Re-evaluate
            -- only dependent lanes without restarting airborne gusts.
            group.at,group.sampleNow,group.deadline=0,true,0
            scheduled[key],self.nextDue,changed=group,0,true
        elseif group.definition and group.definition.splitControl==id and active[key] then
            toggleGroup(group,false)
            toggleGroup(group,true)
            changed=true
        end
    end
    if not next(active) then self.nextDue=huge end
    return changed
end

-- A static strip can hold its painted stage across many distinct model samples.
-- All subscribers agree on the intersection of their current mass ranges.
local function stageChanged(binding, amount, thaw)
    return not binding.lower or binding.thaw ~= thaw or amount <= binding.lower or amount > binding.upper
end

local function updateGroup(id,group,state,now,clock,rate,sample,changedWeather)
    if sample then
        local read=group.sample or group.definition.sample
        local amount, thaw, serial, broken, breakAmount, repair = read(state)
        group.repair=repair
        group.amount = A.finite(amount) and math.max(0, min(1, amount)) or 0
        -- Consume any pending event from the previous episode. A new serial
        -- first observed with the new weather still belongs to this draw.
        if changedWeather then group.paintedSerial=group.serial or serial end
        group.isThaw,group.serial,group.broken,group.breakAmount = thaw == true, serial, broken==true, breakAmount
    end
    local due=huge
    local motion=rate>0
    local amount, thaw, phaseClock = group.amount, group.isThaw, clock
    if renderer.fracturesOff and group.definition.particle and group.definition.fragments then amount=0 end
    -- A frozen D01 cell would leave loose grains suspended in mid-air.
    -- Suppress the draw only, keeping the sampled gust for immediate resume.
    if id=="sandstorm" and (not motion or renderer.reduced) then amount,thaw=0,false end
    if id=="lightning" and not motion then amount=0 end
    if group.definition.pulse or group.definition.burst then
        local armed=motion and amount>0 and not renderer.reduced
        if armed and (not group.armed or group.sampleNow) then
            for slot,view in pairs(group.views) do
                if not view.hidden then slot.player:primeImpulse(id) end
            end
        end
        group.armed=armed
    end
    if group.definition.pulse and amount>0 then
        local seconds
        if not changedWeather and group.darkUntil and clock>=group.darkFrom and clock<group.darkUntil then
            seconds=group.darkUntil-clock
            amount=0
        else
            local lit,phase,duration=group.definition.pulse(state,clock)
            amount,phaseClock,seconds=lit and amount or 0,phase,duration
            group.darkFrom=clock
            group.darkUntil=not lit and clock+duration or nil
        end
        if motion then due=now+seconds/rate end
    else
        group.darkUntil=nil
    end
    -- One-shot weather animations share event delivery with fractures but
    -- are independent of the breakage preference.
    if group.definition.burst and renderer.reduced then amount=0 end
    if not motion or renderer.fracturesOff and not group.definition.burst then group.paintedSerial=group.serial end
    local triggered = group.serial~=nil and group.paintedSerial~=nil and group.serial>group.paintedSerial
    local broken=group.broken and not renderer.fracturesOff
    local pose = broken and (thaw and "brokenThaw" or "broken") or thaw
    if broken and group.repair then pose=thaw and -group.repair or group.repair end
    if id=="sand" and amount>0 then pose=A.sandFinish(state) end
    if id=="sandstorm" and amount>0 then pose=A.sandStormPose(state,thaw,group.settings) end
    local coverChanged=id=="snow" and group.coverSeed~=state.coverSeed
    local changed = triggered or coverChanged or stageChanged(group, amount, pose)
    -- Pulse edges have their own deadlines. The cadence limits intermediate frames.
    local lit=amount>0
    local ready = now + .000001 >= group.at or group.definition.pulse and lit~=group.lit
    if group.sampleNow or ready and (changed or motion and group.moving) then
        local moving, lower, upper = false, -huge, 1
        local interval = intervals[group.definition.category]
        for slot, view in pairs(group.views) do
            if not view.hidden and (view.fresh or ready and (triggered or stageChanged(view, amount, pose)
                or coverChanged and slot.player.snowCovers or motion and view.moving)) then
                local release=triggered and not view.noSplit and not view.fresh and view.serial~=group.serial
                view.moving, view.lower, view.upper = slot.player:setClass(id, amount, phaseClock, thaw,
                    release,group.definition.fade,rate*interval,broken and not view.noSplit,group.breakAmount,state,group.repair)
                view.thaw, view.serial, view.fresh = pose, group.serial, false
            end
            moving = moving or view.moving
            lower, upper = math.max(lower, view.lower), min(upper, view.upper)
        end
        group.moving, group.lower, group.upper, group.sampleNow = moving, lower, upper, false
        if ready then
            group.thaw, group.lit, group.paintedSerial = pose, lit, group.serial
            if id=="snow" then group.coverSeed=state.coverSeed end
            group.at = now + interval
            changed = false
        elseif group.thaw ~= pose then
            -- Only new subscribers painted. Older views still hold the previous thaw state.
            group.thaw = nil
        end
    end
    if changed or motion and group.moving then due = min(due, group.at) end
    return due
end

local function resetScene(player)
    player:resetMotion()
    if player.snowPoses then player.snowPoses.seed,player.coverSeed=nil,nil end
end

function renderer:update(state, now, clock, sample, motionRate, loopRestart)
    -- Accept old boolean callers as well as an explicit effect-clock rate.
    local rate=type(motionRate)=="number" and motionRate or motionRate and 1 or 0
    local changedWeather=self.state~=state or self.episode~=state.episode
    local settings=SkycoatDB
    local reduced=settings and settings.reduced==true
    local fracturesOff=settings and settings.fractures==false
    if changedWeather or reduced and not self.reduced or fracturesOff and not self.fracturesOff then A.stopProfileFlights() end
    if self.state and self.state~=state then
        -- Live and preview use independent clocks. Retire the previous scene's
        -- pose and paint from the new clock even if motion is paused.
        -- Suspended units also need fresh contacts if both scenes use the same seed.
        for _,slot in pairs(slots) do
            resetScene(slot.player)
            if slot.peer and slot.peer.profile then resetScene(slot.peer) end
        end
        for _,group in pairs(active) do
            group.at, group.sampleNow=0, true
            for slot,view in pairs(group.views) do
                slot.player:clearClass(group.id)
                view.fresh=true
            end
        end
    end
    local fractureSwitch=self.fracturesOff~=fracturesOff
    local reschedule=self.rate~=rate or self.reduced~=reduced or fractureSwitch
    -- Do not throttle an explicit show/hide switch behind the fast cadence.
    local gustSwitch=reschedule and (self.rate==0 or self.reduced)~=(rate==0 or reduced)
    self.fracturesOff=fracturesOff
    self.state,self.episode,self.rate,self.reduced=state,state.episode,rate,reduced
    A.setProfileFlightRate(rate)
    local due=huge
    local sampleAll=sample or changedWeather or loopRestart
    local visit=(sampleAll or reschedule) and active or scheduled
    local reuse=sampleAll and not changedWeather and not reschedule and not loopRestart
    for key,group in pairs(visit) do
        local id=group.id
        if loopRestart or gustSwitch and id=="sandstorm" or fractureSwitch and (group.definition.fragments or group.serial~=nil) then group.at=0 end
        -- Only a settled, unscheduled pose can be reused. Binding and option
        -- changes invalidate it even with a paused clock.
        local steady=reuse and group.deadline==huge and (group.steady or group.definition.steady)
        local unchanged=steady and steady(state,group.amount,group.isThaw,group.serial,group.broken,group.thaw)
        if not unchanged and (sampleAll or group.sampleNow or reschedule or now+.000001>=group.deadline) then
            local refresh=sampleAll or group.sampleNow or reschedule and id=="lightning"
            group.deadline=updateGroup(id,group,state,now,clock,rate,refresh,changedWeather)
            -- An external callback may have retired its class during this draw.
            scheduled[key]=group.deadline<huge and active[key] or nil
        end
        due=min(due,group.deadline)
    end
    self.nextDue=due
end
