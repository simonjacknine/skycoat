-- BetterBlizzFrames Forever 2.2.5, healthbarLayouts.lua (SetTargetPlayerArt)
-- and the two native mask anchors in Mainline/TargetFrame.xml.
return function(loaded,options)
    options=options or {}
    PixelUtil={GetPixelToUIUnitFactor=function() return 768/2160 end}
    local C=dofile("tests/client.lua")
    C.disabled.Skycoat_BetterBlizzFrames=options.disabled
    if loaded then C.event("ADDON_LOADED","BetterBlizzFrames") end
    local groups=dofile("tests/fixtures/native_flight_fixture.lua")(nil,options.materials)
    local units=dofile("tests/fixtures/unit_fixture.lua")(C)
    local _,stats=dofile("tests/fixtures/target_frame_fixture.lua")(units)
    local info=C_Texture.GetAtlasInfo
    local player={width=198,height=71,file=123456,
        leftTexCoord=.125,rightTexCoord=.625,topTexCoord=.25,bottomTexCoord=.5}
    C_Texture.GetAtlasInfo=function(name)
        if name=="UI-HUD-UnitFrame-Player-PortraitOn" then return player end
        return info(name)
    end
    local t=TargetFrame.TargetFrameContainer
    local rim,portrait,mask=t.FrameTexture,t.Portrait,t.PortraitMask
    local nativeFile,atlas=rim.GetTextureFileID,rim.atlas
    function rim:GetTextureFileID()
        if self.atlas then return nativeFile(self) end
        if type(self.file)=="number" then return self.file end
    end
    function rim:GetTexture() return self.file end
    function rim:SetTexture(file) self.atlas,self.file=nil,file end
    function rim:SetTexCoord(l,r,u,b) self.uv={l,u,l,b,r,u,r,b} end
    function rim:SetRotation(a) self.rotation=a end
    local p=PlayerFrame.PlayerFrameContainer
    for _,part in ipairs({p.FrameTexture,p.PlayerPortrait,p.PlayerPortraitMask,rim,portrait,mask}) do
        function part:GetVertexColor() return 1,1,1,self.opacity or 1 end
        function part:SetVertexColor(_,_,_,alpha) self.opacity=alpha end
    end
    function p.FrameTexture:SetRoundLayoutToNearestPixel(enabled)
        self.w=enabled and 198.25 or 198
    end
    function p.PlayerPortrait:SetShown(value) self.visible=value end
    function p.PlayerPortrait:GetNumMaskTextures() return self.mask and 1 or 0 end
    function p.PlayerPortrait:GetMaskTexture() return self.mask end
    p.PlayerPortrait.mask=p.PlayerPortraitMask
    function TargetFrame.spellbar:SetShown(value) self.visible=value end
    local function layout(mode,centered)
        local mirrored=mode~="stock"
        rim.bbfPlayerArt=mirrored or nil
        rim.bbfPixelRounded=mirrored or nil
        if mirrored then
            if mode=="sheet" then
                rim:SetTexture(player.file)
                rim:SetTexCoord(.625,.125,.25,.5)
            else
                rim:SetTexture("Interface\\AddOns\\BetterBlizzFrames\\media\\foreverTextures\\Player-PortraitOn"..mode..".png")
                rim:SetTexCoord(1,0,0,1)
            end
            rim.w,rim.h,rim.x,rim.y=198,71,t.x+1,t.y+2
            rim:SetPoint("CENTER",t,"CENTER",1,2)
            portrait.w,portrait.h,portrait.x,portrait.y=60,60,t.x+62,t.y+3.5
            portrait:SetPoint("TOPRIGHT",t,"TOPRIGHT",-24,-16.5)
        else
            rim:SetAtlas(atlas)
            rim:SetTexCoord(0,1,0,1)
            rim.w,rim.h,rim.x,rim.y=194,68,t.x,t.y
            rim:SetPoint("CENTER",t,"CENTER",0,0)
            portrait.w,portrait.h,portrait.x,portrait.y=58,58,t.x+61,t.y+2
            portrait:SetPoint("TOPRIGHT",t,"TOPRIGHT",-26,-19)
        end
        if centered then
            mask:SetPoint("CENTER",portrait,"CENTER",0,0)
            mask.w,mask.h,mask.x,mask.y=56,56,portrait.x,portrait.y
        else
            mask.points={{"TOPLEFT",portrait,"TOPLEFT",0,-1},{"BOTTOMRIGHT",portrait,"BOTTOMRIGHT",-1,0}}
            mask.w,mask.h,mask.x,mask.y=portrait.w-1,portrait.h-1,portrait.x-.5,portrait.y-.5
        end
    end
    SkycoatDB=options.saved or {effectSetupComplete=true,player=true,target=true,effekt=3,seed=6257,seedRandom=false}
    if options.beforeLoad then options.beforeLoad(C,layout) end
    local A=C.load(options.beforeLogin,options.reload)
    if not options.deferPalettes then C.loadAddon("Skycoat_Palettes") end
    return C,A,t,layout,stats,units,groups
end
