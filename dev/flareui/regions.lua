-- Minimal, unsnapped UI coordinates for the layout excerpts used by this probe.
-- Each GetRect returns values in the queried region's own coordinate system.
return function()
    local widget=setmetatable({},getmetatable(UIParent))
    widget.__index=widget
    local function frame(parent,width,height,left,top,scale)
        -- World entry may reparent the Skycoat button to a measured minimap.
        local f=setmetatable({parent=parent,w=width,h=height,points={},children={},scale=scale or 1},widget)
        if left or top then f:SetPoint("TOPLEFT",(left or 0)/f.scale,-(top or 0)/f.scale) end
        return f
    end
    function widget:GetScale() return self.scale end
    function widget:GetEffectiveScale() return self.scale*self.parent:GetEffectiveScale() end
    function widget:SetScale(s) assert(s>0); self.scale=s end
    function widget:SetSize(w,h) self.w,self.h=w,h end
    function widget:SetWidth(w) self.w=w end
    function widget:SetHeight(h) self.h=h end
    function widget:SetPoint(point,relative,target,x,y)
        if type(relative)=="number" then x,y,relative,target=relative,target,nil,nil
        elseif type(target)=="number" then x,y,target=target,x,nil end
        local spec={point,relative or self.parent,target or point,x or 0,y or 0}
        for i,p in ipairs(self.points) do
            if p[1]==point then self.points[i]=spec; return end
        end
        self.points[#self.points+1]=spec
    end
    function widget:SetAllPoints(target)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT",target)
        self:SetPoint("BOTTOMRIGHT",target)
    end
    function widget:ClearAllPoints() self.points={} end
    function widget:GetNumPoints() return #self.points end
    function widget:GetPoint(i) return unpack(self.points[i or 1] or {}) end

    local points={TOPLEFT={0,1},TOP={.5,1},TOPRIGHT={1,1},LEFT={0,.5},CENTER={.5,.5},
        RIGHT={1,.5},BOTTOMLEFT={0,0},BOTTOM={.5,0},BOTTOMRIGHT={1,0}}
    local function axis(positions,size)
        if positions[0] and positions[1] then return positions[0],positions[1]-positions[0] end
        assert(size,"missing extent or opposing anchors")
        if positions[0] then return positions[0],size end
        if positions[1] then return positions[1]-size,size end
        return assert(positions[.5],"missing frame anchor")-size/2,size
    end
    function widget:GetRect()
        local xs,ys={},{}
        for _,p in ipairs(self.points) do
            local own,host,target=points[p[1]],p[2],points[p[3]]
            local l,b,w,h=host:GetRect()
            local ratio=host:GetEffectiveScale()/self:GetEffectiveScale()
            xs[own[1]]=(l+target[1]*w)*ratio+p[4]
            ys[own[2]]=(b+target[2]*h)*ratio+p[5]
        end
        local l,w=axis(xs,self.w)
        local b,h=axis(ys,self.h)
        return l,b,w,h
    end
    function widget:GetSize()
        if #self.points<2 then return self.w,self.h end
        local _,_,w,h=self:GetRect()
        return w,h
    end
    function widget:GetWidth() return (self:GetSize()) end
    function widget:GetHeight() return select(2,self:GetSize()) end
    function widget:GetLeft() return (self:GetRect()) end
    function widget:GetBottom() local _,b=self:GetRect(); return b end
    function widget:GetTop() local _,b,_,h=self:GetRect(); return b+h end
    function widget:GetRight() local l,_,w=self:GetRect(); return l+w end
    function widget:GetCenter() local l,b,w,h=self:GetRect(); return l+w/2,b+h/2 end
    function widget:Show() self.visible=true end
    function widget:Hide() self.visible=false end
    function widget:SetShown(shown) self.visible=not not shown end
    function widget:SetAlpha(alpha) self.alpha=alpha end
    function widget:SetFrameLevel(level) self.level=level end
    function widget:SetFrameStrata(strata) self.strata=strata end
    function widget:SetText(text) self.text=text end
    function widget:GetStringWidth() return assert(self.w,"supply a text metric") end
    function widget:CreateTexture()
        local region=frame(self)
        region.objectType="Texture"
        return region
    end
    function widget:CreateFontString()
        local region=frame(self)
        region.objectType="FontString"
        return region
    end
    function widget:SetAtlas(atlas) self.atlas=atlas end
    function widget:GetVerticalScroll() return 0 end
    -- Explicitly model geometry only. Missing methods fail rather than
    -- implicitly pretending that a new layout dependency is supported.
    local function noop() end
    for _,key in ipairs({"SetTexture","SetTexCoord","SetColorTexture","SetSnapToPixelGrid",
        "SetTexelSnappingBias","SetDesaturated","SetVertexColor","HookScript","SetScript",
        "RegisterForClicks","SetClampedToScreen","EnableMouse","EnableMouseWheel","SetScrollChild"}) do
        widget[key]=noop
    end
    return frame
end
