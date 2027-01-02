-- Read-only snapshot. Never ask an adapter to resolve or refresh its frame.
local addon,A=...
local function query(method,...)
    local fn=C_AddOns and C_AddOns[method]
    if fn then
        local ok,value,finished=pcall(fn,...)
        if ok and A.readableProfileValue(value) and A.readableProfileValue(finished) then
            return value,finished
        end
    end
end

local function packages(say,failed)
    local function report(folder,host,status)
        local loaded,finished=query("IsAddOnLoaded",host)
        local version=query("GetAddOnMetadata",host,"Version")
        local state=loaded and (finished==false and "LOADING" or "LOADED")
            or query("DoesAddOnExist",host)==false and "ABSENT"
            or loaded==false and "INACTIVE" or "UNKNOWN"
        if not status then
            if query("GetAddOnEnableState",folder)==0 then status="DISABLED"
            elseif state=="LOADED" then
                status="UNREGISTERED"
                failed(folder.." did not register")
            else status="IDLE" end
        end
        local label=type(version)=="string" and host.." "..version or host
        say(label.." · "..state.." · integration "..status)
    end
    local ready=A.integrationDiagnostics(report,failed)
    if not next(A.integrationHosts) then say("No integration packages detected") end
    if not ready then failed("Palettes UNAVAILABLE") end
    local version=query("GetAddOnMetadata",addon,"Version")
    say("Core "..(type(version)=="string" and version or "LOADED")..(ready and " · Palettes REGISTERED" or ""))
end

local function layers(say,key,view,mask,detail)
    local reason=key=="target" and A.targetFootReason(view.profile) or nil
    local state={}
    local function add(label,status)
        if status then state[label.." "..status]=true end
    end
    for id,rows in pairs(view.classes) do
        for _,row in ipairs(rows) do
            local support=row.motion and row.motion.support
            local label=id
            if id=="sandstorm" then label=support and "Falling sand" or "Airborne sand"
            elseif id=="sand" then label="Settled sand" end
            local status=A.playbackState(row)
            if not A.surfaceEffectEnabled(key,id) then status="OFF"
            elseif id=="sandstorm" and SkycoatDB.effectSpeed==0 then status="OFF (motion 0%)"
            elseif id=="sandstorm" and A.profileRenderer.reduced then status="OFF (reduced motion)"
            elseif mask and (mask[id]=="hide" or support and mask[support]=="still") then
                status="BLOCKED ("..(reason or "layout mask")..")"
            elseif support and row.motion.blocked and (row.motion.strength or 0)>0 then
                status=A.surfaceEffectEnabled(key,support) and "BLOCKED ("..support.." not exposed or too thin)"
                    or "OFF ("..support.." disabled)"
            end
            if detail or id=="sand" or id=="sandstorm" then
                add(label,status or (detail and "IDLE"))
            end
        end
    end
    local lines={}
    for line in pairs(state) do lines[#lines+1]=line end
    table.sort(lines)
    for i=1,#lines,4 do say(table.concat(lines," · ",i,math.min(i+3,#lines))) end
end

-- Inspect only Skycoat's existing regions on request. For loose add-on
-- files, even a returned texture path cannot prove the file exists on disk.
local function textureState(texture)
    if not A.availableWeatherRegion(texture) then return end
    if texture.IsObjectLoaded then
        local loaded=texture:IsObjectLoaded()
        if not A.readableProfileValue(loaded) then return end
        if loaded==false then return "pending" end
    end
    if not texture.GetTexture then return end
    local path=texture:GetTexture()
    if not A.readableProfileValue(path) then return end
    if not path and texture.GetTextureFilePath then path=texture:GetTextureFilePath() end
    if not A.readableProfileValue(path) then return end
    if not path or path=="" then return "empty" end
    if not A.weatherRegionPainted(texture) then return "transparent" end
    return "assigned"
end

local function surface(say,key,detail,inspect)
    local driver=A.profileRenderer
    local view,mask=driver:boundPlayback(key)
    local owner=A.explicitWeatherTarget(key) and "explicit" or driver:boundIntegration(key)
    if detail then
        local tier,source=A.profileEffectTier(key)
        local pending=view and view.tier~=tier
        local current=pending and A.effectProfiles[view.tier].." · pending " or ""
        say("Profile "..current..A.effectProfiles[tier].." · "..source)
    end
    if not SkycoatDB.enabled or SkycoatDB[A.moduleSettingKey(key)]==false then
        say(key.." · DISABLED")
    elseif not view then
        local reason=A.integrationIdleReason(key) or A.chatLayoutStatus and A.chatLayoutStatus[key]
        say(key.." · IDLE · "..(reason or "no matching visible frame"))
    elseif not A.edgeVisible(view.frame) then
        say(key.." · HIDDEN")
    else
        local count=driver:visibleRegionCount(key,inspect)
        say(key.." · "..(owner or "native").." · "..count.." regions"..(detail and " · "..driver:boundLayout(key) or ""))
        local state=driver.state
        if detail or view.classes.sandstorm and state and ((state.blow or 0)>0 or (state.dust or 0)>0) then
            layers(say,key,view,mask,detail)
        end
    end
end

function A.doctor(say,filter,kind,power)
    local runtime=A.runtime
    local errors=0
    local function failed(message)
        errors=errors+1
        say(message)
    end
    say("Skycoat diagnostics · "..A.modeNames[runtime.mode].." · "..(A.weatherNames[kind] or "Unknown")
        ..(" · %.0f%%"):format(math.floor(power*100+.5))..(runtime.combat and " · COMBAT" or ""))
    packages(say,failed)
    local keys={}
    for key in pairs(A.weatherTargets) do
        if filter and key:lower()==filter or not filter and
            (A.moduleNames[key] or key=="minimapHeader" or A.profileRenderer:isBound(key)) then
            keys[#keys+1]=key
        end
    end
    table.sort(keys)
    if filter and #keys==0 then say("Unknown surface. Try /skycoat doctor for active keys.") end
    local textures={assigned=0,transparent=0,pending=0,empty=0,unknown=0}
    local function inspect(texture)
        local ok,state=pcall(textureState,texture)
        if not ok or not state then state="unknown" end
        textures[state]=textures[state]+1
    end
    local check=not runtime.combat and inspect or nil
    for _,key in ipairs(keys) do surface(say,key,filter~=nil,check) end
    if check and textures.assigned+textures.transparent+textures.pending+textures.empty>0 then
        say(("Textures · %d assigned · %d transparent · %d not loaded · %d unassigned · %d unknown"):format(
            textures.assigned,textures.transparent,textures.pending,textures.empty,textures.unknown))
        if textures.empty>0 then failed("Install the full Skycoat package and restart WoW.") end
    end
    A.classFailureStatus(failed)
    if A.profileTextures.lastFailure then failed("Last unavailable texture · "..A.profileTextures.lastFailure) end
    say("Errors "..errors.." · Simulation "..SkycoatDB.simulationSpeed.."% · Motion "..SkycoatDB.effectSpeed.."%")
end
