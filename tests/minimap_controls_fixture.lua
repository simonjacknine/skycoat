-- The 71346 Studio capture uses the top left of each StateTexture.
return function(C)
    local function button(parent,kind,x,y,h,suffix)
        local b=C.native(parent,kind,x,y,23,h)
        b.StateTexture=C.native(b,"Texture",x,y,23,h,"ui-hud-minimap-"..suffix)
        return b
    end
    local tracking=C.native(MinimapCluster,"Frame",165.5,395,17,17)
    MinimapCluster.Tracking=tracking
    tracking.Button=button(tracking,"DropdownButton",165.5,395,23,"tracking-button")
    GameTimeFrame=button(MinimapCluster,"Button",333.5,395,23,"calendar-button")
    AddonCompartmentFrame=button(MinimapCluster,"DropdownButton",332.5,373.5,22,"addon-indicator")
    return {minimapTracking=tracking.Button,minimapCalendar=GameTimeFrame,minimapAddons=AddonCompartmentFrame}
end
