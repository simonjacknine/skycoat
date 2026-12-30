-- Native C60 geometry shared by the adapter tests and the Winter testbuild.
return function(units,file)
    local owner = units.target
    local container = owner.TargetFrameContainer
    local art, dragon = container.FrameTexture, container.BossPortraitFrameTexture
    local portrait, mask = container.Portrait, container.PortraitMask
    local normal = "UI-HUD-UnitFrame-Target-PortraitOn"
    local classic = normal.."-C60"
    local rare = "UI-HUD-UnitFrame-Target-Rare-PortraitOn"
    local silver = "-Boss-Rare-Silver-Winged"
    local metadata = {
        [normal]={width=194,height=68,file=file or 8036204},
        [rare]={width=192,height=67,file=4631591},
        [normal.."-Boss-Gold"]={width=100,height=100,file=8244541},
        [normal.."-Boss-Gold-Winged"]={width=110,height=90,file=8244541},
        [normal..silver]={width=110,height=89,file=8244541},
    }
    local getInfo = C_Texture.GetAtlasInfo
    C_Texture.GetAtlasInfo = function(name) return metadata[name] or getInfo(name) end
    function hooksecurefunc(object, method, callback)
        local original = object[method]
        object[method] = function(...) original(...); callback(...) end
    end
    local counts={reads=0,scans=0}
    for _, region in ipairs({owner,container,art,dragon,portrait,mask,container.Flash}) do
        region.GetChildren = function() counts.scans=counts.scans+1; error("target child scan") end
        region.GetRegions = region.GetChildren
        function region:GetNumPoints() return #(self.points or {}) end
        function region:GetPoint(i) return unpack(self.points[i]) end
        function region:SetPoint(...) self.points={{...}} end
        function region:SetShown(value) self.visible=value end
        function region:SetAlpha(value) self.alpha=value end
    end
    for _, texture in ipairs({art,dragon,mask,portrait}) do
        function texture:GetTextureFileID() return metadata[self.atlas] and metadata[self.atlas].file end
        function texture:GetVertexOffset() return self.stretch or 0, 0 end
        function texture:GetRotation() return self.rotation or 0 end
        function texture:GetTexCoord() return unpack(self.uv or {0,0,0,1,1,0,1,1}) end
        function texture:GetNumMaskTextures() return self.mask and 1 or 0 end
        function texture:GetMaskTexture(i) if i==1 then return self.mask end end
        function texture:SetAtlas(value) self.atlas=value end
        function texture:AddMaskTexture(value) self.mask=value end
        function texture:RemoveMaskTexture() self.mask=nil end
    end
    container.points={{"TOPLEFT",owner,"TOPLEFT",0,0},{"BOTTOMRIGHT",owner,"BOTTOMRIGHT",0,0}}
    portrait:SetPoint("TOPRIGHT",container,"TOPRIGHT",-26,-19)
    portrait.mask = mask
    mask.points={{"TOPLEFT",portrait,"TOPLEFT",0,-1},{"BOTTOMRIGHT",portrait,"BOTTOMRIGHT",-1,0}}
    mask.x,mask.y,mask.w,mask.h = portrait.x-.5,portrait.y-.5,57,57
    art:SetPoint("CENTER",container,"CENTER",0,0)
    dragon:SetPoint("TOPRIGHT",container,"TOPRIGHT",0,1)
    local getRect=art.GetRect
    function art:GetRect() counts.reads=counts.reads+1; return getRect(self) end
    return metadata,counts
end
