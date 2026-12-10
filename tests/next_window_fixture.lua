-- QuestTargets 1.9.1 DefaultPanelFlatTemplate window and its metal NineSlice.
return function(component)
    local window = component(UIParent, "Frame", 850, 700, 282, 354)
    QuestTargetsFrame = window
    function QuestTargets_ToggleTargetTracker() error("Skycoat should observe the window") end
    local slice = component(window, "Frame", 850, 700, 282, 354)
    window.NineSlice = slice
    local topAtlas = "_UI-Frame-Metal-EdgeTop"
    slice.TopEdge = component(slice, "Texture", 847, 845.5, 102, 95, topAtlas)
    slice.BottomEdge = component(slice, "Texture", 847, 565, 102, 100, "_UI-Frame-Metal-EdgeBottom")
    slice.LeftEdge = component(slice, "Texture", 748.5, 706.5, 95, 183, "!UI-Frame-Metal-EdgeLeft")
    slice.RightEdge = component(slice, "Texture", 945.5, 706.5, 95, 183, "!UI-Frame-Metal-EdgeRight")
    slice.TopLeftCorner = component(slice,"Texture",748.5,845.5,95,95,"UI-Frame-Metal-CornerTopLeft")
    slice.TopRightCorner = component(slice,"Texture",945.5,845.5,95,95,"UI-Frame-Metal-CornerTopRight")
    slice.BottomLeftCorner = component(slice,"Texture",748.5,565,95,100,"UI-Frame-Metal-CornerBottomLeft")
    slice.BottomRightCorner = component(slice,"Texture",945.5,565,95,100,"UI-Frame-Metal-CornerBottomRight")
    for field,t in pairs(slice) do
        if type(t)=="table" and t.atlas then
            local horizontal=field=="TopEdge" or field=="BottomEdge"
            local vertical=field=="LeftEdge" or field=="RightEdge"
            t.file=horizontal and 8069118 or vertical and 8069114 or 8069116
            function t:GetTextureFileID() return self.file end
            function t:GetTexCoord() return 0,0,0,1,1,0,1,1 end
            function t:GetHorizTile() return horizontal end
            function t:GetVertTile() return vertical end
        end
    end
    window.Bg = component(window, "Frame", 852, 691, 274, 332)
    window.TitleContainer = component(window, "Frame", 853, 866, 228, 20)
    local close = component(window, "Button", 975, 866, 20, 20)
    local row = component(window, "Button", 838, 799, 238, 20)
    QuestTargetsTarget1 = row
    return window, slice, close, row
end
