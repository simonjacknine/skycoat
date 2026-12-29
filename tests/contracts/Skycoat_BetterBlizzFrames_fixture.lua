local spec={integration="BetterBlizzFrames",key="target",package="Skycoat_BetterBlizzFrames"}
local host="BetterBlizzFrames"
local portrait=host.."-Target-PlayerPortrait"

function spec.open(order,options)
    local early=order=="early"
    options.beforeLogin=function(C)
        assert((C.addons[spec.package]~=nil)==early,"LoadWith did not respect host availability")
    end
    local beforeLoad=options.beforeLoad
    options.beforeLoad=function(C,layout)
        if early then layout("sheet") end
        beforeLoad(C)
    end
    local C,A,_,layout,_,_,groups=dofile("tests/fixtures/bbf_fixture.lua")(early,options)
    return C,A,groups,layout
end

function spec.load(C,guard,layout)
    guard.host(layout,"sheet")
    C.event("ADDON_LOADED",host)
end

function spec.absent(C,driver)
    assert(not C.addonQueries[host] and not driver:boundIntegration(spec.key))
    assert(driver:boundLayout(spec.key)=="UI-HUD-UnitFrame-Target-PortraitOn-C60")
end

function spec.active(C,driver,alternate)
    assert(C.addonQueries[host]==1 and driver:boundIntegration(spec.key)==host)
    assert(driver:boundLayout(spec.key)==portrait..(alternate and "-big" or ""))
end

function spec.switch(C,guard,layout,alternate)
    guard.host(layout,alternate and "-BigHealthbar-Reduced" or "sheet")
end

function spec.remove(C)
    C.addons[spec.package].unregister()
end

return spec
