-- The player's separate dragon is mirrored on a self-target.
return function(C)
    local p=PlayerFrame.PlayerFrameContainer
    local t=TargetFrame.TargetFrameContainer
    local boss=t.BossPortraitFrameTexture
    local root="UI-HUD-UnitFrame-Target-PortraitOn-Boss-"
    local d=C.native(p,"Texture",p.x-66,p.y,100,100,root.."Rare-Silver")
    p.PlayerElite=d
    d.points={{"TOPLEFT",p,"TOPLEFT",0,0}}
    for _,k in ipairs({"GetNumPoints","GetPoint","GetVertexOffset","GetNumMaskTextures",
        "GetTextureFileID","SetAtlas","SetPoint","SetAlpha","SetShown"}) do d[k]=boss[k] end
    function d:GetTexCoord() return 1,0,1,1,0,0,0,1 end
    boss.bbfSelfElite=true
    local function mode(name)
        local wing=name=="Gold-Winged"
        d.w,d.h=wing and 110 or 100,wing and 91 or 100
        d.x,d.y=p.x+(wing and -74 or -66),p.y+(wing and -.5 or 0)
        d:SetPoint("TOPLEFT",p,"TOPLEFT",wing and -13 or 0,wing and -5 or 0)
        d:SetAtlas(root..name)
        boss.w,boss.h=d.w,wing and 90 or 100
        boss.x,boss.y=t.x+(wing and 72 or 66),t.y+1
        boss:SetPoint("TOPRIGHT",t,"TOPRIGHT",wing and 11 or 0,wing and -4 or 1)
        boss:SetAtlas(root..name)
        boss:SetShown(true)
        BBF.PlayerElite()
    end
    return mode,d
end
