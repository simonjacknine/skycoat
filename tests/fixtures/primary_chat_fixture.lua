-- The main chat remains on screen when its decorative textures fade or
-- the named texture handles are missing. Its scroll controls stay live.
return function(seed)
    local C,A,groups,reads,bounds=dofile("tests/fixtures/chat_winter_fixture.lua")(seed)
    local f=ChatFrame1
    f.AddMessage=DEFAULT_CHAT_FRAME.AddMessage
    DEFAULT_CHAT_FRAME=f
    GENERAL_CHAT_DOCK.primary=f
    f.isStaticDocked=true
    f.ResizeButton.visible=false
    f.Background.alpha=0
    ChatFrame1RightTexture=nil
    ChatFrame1TopTexture=nil
    UIParent.scale=.64
    C.layout("UPDATE_CHAT_WINDOWS")
    C.run(.3,60)
    function C.primaryPanel()
        for _,p in ipairs(C.frames) do
            if p.parent==UIParent and p.anchor==f and #p.textures>0 then return p end
        end
        error("no primary panel: "..tostring(A.chatLayoutStatus.chat))
    end
    return C,A,groups,reads,bounds
end
