-- Synthetic overlays on one reference canvas for the optional in-client test.
local media="Interface\\AddOns\\Skycoat_FractureTest\\Media\\"
local function layer(class,id,offset,dx,dy)
    local prefix=media..id
    local intact,cracked=prefix.."Intact.tga",prefix.."Cracked.tga"
    return {class=class,point="TOP",relativePoint="BOTTOM",x=offset,y=2,width=32,height=16,
        phases={prefix.."Small.tga",intact,cracked},
        fracture={intact=intact,cracked=cracked,texture=prefix.."Fragment.tga",
            rest=prefix.."Rest.tga",after={prefix.."Small.tga",prefix.."Rest.tga"},
            x=dx,y=dy,seconds=.8,fadeSeconds=.22}}
end
SkycoatWeatherProfiles.RegisterProfile("player","UI-HUD-UnitFrame-Player-PortraitOn",{
    width=198,height=71,layers={
        layer("icicle","I04",-45,1,-22),
        layer("iceplate","I05",0,15,-9),
        layer("snowlip","S04",45,-6,-16),
    },
})
