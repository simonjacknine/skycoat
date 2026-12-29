-- Every registered palette must keep its current pixels until replacements
-- are available. Exercise each authored row in isolation so even rarely
-- selected variants must meet the same contract as the default profile.
local C=dofile("tests/client.lua")
local materials={cold={}}
dofile("tests/fixtures/native_flight_fixture.lua")(nil,materials)
local A=C.load()
A.runtime.mode="test"
local host=C.native(UIParent,"Frame",0,0,500,500)

-- Intercept registration after the action bar adapter compiles strips into
-- ordinary rows. Include the optional button banks used by fitted grids.
-- Shared layers (e.g. ChatFrame1 to ChatFrame10) only need one pass.
local cases,seen,layouts,targets={},{},{},{}
local function collect(id,layer)
    if not layer or seen[layer] then return end
    seen[layer]=true
    cases[#cases+1]={id=id,layer=layer}
    collect(id,layer.compact)
    for _,extra in pairs(layer.byCover or {}) do collect(id,extra) end
end
local function list(id,rows)
    for _,layer in ipairs(rows or {}) do collect(id,layer) end
end
local api=SkycoatWeatherProfiles
local function register(key,id,p)
    layouts[id]=true
    targets[key]=true
    list(id,p.layers)
    list(id,p.immersive)
    for _,variant in ipairs(p.variants or {}) do list(id,variant) end
end
api.RegisterProfile,A.registerWeatherProfile=register,register
local bars=api.RegisterActionBarPalette
function api.RegisterActionBarPalette(id,strips,key,fit,buttons)
    assert(bars(id,strips,key,fit,buttons))
    if buttons then
        collect(id,buttons.flakes)
        collect(id,buttons.drops)
        for _,kind in ipairs({"horizontal","vertical","tiles"}) do
            list(id,buttons[kind])
            list(id,buttons.water and buttons.water[kind])
        end
    end
end
local palette=C.loadAddon("Skycoat_Palettes")
-- Exercise an authored lane before and after splitting its package. The
-- replacement stem changes the lookup while retaining the original stream.
local spec={class="rain",loop={columns=2,rows=4,frames=8,seconds=.61,byAmount=true}}
local before=palette.winterLayer("Interface\\AddOns\\Example\\Media\\","PlayerR01",spec,nil,"Rain")
spec.asset="NewShower"
local after=palette.winterLayer("Interface\\AddOns\\Extra\\Media\\","PlayerR01",spec,nil,"Rain")
assert(after.phases[1]=="Interface\\AddOns\\Extra\\Media\\NewShowerLight.tga")
assert(before.motionKey=="v1.Rain.PlayerR01Light" and before.motionKey==after.motionKey)
spec.motionKey="example.shower"
assert(palette.winterLayer("Media\\","PlayerR01",spec,nil,"Rain").motionKey==spec.motionKey)

-- Exercise private banks through their own TOC. Native unit profiles must
-- never acquire a dependency on the optional registration to expose them.
C.event("ADDON_LOADED","BetterBlizzFrames")
local adapter=assert(C.addons.Skycoat_BetterBlizzFrames)
local shapes=assert(adapter.unitShapes)
for _,kind in ipairs({"classic","interior","insideRim"}) do list(kind,assert(shapes[kind])) end
for _,kind in ipairs({"ledge","guardedLedge"}) do
    for _,layer in pairs(assert(shapes[kind])) do collect(kind,layer) end
end
collect("sandFlank",assert(shapes.sandFlank))
for id,layers in pairs(assert(shapes.elite)) do list(id,layers) end
for _,kind in ipairs({"arc","flat","glass"}) do list(kind,assert(shapes.portrait[kind])) end
for id,p in pairs(assert(adapter.profiles)) do
    register(id:match("%-Header$") and "minimapHeader" or "minimap",id,p)
end

local definitions={}
for _,def in ipairs(A.profileClasses) do definitions[def.id]=def end
local pending
C_Timer={After=function(seconds,callback)
    assert(not pending and seconds>0,"expected one shared texture timer")
    pending=callback
end}
local function poll()
    if pending then
        local callback=pending
        pending=nil
        callback()
    end
end

local function file(path)
    return path:match("Media\\([%w\\]+)%.tga$"):gsub("\\","/")
end

local classes={}
local verified={}
local function verifyBank(layer)
    assert(layer.motion and layer.motion.mode,"missing motion policy: "..layer.class)
    if layer.frameSeconds or layer.loop and not layer.loop.once and layer.class~="lightning" then
        assert(type(layer.motionKey)=="string" and layer.motionKey~="",
            "missing stable motion key on "..layer.phases[1])
    end
    if not layer.motionVariants then return end
    for path,bank in pairs(layer.motionVariants) do
        if not verified[path] then
            verified[path]=true
            assert(bank[1]==path)
            for i=2,#bank do
                local f=assert(io.open(bank[i]:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
                assert(f:read(4)=="BLP2",bank[i])
                f:close()
            end
        end
    end
end
local function exercise(case,delayed)
    local layer=case.layer
    local id=layer.class
    local def=assert(definitions[id],id)
    classes[id]=true
    -- Give every layer its own first request, even when several surfaces
    -- share the same texture. Keep all earlier files resident for this run.
    materials.cold=setmetatable({},{__index=function() return delayed end})
    local view=A.newProfilePlayback(case.id)
    assert(view:bind(host,host,{width=500,height=500,layers={layer}},500,500),case.id)
    local row=view.pool[1]
    local writes,checks=0,0
    for _,texture in ipairs(view.frame.textures) do
        local assign,ready=texture.SetTexture,texture.IsObjectLoaded
        function texture:SetTexture(path)
            assert(not self.shown or self.alpha==0,case.id.." overwrote a visible "..id.." layer")
            writes=writes+1
            return assign(self,path)
        end
        function texture:IsObjectLoaded()
            checks=checks+1
            return ready(self)
        end
    end
    local loop=layer.loop
    local pulse=loop and (loop.once or id=="lightning")
    -- Begin cold D01 loads facing west and warm ones facing east.
    local state={seed=6257,sandWest=id=="sandstorm" and delayed}
    local label=case.id.." "..id.." "..file(layer.phases[1])
    if loop then
        local scripts=row.repeatGroup.scripts
        assert(not scripts.OnUpdate,label.." added a per-frame script")
        if pulse then
            assert(not row.motion and not scripts.OnLoop,label.." randomized a one-shot")
        else
            assert(row.motion and scripts.OnLoop,label.." bypassed the central clock")
        end
    end
    local function draw(amount,thaw,index)
        state.wet=thaw and 1 or 0
        local clock=((index or 1)-.5)*(layer.frameSeconds or 0)
        view:setClass(id,amount,clock,thaw,loop and loop.once,def.fade,nil,nil,nil,state)
    end
    local function check(previous)
        local visible=false
        for _,texture in ipairs(view.frame.textures) do
            if texture.shown and texture.alpha~=0 then
                assert(texture:IsObjectLoaded(),label.." exposed cold "..texture.path)
                visible=true
            end
        end
        if previous then assert(visible or row.motion and row.motion.rest,label.." blank between stages") end
        if row.shown then
            assert(row.texture.shown and row.texture:IsObjectLoaded(),label.." published a cold file")
        elseif previous then
            error(label.." lost "..previous)
        elseif loop then
            assert(not row.repeatGroup.playing,label.." started an empty FlipBook")
        end
    end
    local function settle(previous)
        check(previous)
        if not delayed then assert(not pending,label.." polled a warm file") end
        if delayed then
            poll()
            check(previous)
        end
        for _,texture in ipairs(view.frame.textures) do
            if texture.path then materials.cold[texture.path]=false end
        end
        poll()
        assert(not pending,label.." polled after load")
        if row.mix and row.mix.group and row.mix.group.playing then
            row.mix.group.playing=false
            row.mix.group.scripts.OnFinished()
        end
        check(previous)
    end
    local function step(amount,thaw,expected,index)
        local previous=row.shown and row.path
        draw(amount,thaw,index)
        settle(previous)
        if pulse and delayed then
            -- Late flashes and single gusts must wait for a fresh trigger.
            assert(not row.shown,label.." played a stale event")
            draw(0)
            draw(amount,thaw,index)
        end
        assert(row.shown and row.texture.shown,label.." missing after load")
        if expected then assert(row.texture.path==file(expected),label.." expected "..expected) end
        if loop then assert(row.repeatGroup.playing,label.." clock missing") end
        local assigned,polled=writes,checks
        draw(amount,thaw,index)
        assert(writes==assigned and checks==polled and not pending,label.." reloaded a steady pose")
        if id=="sandstorm" then
            -- A wind change at any density must leave both texture slots
            -- alone. Supported streams and spills keep falling down.
            local group,path=row.repeatGroup,row.path
            local starts,plays=group.starts,group.plays
            local horizontal=not loop.support
            assert(group:IsReverse()==(horizontal and delayed),label.." initial direction")
            for turn,west in ipairs({not delayed,delayed}) do
                state.sandWest=west
                draw(amount,thaw,index)
                assert(group.playing and group:IsReverse()==(horizontal and west),label.." direction")
                assert(group.starts==starts and group.plays==plays+(horizontal and turn or 0),
                    label.." unexpected playback count on turn")
                assert(row.path==path and writes==assigned and checks==polled and not pending,
                    label.." reloaded on turn")
            end
        end
    end
    local function bank(paths,thaw)
        for k=1,#paths do
            local index=thaw and #paths+1-k or k
            step((index-.5)/#paths,thaw,paths[index],index)
        end
    end
    if loop and loop.gust then
        step(1,false)
        local group=row.repeatGroup
        for i=1,8 do
            local previous,leading=row.path,row.motion.leading
            group.scripts.OnLoop(group)
            settle(previous)
            if leading then
                assert(row.path==previous and row.texture.alpha>0,label.." missed its first visible gust")
            elseif row.motion.rest then
                assert(row.path==previous and row.texture.alpha==0,label.." consumed a silent gust")
            elseif not delayed then assert(row.path~=previous,label.." stuck on warm gust") end
        end
    else
        bank(layer.phases,false)
        -- Every authored release needs both the rest and the fragment.
        if layer.fracture then
            local split=layer.fracture
            for _,stage in ipairs(split.stages or {split}) do
                local index=stage.phase or #layer.phases
                local amount=(index-.5)/#layer.phases
                step(amount,false,layer.phases[index],index)
                local previous=row.path
                view:setClass(id,amount,0,false,true,false,nil,true,amount,state)
                local flight=row.flight
                if delayed then
                    assert(row.path==previous and not flight.group.playing,label.." broke before ready")
                end
                settle(previous)
                assert(row.path==stage.rest and flight.shown and flight.group.playing,label.." missing split")
                assert(flight.texture.path==file(stage.texture) and flight.texture:IsObjectLoaded())
                flight.group.playing=false
                flight.group.scripts.OnFinished()
                settle(row.path)
            end
        end
        if layer.thaw then bank(layer.thaw,true) end
        if loop and loop.byAmount and id~="sandstorm" then
            -- Material can still change while playback is paused. Both
            -- regions must stay cropped to one cell after a sheet swap.
            draw(0)
            A.setProfileFlightRate(0)
            for _,amount in ipairs({.1,.55,1}) do
                draw(amount)
                local u,v,s,t=unpack(row.texture.uv or {})
                assert(row.shown and not row.repeatGroup.playing and u==0 and s==0
                    and v==1/loop.columns and t==1/loop.rows,label.." exposed the full paused sheet")
            end
            A.setProfileFlightRate(1)
        end
    end
    if layer.motionVariants then
        local clock=row.repeatGroup
        assert(row.mix and clock.playing,label)
        local changed=false
        for i=1,8 do
            local previous,visible=row.path,row.texture.alpha>0
            clock.scripts.OnLoop()
            settle(visible and previous)
            assert(row.motion.rest or row.texture.alpha>0,label.." missing after quiet pass")
            if not row.motion.rest and previous~=row.path then changed=true end
            assert(row.shown and row.texture:IsObjectLoaded() and clock.playing,label)
        end
        assert(changed,label.." did not play alternate sheets")
    end
    view:bind(nil)
    poll()
    for _,texture in ipairs(view.frame.textures) do assert(not texture.shown,label.." survived unbind") end
    assert(not pending)
end

local function count(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end
assert(targets.player and targets.actionbar and targets.minimap and targets.chat,"missing palette registrations")
for _,case in ipairs(cases) do
    verifyBank(case.layer)
    exercise(case,true)
    exercise(case,false)
end
print(("%d layer definitions, %d target keys, %d layout IDs, %d classes tested cold and warm."):format(
    #cases,count(targets),count(layouts),count(classes)))
