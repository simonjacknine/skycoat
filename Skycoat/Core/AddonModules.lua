local addon, A = ...
local readable = A.readableProfileValue
local modules = {}
-- Retain declarations only. Diagnostics must never repeat discovery or
-- load a host just to determine whether its integration is registered.
A.integrationHosts={}

-- Share the host check between the adapter and its artwork.
local function loaded(name)
    local query = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not query then return false end
    local ok, present, finished = pcall(query, name)
    return ok and readable(present) and present == true and readable(finished) and finished ~= false
end

local function start(callback)
    local ok, err = pcall(callback)
    if not ok then
        if geterrorhandler then geterrorhandler()(err) else error(err, 0) end
    end
end

function A.whenAddonLoaded(name, callback)
    assert(readable(name) and type(name) == "string" and name ~= "" and type(callback) == "function",
        "expected addon folder and initialization function")
    local key = name:lower()
    if not modules[key] then modules[key] = loaded(name) or {} end
    local pending = modules[key]
    if pending == true then start(callback); return end
    pending[#pending+1] = callback
    local index = #pending
    return function() pending[index] = false end
end

local function complete(name)
    local key = name:lower()
    local pending = modules[key]
    if not pending or pending == true then return end
    modules[key] = true
    for index, callback in ipairs(pending) do
        -- A caller can retain its cancellation handle after delivery.
        pending[index] = false
        if callback then start(callback) end
    end
end

function A.addonModuleLoaded(name)
    if not readable(name) or type(name) ~= "string" then return end
    if A.integrationLoaded then A.integrationLoaded(name) end
    complete(name)
end

-- A host may have finished loading before Skycoat could receive its event.
-- LoadWith is a hint. Discover only opted-in siblings once at login, using
-- their own metadata so core needs no host names or private adapter code.
local function discover(api,folder,request)
    local host=api.GetAddOnMetadata(folder,"X-Skycoat-Host")
    if type(host)~="string" or host=="" or folder~=addon.."_"..host then return end
    A.integrationHosts[folder]=host
    if api.DoesAddOnExist and not api.DoesAddOnExist(host) then return end
    if api.GetAddOnEnableState and api.GetAddOnEnableState(folder)==0 then return end
    -- A sibling loaded together with its host may have seen only the
    -- loadedOrLoading flag. Reconcile that pending callback once.
    if type(modules[host:lower()])=="table" and loaded(host) then complete(host) end
    if not A.integrationPackage(folder) then
        A.whenAddonLoaded(host,function() request(folder) end)
    end
end

function A.discoverIntegrationPackages(request,record)
    local api=C_AddOns
    local getName=api and (api.GetAddOnName or api.GetAddOnInfo)
    if not (getName and api.GetNumAddOns and api.GetAddOnMetadata and api.LoadAddOn) then return end
    local prefix=addon.."_"
    for i=1,api.GetNumAddOns() do
        local folder=getName(i)
        if readable(folder) and type(folder)=="string" and folder:find(prefix,1,true)==1 then
            local ok,err=pcall(discover,api,folder,request)
            if not ok then record(folder,"metadata",err) end
        end
    end
end
