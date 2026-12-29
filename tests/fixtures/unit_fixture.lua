-- Opt-in native geometry for Forever 1.60.1.71139. The regions created by
-- tests/client.lua expose no setters for the addon to call.
return function(C)
    local fixtures,regions={},{}
    local function install(key,x,y)
        local player=key=="player"
        local prefix=player and "PlayerFrame" or "TargetFrame"
        local owner=C.native(UIParent,"Button",x,y,232,100)
        owner.unit=key
        _G[prefix]=owner
        fixtures[key]=owner
        local list={owner}
        regions[key]=list
        -- Positions below are relative to the unit's center (positive Y up).
        local function put(parent,name,kind,cx,cy,w,h,atlas,hidden)
            local storageType=(kind=="StatusBar" or kind=="AuraContainer") and "Frame" or kind
            local obj=C.native(parent,storageType,x+cx,y+cy,w,h,atlas)
            obj.objectType=kind
            obj.visible=not hidden
            if name then parent[name]=obj end
            list[#list+1]=obj
            return obj
        end
        local function frame(parent,name)
            return put(parent,name,"Frame",0,0,232,100)
        end
        -- Mainline/PlayerFrame.xml:13-104,317-390 and
        -- Mainline/TargetFrame.xml:52-128,257-335.
        local container=frame(owner,prefix.."Container")
        local content=frame(owner,prefix.."Content")
        local main=frame(content,prefix.."ContentMain")
        local ctx=frame(content,prefix.."ContentContextual")
        local base="UI-HUD-UnitFrame-"..(player and "Player" or "Target").."-PortraitOn"
        local aw,ah=player and 198 or 194,player and 71 or 68
        local art=put(container,"FrameTexture","Texture",0,0,aw,ah,base)
        function art:GetTexCoord() return unpack(self.uv or {0,0,0,1,1,0,1,1}) end
        function art:GetRotation() return self.rotation or 0 end
        local px,py,ps=player and -62 or 61,player and 1 or 2,player and 60 or 58
        put(container,player and "PlayerPortrait" or "Portrait","Texture",px,py,ps,ps)
        put(container,player and "PlayerPortraitMask" or "PortraitMask","MaskTexture",px,py,ps,ps,
            player and "UI-HUD-UnitFrame-Player-Portrait-Mask" or "CircleMask")
        put(container,player and "FrameFlash" or "Flash","Texture",0,0,aw,ah,base.."-InCombat",true)
        local levelX=player and -83.5 or 83.5
        put(main,"LevelBackgroundCircle","Texture",levelX,-23.5,39,39,"UI-HUD-UnitFrame-SmallCircle")
        put(main,not player and "LevelText" or nil,"FontString",levelX,-24,18,12)
        if player then PlayerLevelText=list[#list] end
        local health,mana
        if player then
            -- Camelot/PlayerFrame.lua:9-18,50-54,75-101 overrides Mainline.
            PlayerName=put(main,nil,"FontString",33,13,116,12)
            put(container,"VehicleFrameTexture","Texture",-2,0,198,71,base.."-Vehicle",true)
            put(container,"AlternatePowerFrameTexture","Texture",0,-1.5,198,74,base.."-ClassResource",true)
            put(main,"StatusTexture","Texture",-1,0.5,196,71,base.."-Status",true)
            put(main,"PvpBackgroundIcon","Texture",-94,-26,24,24,nil,true)
            local hit=frame(main,"HitIndicator")
            put(hit,"HitText","FontString",-62,0,32,14,nil,true)
            health=put(main,"HealthBarsContainer","Frame",33,-3.5,124,15)
            put(health,"HealthBar","StatusBar",33,-3,124,20)
            local manaArea=frame(main,"ManaBarArea")
            mana=put(manaArea,"ManaBar","StatusBar",33,-16,124,10)
            put(main,"AlternatePowerBarArea","Frame",0,0,232,100,nil,true)
            put(ctx,"PlayerPortraitCornerIcon","Texture",-46,-15,23,23,base.."-CornerEmbellishment")
            put(ctx,"AttackIcon","Texture",-42,-20,16,16,nil,true)
            put(ctx,"LeaderIcon","Texture",-20,30,20,20,nil,true)
            put(ctx,"GroupIndicator","Frame",75,29,38,16,nil,true)
            local rest=put(ctx,"PlayerRestLoop","Frame",-42,34,20,20,nil,true)
            put(rest,"RestTexture","Texture",-42,34,30,30)
            PlayerBottomManagedFrameContainer=put(owner,nil,"Frame",30,-25.5,160,1)
            put(PlayerBottomManagedFrameContainer,"BottomManagedLayoutContainer","Frame",30,-25.5,160,1)
            PetFrame=put(owner,nil,"Button",-35,-70,120,49,nil,true)
        else
            -- Camelot/TargetFrame.lua:13-43,71-85,101-117.
            put(main,"ReputationColor","Texture",-33.5,15,135,18,base.."-Type")
            put(main,"Name","FontString",-33.5,14,117,12)
            health=put(main,"HealthBarsContainer","Frame",-32,-1.5,126,15)
            put(health,"HealthBar","StatusBar",-32,-1,126,20)
            mana=put(main,"ManaBar","StatusBar",-32,-15,134,10)
            put(container,"BossPortraitFrameTexture","Texture",66,1,100,100,base.."-Boss-Gold",true)
            put(ctx,"NumericalThreat","Frame",-33.5,33,49,18,nil,true)
            put(ctx,"PvpBackgroundIcon","Texture",92,-27,24,24,nil,true)
            put(ctx,"HighLevelTexture","Texture",levelX,-23.5,18,18,nil,true)
            put(ctx,"RaidTargetIcon","Texture",61,31,26,26,nil,true)
            put(ctx,"LeaderIcon","Texture",22,32,18,20,nil,true)
            put(ctx,"BossIcon","Texture",61,-27,26,26,nil,true)
            put(ctx,"QuestIcon","Texture",61,-27,24,24,nil,true)
            local ping=put(ctx,"PingIconFrame","Frame",89,19,30,30)
            put(ping,"IconFrame","Frame",89,19,30,30,nil,true)
            -- Mainline/TargetFrame.lua:535-558; the reset in
            -- Shared/TargetFrameAuraContainer.lua:336-339 gives the empty
            -- container a 1 x 1 public rectangle.
            local auras=put(ctx,"Auras","AuraContainer",-91.5,-25.5,1,1)
            auras.point={"TOPLEFT",art,"BOTTOMLEFT",5,9}
            function auras:GetPoint() return unpack(self.point) end
            function auras:GetNumPoints() return 1 end
            local tot=put(owner,"totFrame","Button",68,-64.5,120,49,nil,true)
            TargetFrameToT=tot
            put(tot,"Portrait","Texture",31.5,-63.5,37,37)
            put(tot,"Name","FontString",86,-51,68,10)
            put(tot,"HealthBar","StatusBar",88,-63,70,11)
            put(tot,"ManaBar","StatusBar",89,-73,78,7)
            put(tot,"FrameTexture","Texture",68,-64.5,120,49,"UI-HUD-UnitFrame-TargetofTarget-PortraitOn")
            ComboFrame=put(owner,nil,"Frame",63,4,1,1,nil,true)
            ComboFrame.ComboPoints={}
            for i=1,5 do
                local a=math.rad(-10+(i-1)*21)
                ComboFrame.ComboPoints[i]=put(ComboFrame,nil,"Frame",63+66*math.cos(a),4+66*math.sin(a),12,12)
            end
        end
        local hx,hy=health.x-x,health.y-y
        put(health,"HealthBarText","FontString",hx,hy,45,11)
        put(health,"LeftText","FontString",hx-41,hy,25,11,nil,true)
        put(health,"RightText","FontString",hx+41,hy,25,11,nil,true)
        put(mana,"ManaBarText","FontString",mana.x-x,mana.y-y,38,9)
        -- Shared/PlayerFrame.lua:15-47, Mainline/TargetFrame.lua:705-720.
        local cast=put(owner,not player and "spellbar" or nil,"StatusBar",2,-50,150,10,nil,true)
        put(cast,"Icon","Texture",-85,-55,20,20)
        put(cast,"Text","FontString",2,-61,148,14)
        put(cast,"BorderShield","Texture",-80,-57,29,33,nil,true)
        if player then PlayerCastingBarFrame=cast else TargetFrameSpellBar=cast end
    end
    install("player",260,740)
    install("target",540,740)
    C.unitTargetExists=true
    UnitExists=function(key) return key=="player" or key=="target" and C.unitTargetExists end
    function fixtures.move(key,x,y)
        local owner=fixtures[key]
        local dx,dy=x-owner.x,y-owner.y
        for _,obj in ipairs(regions[key]) do obj.x,obj.y=obj.x+dx,obj.y+dy end
    end
    function fixtures.scale(key,k)
        fixtures[key].scale=k
    end
    return fixtures
end
