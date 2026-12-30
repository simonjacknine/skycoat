-- Keep the mock region identities and inherited methods. Lua 5.1 only
-- invokes __newindex for absent keys, so hide existing fields as well.
return function(C)
    local native=getmetatable(UIParent)
    local backing={}
    local guard,host,violation={},false
    local function fail(message)
        -- Adapter callbacks can catch errors. Keep the first violation
        -- observable from the test driver outside every callback boundary.
        violation=violation or debug.traceback(message,3)
        error(message,2)
    end
    local function invoke(allowed,fn,...)
        local previous=host
        host=allowed
        local ok,err=pcall(fn,...)
        host=previous
        if not ok then error(err,0) end
    end
    function guard.host(fn,...)
        invoke(true,fn,...)
    end

    -- The mock hooksecurefunc installs a method wrapper. Let the client do
    -- that, but never let its callbacks inherit the host's write access.
    local hook=hooksecurefunc
    if hook then
        function hooksecurefunc(object,method,listener)
            local data=backing[object]
            if not data then return hook(object,method,listener) end
            return hook(data,method,function(...) invoke(false,listener,...) end)
        end
    end

    local function protect(frame,label)
        if backing[frame] or getmetatable(frame)~=native then return end
        local data=setmetatable({},native)
        backing[frame]=data
        for key,value in pairs(frame) do data[key]=value; frame[key]=nil end
        setmetatable(frame,{
            __index=data,
            __newindex=function(_,key,value)
                if not host then fail("foreign frame write: "..label.."."..tostring(key)) end
                data[key]=value
            end,
        })
        for _,method in ipairs({"GetRect","GetCenter","GetWidth","GetHeight","GetSize",
            "GetPoint","GetNumPoints","GetRegions","GetChildren"}) do
            local read=data[method]
            if read then
                data[method]=function(...)
                    if C.combat and not host then fail("combat geometry: "..label..":"..method) end
                    return read(...)
                end
            end
        end
    end
    function guard.verify()
        assert(not violation,violation)
        for frame,data in pairs(backing) do
            local meta=getmetatable(frame)
            assert(next(frame)==nil and meta and meta.__index==data,"foreign frame overwritten")
        end
    end
    -- Revisit the tree after a host adds native regions. Client-created
    -- Skycoat frames such as the minimap button use a different metatable.
    function guard.checkpoint(root)
        guard.verify()
        local function visit(frame,label)
            label=frame.unit or label
            protect(frame,label)
            if not backing[frame] then return end
            for _,kind in ipairs({"children","regions"}) do
                for i,child in ipairs(frame[kind]) do visit(child,label.."."..kind.."["..i.."]") end
            end
        end
        visit(root or UIParent,"host")
    end
    guard.checkpoint()
    return guard
end
