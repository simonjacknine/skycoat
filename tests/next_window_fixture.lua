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
    window.Bg = component(window, "Frame", 852, 691, 274, 332)
    window.TitleContainer = component(window, "Frame", 853, 866, 228, 20)
    local close = component(window, "Button", 975, 866, 20, 20)
    local row = component(window, "Button", 838, 799, 238, 20)
    QuestTargetsTarget1 = row
    return window, slice, close, row
end
