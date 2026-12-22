return function(setupOnly, materials)
    local groups = {}
    local function animation()
        return {SetOrder=function(self, order) self.order=order end,
            SetTarget=function(self,target) self.target=target end,
            SetDuration=function(self, v) self.duration=v end, SetStartDelay=function(self,v) self.delay=v end,
            SetOffset=function(self,x,y) self.x,self.y=x,y end,
            SetFromAlpha=function(self,v) self.start=v end, SetToAlpha=function(self,v) self.finish=v end,
            SetSmoothing=function(self,v) self.smoothing=v end,
            SetFlipBookRows=function(self,v) self.rows=v end,
            SetFlipBookColumns=function(self,v) self.columns=v end,
            SetFlipBookFrames=function(self,v) self.frames=v end}
    end
    local function newGroup(texture)
        local group = {texture=texture, plays=0, starts=0, scripts={}}
        function group:CreateAnimation(kind) self[kind]=animation(); return self[kind] end
        function group:SetLooping(mode) self.looping=mode end
        function group:SetScript(k, f) self.scripts[k]=f end
        function group:SetAnimationSpeedMultiplier(v) self.rate=v end
        function group:IsReverse() return self.reverse==true end
        function group:Play(reverse,offset)
            if not self.playing and not self.paused then self.starts=self.starts+1 end
            self.reverse,self.offset,self.playRate=reverse==true,offset,self.rate
            self.plays,self.playing,self.paused=self.plays+1,true,false
        end
        function group:Stop() self.playing,self.paused=false,false end
        function group:Pause() self.playing,self.paused=false,true end
        groups[#groups+1]=group
        return group
    end
    local makeFrame = CreateFrame
    function CreateFrame(...)
        local frame = makeFrame(...)
        if frame.setup~=setupOnly then return frame end
        if materials then frame.CreateAnimationGroup=newGroup end
        local make = frame.CreateTexture
        function frame:CreateTexture(...)
            local texture = make(self,...)
            texture.CreateAnimationGroup = newGroup
            if materials then
                function texture:IsObjectLoaded() return not materials.cold[self.path] end
            end
            return texture
        end
        return frame
    end

    return groups
end
