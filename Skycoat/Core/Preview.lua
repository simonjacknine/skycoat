local _, A = ...
local folder="Skycoat_Preview"
local pending,loading

-- The sibling submits its private table at the end of its TOC. Bind only the
-- helpers needed to sample a scene, keeping the core namespace private.
function A.registerPreview(name,version,preview)
    if name~=folder or version~=1 or A.preview or type(preview)~="table" then return false end
    for _,key in ipairs({"sceneAt","presentationTime","advance","start","manual","demoChapter","loopPosition"}) do
        if type(preview[key])~="function" then return false end
    end
    if type(preview.period)~="table" or type(preview.scenarios)~="table" then return false end
    for mode in pairs(A.modeNames) do
        if mode~="live" and mode~="test" then
            local period=preview.period[mode]
            if type(preview.scenarios[mode])~="function" or not A.finite(period) or period<=0 then return false end
        end
    end
    preview.smooth,preview.hash,preview.levelPower=A.smooth,A.hash,A.levelPower
    preview.climate=function(zone)
        local catalog=A.climateCatalog
        return catalog.maps[zone],catalog.ambientByMap and catalog.ambientByMap[zone]
    end
    A.preview=preview
    return true
end

local function locked()
    return A.runtime.combat or (InCombatLockdown and InCombatLockdown())
end

-- Only a validated user command reaches this point. Never probe or load the
-- sibling on login, opening Settings, or ticking live weather.
function A.requestPreview(input,say)
    if loading then return false end
    pending=nil
    if A.preview then return true end
    if locked() then
        pending=input
        say("Preview will start after combat. Use /skycoat live to cancel.")
        return false
    end
    local load=C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
    if load then
        loading=true
        local ok,loaded,reason=pcall(load,folder)
        loading=nil
        if ok and loaded and A.preview then return true end
        A.preview=nil
        if ok and type(reason)=="string" then
            say(folder.." could not load ("..reason.."). Check that it is installed and enabled.")
            return false
        end
    end
    say(folder.." is unavailable. Install the matching Skycoat build and reload the UI.")
    return false
end

function A.cancelPreviewRequest() pending=nil end

function A.resumePreviewRequest()
    if not pending or locked() then return end
    local command=pending
    pending=nil
    A.runOptionCommand(command)
end
