return function(seed)
    local C=dofile("tests/client.lua")
    local groups=dofile("tests/native_flight_fixture.lua")()
    local create,region,bounds,reads=dofile("tests/chat_fixture.lua")(C)
    local primary=create(1,true)
    local log,rail=create(2,true)
    local floating=create(10,false)
    log.CombatLogQuickButtonFrame=region(ChatFrame2Tab,"Frame")
    bounds(log.CombatLogQuickButtonFrame,100,223,438,24)
    bounds(log.Background,98,94,447,153)
    bounds(rail,533,98,16,145)
    primary:layout(100,100,430,170)
    floating:layout(610,160,310,240)
    GENERAL_CHAT_DOCK.selected=primary
    SkycoatDB={minimap=false,tracker=false,player=false,target=false,actionbar=false,xp=false,
        chat=true,next=false,nextbar=false,effekt=2,seed=seed,seedRandom=false}
    local A=C.load()
    C.loadAddon("Skycoat_Palettes")
    function C.chatPanel(owner)
        for _,f in ipairs(C.frames) do
            if f.parent==owner and f.anchor==_G[owner:GetName().."RightTexture"] then return f end
        end
        error("no overlay for "..owner:GetName())
    end
    function C.focus(owner,on)
        local edit=owner.editBox
        edit.visible,edit.focus=on,on
        edit:fire(on and "OnEditFocusGained" or "OnEditFocusLost")
        C.advance(0)
    end
    return C,A,groups,reads,bounds
end
