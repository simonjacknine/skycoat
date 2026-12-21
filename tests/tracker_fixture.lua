-- Native primary objective header, with the selected atlas sheet.
return function(C,file)
    local owner = ObjectiveTrackerFrame
    local header, art = owner.Header, owner.Header.Background
    local layout = "UI-QuestTracker-Primary-Objective-Header"
    local metadata={width=300,height=40,file=file}
    local getInfo=C_Texture.GetAtlasInfo
    C_Texture.GetAtlasInfo=function(name)
        if name:lower()==layout:lower() then return metadata end
        return getInfo(name)
    end
    local minimize, label = header.MinimizeButton, header.Text
    header.FilterButton=C.native(header,"Button",0,0,18,19)
    local filter=header.FilterButton
    filter.visible=false
    minimize.x,minimize.y,minimize.w,minimize.h=header.x+120,header.y,18,19
    filter.x,filter.y=minimize.x-20,minimize.y
    label.x,label.y,label.w=header.x-19,header.y,208
    local function anchors(region,...)
        region.point={...}
        function region:GetNumPoints() return 1 end
        function region:GetPoint() return unpack(self.point) end
        function region:SetPoint(...) self.point={...} end
    end
    anchors(label,"LEFT",header,"LEFT",7,0)
    anchors(minimize,"RIGHT",header,"RIGHT",-1,0)
    anchors(filter,"RIGHT",minimize,"LEFT",-2,0)
    anchors(art,"CENTER",header,"CENTER",0,0)
    function art:GetTextureFileID() return metadata.file end
    function art:GetNumMaskTextures() return self.mask and 1 or 0 end
    function art:GetTexCoord() return unpack(self.uv or {0,0,0,1,1,0,1,1}) end
    function art:GetVertexOffset() return self.stretch or 0, 0 end
    function art:GetRotation() return self.rotation or 0 end
    function art:SetAtlas(value) self.atlas=value end
    function art:SetAlpha(value) self.alpha=value end
    function art:AddMaskTexture(value) self.mask=value end
    function art:RemoveMaskTexture() self.mask=nil end
    function header:SetShown(value) self.visible=value end
    function owner:SetHeight(value) self.h=value end
    return layout,metadata
end
