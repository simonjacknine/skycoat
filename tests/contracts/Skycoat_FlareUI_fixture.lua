-- Synthetic evidence only. No reviewed FlareUI contact is bundled with the probe.
local spec={package="Skycoat_FlareUI",integration="FlareUI",key="tracker"}
local function install(C,ctx)
    ObjectiveTrackerFrame.visible=false
    local holder=C.native(UIParent,"Frame",700,505,260,350)
    local header=C.native(holder,"Frame",700,663.5,244,27)
    ctx.layout={owner="flareui",state="open",style="fixture",holder=holder,header=header,
        clear=true,leftSpace=60,rightSpace=60}
    ctx.reads=0
    ctx.source={
        read=function() ctx.reads=ctx.reads+1; return ctx.layout end,
        subscribe=function(listener)
            assert(not ctx.notify)
            ctx.notify=listener
            return function() ctx.notify=nil end
        end,
        contacts={fixture={minWidth=180,maxWidth=500,left=8,right=8,top=3,height=27}},
    }
    C.event("ADDON_LOADED","FlareUI")
end

function spec.connect(C,ctx)
    local adapter=assert(C.addons[spec.package],"FlareUI sibling not recovered")
    assert(adapter.install(ctx.source))
    return adapter
end

function spec.open(order,options)
    local C=dofile("tests/client.lua")
    local groups=dofile("tests/fixtures/native_flight_fixture.lua")(nil,options.materials)
    dofile("tests/fixtures/tracker_fixture.lua")(C,5320671)
    local ctx={}
    C.installed[spec.package]=true
    -- Suppress automatic loading so both orders exercise the discovery path.
    C.skipLoadWith=true
    C.installed.FlareUI=order~="absent"
    SkycoatDB=options.saved
    if order=="early" then install(C,ctx) end
    if options.beforeLoad then options.beforeLoad(C) end
    local A=C.load()
    C.loadAddon("Skycoat_Palettes")
    if order=="early" and not options.measureOnly then spec.connect(C,ctx) end
    return C,A,groups,ctx
end

function spec.load(C,guard,ctx)
    guard.host(install,C,ctx)
    guard.checkpoint(ctx.layout.holder)
    spec.connect(C,ctx)
end

function spec.absent(C,driver)
    assert(not C.loadRequests[spec.package])
    if not C.installed.FlareUI then assert(not C.addonQueries.FlareUI) end
    assert(driver:boundLayout("tracker")=="UI-QuestTracker-Primary-Objective-Header")
end

function spec.active(C,driver,alternate)
    local view=driver:boundPlayback("tracker")
    assert(view and driver:boundLayout("tracker")=="FlareUI-Tracker")
    assert(view.frame:GetParent():GetWidth()==(alternate and 484 or 244))
end

function spec.switch(C,guard,ctx,alternate)
    guard.host(function()
        local w=alternate and 500 or 260
        local layout=ctx.layout
        layout.holder.w,layout.header.w=w,w-16
        ctx.notify()
    end)
end

function spec.remove(C)
    C.addons[spec.package].unregister()
end

return spec
