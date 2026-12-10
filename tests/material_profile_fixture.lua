-- Supply one subscribed frame for tests of the live and preview clocks.
-- These tests use the shared weather model through the normal addon driver.
return function(A)
    A.registerWeatherTarget("minimap", function()
        return "clock-fixture", MinimapBackdrop, MinimapCompassTexture, 215, 226
    end)
    A.registerWeatherProfile("minimap", "clock-fixture", {
        width=215, height=226, layers={{
            class="snow", point="TOP", relativePoint="TOP", x=0, y=0, width=30, height=6,
            phases={"Interface\\AddOns\\Skycoat\\Media\\OverBank1.tga"},
        }},
    })
end
