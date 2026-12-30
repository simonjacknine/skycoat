local packageName, A = ...
local bbf = A.bbf

A.unregister, A.failure = SkycoatWeatherProfiles.RegisterIntegration("BetterBlizzFrames", {
    apiVersion=1, kind="hero", addon="BetterBlizzFrames", package=packageName,
    requiresPalettes=true, palettes=A.preparePalettes,
    resolveSurfaces=function()
        return {bbf.playerSurface, bbf.targetSurface, bbf.mapSurface, bbf.headerSurface}
    end,
    bindInvalidation=function(invalidate, watch)
        bbf.bindUnits(invalidate, watch)
        bbf.bindMap(invalidate, watch)
        return function()
            bbf.clearCache()
            bbf.clearMap()
        end
    end,
    command="bbf", help="Inspect BetterBlizzFrames player and target artwork.", report=bbf.report,
})
