return function(seed,withRing,withTarget,options)
    options=options or {}
    local C=dofile("tests/client.lua")
    local groups=dofile("tests/fixtures/native_flight_fixture.lua")(nil,options.materials)
    local units=dofile("tests/fixtures/unit_fixture.lua")(C)
    local counts
    if withTarget then
        local _,stats=dofile("tests/fixtures/target_frame_fixture.lua")(units,8036209)
        counts=stats
        local ctx=units.target.TargetFrameContent.TargetFrameContentContextual
        function ctx.Auras:SetSize(w,h) self.w,self.h=w,h end
        function units.target.spellbar:SetShown(value) self.visible=value end
        function units.target.totFrame:SetShown(value) self.visible=value end
    end
    if withRing then
        for _,r in ipairs({MinimapCluster.MinimapContainer,MinimapBackdrop,MinimapCompassTexture,MinimapCompassTextureUnderlay}) do
            r.w,r.h=253,253
        end
        -- Forever 71346, Camelot/MinimapZoneTextButton.xml. Independent
        -- header scale, 30 units between its top and the compass top.
        local header=C.native(MinimapCluster,"Button",250,395,152,23)
        MinimapCluster.ZoneTextButton=header
        header.StateTexture=C.native(header,"Texture",250,395,152,23,"ui-hud-minimap-header-button")
        MinimapZoneText=C.native(header,"FontString",237,394,110,12)
        function header:GetNumPoints() return 1 end
        function header:GetPoint() return self.point or "TOP",MinimapCluster,"TOP",10,0 end
        function MinimapZoneText:GetNumPoints() return 1 end
        function MinimapZoneText:GetPoint() return "LEFT",header,"LEFT",8,-1 end
    end
    local atlas="UI-HUD-UnitFrame-Player-PortraitOn"
    local getAtlas=C_Texture.GetAtlasInfo
    C_Texture.GetAtlasInfo=function(name)
        if name:lower()==atlas:lower() then return {width=198,height=71} end
        if withRing and name:lower()=="ui-hud-minimap-frame" then return {width=253,height=253} end
        if withRing and name:lower()=="ui-hud-minimap-header-button" then return {width=152,height=23} end
        return getAtlas(name)
    end
    SkycoatDB=options.saved or {player=true,minimap=withRing,target=withTarget,effekt=2,seed=seed,seedRandom=false}
    if options.beforeLoad then options.beforeLoad(C) end
    local A=C.load(options.beforeLogin)
    C.loadAddon("Skycoat_Palettes")
    return C,A,groups,counts
end
