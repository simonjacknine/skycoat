return function(C)
    local function utility(name,first,last,w,h,fw,lw)
        local bar=C.native(UIParent,"Frame",500,100,w,h)
        _G[name]=bar
        bar.isHorizontal=true
        bar.BorderArt=C.native(bar,"Texture",500,100,w+10,h+11,"UI-HUD-ActionBar-Frame")
        _G[first]=C.native(bar,"Button",500-w/2+fw/2,100,fw,h)
        _G[last]=C.native(bar,"Button",500+w/2-lw/2,100,lw,h)
    end
    utility("MicroMenu","CharacterMicroButton","MainMenuMicroButton",302,40,32,32)
    utility("BagsBar","KeyRingButton","MainMenuBarBackpackButton",315,45,33,45)
end
