local packageName,adapter=...

adapter.unregister,adapter.failure=SkycoatWeatherProfiles.RegisterIntegration("GenericTest",{
    apiVersion=1,kind="generic",package=packageName,addon="RectUI",
    resolveSurfaces=function()
        return {{
            id="player",preset="rect_3slice_pixelborder",
            getFrame=function() return RectUI.Player end,
        }}
    end,
    bindInvalidation=function(invalidate,watch)
        watch(RectUI.Player,"layout",function() invalidate("player") end)
    end,
})
