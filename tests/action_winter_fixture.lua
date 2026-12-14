-- Native Forever holders and atlases. Only the game is simulated. Both
-- addons load through their TOCs and install the real adapters and artwork.
return function(seed,left,right)
    local C=dofile("tests/client.lua")
    local groups=dofile("tests/native_flight_fixture.lua")()
    local create=CreateFrame
    function CreateFrame(...)
        local f=create(...)
        local texture=f.CreateTexture
        function f:CreateTexture(...)
            local t=texture(self,...)
            local position=t.SetPoint
            function t:SetPoint(point,host,relative,x,y)
                self.point,self.relative=point,relative
                position(self,point,host,relative,x,y)
            end
            return t
        end
        return f
    end
    local fixture=dofile("tests/action_fixture.lua")(C)
    local bar=fixture.bar
    function bar.BorderArt:GetTexCoord() return 0,0,0,1,1,0,1,1 end
    for _,cap in ipairs({bar.EndCaps.LeftEndCap,bar.EndCaps.RightEndCap}) do
        function cap.Texture:GetTextureFileID() return 7948328 end
        function cap.Texture:GetNumPoints() return 0 end
        function cap.Texture:GetNumMaskTextures() return 0 end
        function cap.Texture:GetVertexOffset() return 0,0 end
        function cap.Texture:GetTexCoord() return 0,0,0,1,1,0,1,1 end
    end
    local names={"MultiBarBottomLeft","MultiBarBottomRight","MultiBarRight","MultiBarLeft","MultiBar5","MultiBar6","MultiBar7"}
    local values,callbacks={},{}
    for i,name in ipairs(names) do
        local b=C.native(UIParent,"Frame",100*i,70,562,45)
        b.isNormalBar,b.isHorizontal=true,true
        b.buttonTemplate="MultiBar"..i.."ButtonTemplate"
        b.numButtons,b.numButtonsShowable,b.numRows,b.buttonPadding=12,12,1,2
        b.visible=(i==1 and left~=false) or (i==2 and right~=false)
        values["PROXY_SHOW_ACTIONBAR_"..(i+1)]=b.visible
        b.hooks={}
        function b:HookScript(event,fn) self.hooks[event]=fn end
        function b:SetShown(on)
            if self.visible==on then return end
            self.visible=on
            local hook=self.hooks[on and "OnShow" or "OnHide"]
            if hook then hook(self) end
        end
        _G[name]=b
    end
    function Settings.GetValue(variable) return values[variable]==true end
    function Settings.SetOnValueChangedCallback(variable,callback) callbacks[variable]=callback end
    function C.setActionBar(n,enabled)
        local key="PROXY_SHOW_ACTIONBAR_"..n
        values[key]=enabled
        _G[names[n-1]]:SetShown(enabled)
        if callbacks[key] then callbacks[key](nil,nil,enabled) end
    end
    local xp="UI-HUD-ExperienceBar-Frame"
    local getAtlas=C_Texture.GetAtlasInfo
    function C_Texture.GetAtlasInfo(name)
        if name==xp then return {width=1020,height=13,file=8143695} end
        return getAtlas(name)
    end
    STATUS_BAR_CONTAINER_WIDTH,STATUS_BAR_CONTAINER_HEIGHT,STATUS_BAR_SIZE_ADJUSTMENT=1192,17,3
    StatusTrackingBarInfo={BarsEnum={Experience=4}}
    local container=C.native(UIParent,"Frame",650,50,1192,17)
    container.BarFrameTexture=C.native(container,"Texture",650,50,1020,13,xp)
    local track=C.native(container,"Frame",649.5,50.5,1189,14)
    track.isExpBar,track.barIndex=true,4
    container.bars={[4]=track}
    function container:GetShownBar() return track end
    MainStatusTrackingBarContainer=container
    SkycoatDB={minimap=false,tracker=false,player=false,target=false,actionbar=true,xp=true,
        next=false,nextbar=false,effekt=3,seed=seed,seedRandom=false}
    local A=C.load()
    C.loadAddon("Skycoat_Palettes")
    function C.setActionCap(side,figure,file)
        local art=bar.EndCaps[side.."EndCap"].Texture
        art.atlas="UI-HUD-ActionBar-"..figure.."-"..side
        function art:GetTextureFileID() return file end
        C.layout("UI_SCALE_CHANGED")
    end
    -- EditModeManager positions RightBar1 first, then RightBar2 to its left.
    function C.verticalBars(pair,scale)
        local right=UIParent.w-5
        for i,b in ipairs({MultiBarRight,MultiBarLeft}) do
            b.isHorizontal=false
            C.setActionBar(i+3,i==1 or pair)
            b.scale,b.w,b.h=scale or 1,45,562
            b.x,b.y=right-b.w/2,UIParent.h/2-77
            right=right-b.w-5
        end
        C.layout("UI_SCALE_CHANGED")
    end
    function C.actionPanels()
        local panels={}
        for _,key in ipairs({"actionbar","actionbar2","actionbar3","actionbar4","actionbar5","xp","actioncapleft","actioncapright"}) do
            local host,anchor=A.resolveWeatherProfile(key)
            for _,frame in ipairs(C.frames) do
                local parent=A.actionBarNames[key] and UIParent or host
                if host and frame.anchor==anchor and frame.parent==parent then panels[key]=frame end
            end
        end
        return panels
    end
    return C,A,groups,fixture
end
