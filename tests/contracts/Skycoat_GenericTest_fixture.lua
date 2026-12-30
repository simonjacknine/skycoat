local spec={integration="GenericTest",key="player",package="Skycoat_GenericTest"}
local preset="rect_3slice_pixelborder"

-- RectUI replaces the stock player frame with its own unprotected panel.
local function install(C,context)
    PlayerFrame.visible=false
    local host=C.native(UIParent,"Frame",260,740,120,40)
    function host:IsProtected() return false end
    function host:SetSize(width,height) self.w,self.h=width,height end
    context.host=host
    RectUI={Player=host}
end

function spec.open(order,options)
    local context={}
    RectUI=nil
    function hooksecurefunc(object,method,listener)
        local original=assert(object[method])
        object[method]=function(...) original(...); listener(...) end
    end
    local beforeLoad=options.beforeLoad
    options.beforeLoad=function(C)
        if order=="early" then
            install(C,context)
            C.event("ADDON_LOADED","RectUI")
        end
        beforeLoad(C)
    end
    if order=="early" then
        options.beforeLogin=function(C) C.loadAddon(spec.package) end
    end
    local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(options.saved.seed,false,false,options)
    return C,A,groups,context
end

function spec.load(C,guard,context)
    guard.host(install,C,context)
    guard.checkpoint(context.host)
    C.event("ADDON_LOADED","RectUI")
    C.loadAddon(spec.package)
end

function spec.absent(C,driver)
    assert(not RectUI and not C.addonQueries.RectUI and not driver:boundIntegration(spec.key))
    assert(driver:boundLayout(spec.key)=="UI-HUD-UnitFrame-Player-PortraitOn")
end

function spec.active(C,driver,alternate)
    local adapter=assert(C.addons[spec.package])
    assert(adapter.unregister,adapter.failure)
    local host=RectUI.Player
    assert(host.w==(alternate and 420 or 120) and host.h==40)
    assert(driver:boundIntegration(spec.key)=="GenericTest")
    assert(driver:matchesAnchor(spec.key,preset,host,host))
end

function spec.switch(C,guard,context,alternate)
    guard.host(context.host.SetSize,context.host,alternate and 420 or 120,40)
end

function spec.remove(C)
    C.addons[spec.package].unregister()
end

return spec
