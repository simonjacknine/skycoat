local _, A = ...
local readable = A.readableProfileValue
local modules = {}

-- One query per addon folder, shared by its adapter and artwork. A pending
-- load is completed by ADDON_LOADED, never by polling the frame tree.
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

function A.addonModuleLoaded(name)
    if not readable(name) or type(name) ~= "string" then return end
    if A.integrationLoaded then A.integrationLoaded(name) end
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
