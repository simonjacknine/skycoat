local _,A=...
local function key(i) return i==1 and "actionbar" or "actionbar"..i end

-- LibActionButton can leave empty buttons shown with zero alpha or expose
-- a temporary drag grid. Only sample artwork, never secure assignments.
local function hasFace(button)
    if not button or button.IsForbidden and button:IsForbidden() then return false end
    local shown,alpha=button:IsShown(),button:GetAlpha()
    if not A.finite(alpha) or alpha<=.002 or issecretvalue and issecretvalue(shown) or not shown then return false end
    local icon=button.icon
    if not icon or not icon.GetTexture then return true end
    local visible=icon:IsShown()
    if issecretvalue and issecretvalue(visible) or not visible then return false end
    local texture=icon:GetTexture()
    return not (issecretvalue and issecretvalue(texture)) and texture~=nil and texture~=0
end

local function sockets(ob,i,settings,sparse)
    local w,h,stride,pad,n=ob.GridSize(settings)
    local corner=ob.FillCorner(settings)
    -- Visible placeholders and frame art both support the whole grid,
    -- including Immersive interiors. Only a bare grid needs icon reads.
    local buttons=sparse and ob.Buttons and ob.Buttons("bar"..i)
    local mask=sparse and 0 or 2^n-1
    if buttons and next(buttons) then
        for j=1,n do
            local ok,filled=pcall(hasFace,buttons[j])
            if ok and filled then mask=mask+2^(j-1) end
        end
    end
    return {horizontal=settings.horizontal~=false,count=n,stride=stride,padding=pad,
        right=corner:find("RIGHT")~=nil,bottom=corner:find("BOTTOM")~=nil,
        icons=mask,support=mask},w,h
end

local function active(ob,i)
    local holder=ob and ob.swapped and not ob.editing and ob.Holder("bar"..i)
    if holder and holder.flareShown~=false and holder.layoutSettings then
        return A.bounds(holder.grid),holder
    end
end

-- FlareUI stores Bar Frame Art inverted. Prefer the setting while the
-- metal texture is being rebuilt. Older layouts can omit the flag.
local function sparse(holder)
    local settings=holder.layoutSettings
    if settings.alwaysShow~=false then return false end
    if settings.hideArt~=nil then return settings.hideArt==true end
    return not A.bounds(holder.borderArt)
end

local function xpBox(s)
    local xp=s.host.XPBar
    if type(xp)=="table" and type(xp.GetFrame)=="function"
        and (not xp.ShouldLoad or type(xp.ShouldLoad)=="function" and xp:ShouldLoad()) then
        local f=xp:GetFrame()
        s.observeShelf(f)
        if f and f==FlareUI_XPBar and not f.fuiSample and A.bounds(f.Left) then return A.bounds(f) end
    end
end

-- Project the actual occupied columns, so moving a row or emptying a slot
-- uncovers the corresponding part of the shelf beneath it.
local function shadows(s,box,index)
    local spans={}
    local ob=s.host.OwnBars
    if index~="xp" then
        local b=xpBox(s)
        if b then s.tools.actionShadow(spans,box,b,32*b.scale/box.scale) end
    end
    for i=1,8 do
        if i~=index then
            local b,holder=active(ob,i)
            if b and s.tools.actionContact(box,b,16.5) then
                local spec=sparse(holder) and sockets(ob,i,holder.layoutSettings,true)
                s.tools.actionShadow(spans,box,b,16.5,spec)
            end
        end
    end
    return spans
end

local function bar(s,ob,i)
    local previous,profile
    s.add(key(i),function(id)
        if not ob.swapped then return end
        local holder=ob.Holder("bar"..i)
        if not holder then return false end
        local grid=holder.grid
        s.observeShelf(holder)
        s.observeShelf(grid)
        s.observeShelf(grid and grid.box)
        local box=active(ob,i)
        if not box or not grid.box then return false end
        local settings=holder.layoutSettings
        local spec,w,h=sockets(ob,i,settings,sparse(holder))
        if math.abs(w-box.width)>.05 or math.abs(h-box.height)>.05 or spec.support==0 then return false end
        spec.exposed=s.tools.actionExposure(spec,shadows(s,box,i))
        local art=A.localBox(holder.borderArt,box)
        spec.art=art
        local base=art and "UI-HUD-ActionBar-Frame-" or "Blizzard-ActionBar-"
        local layout=base..(spec.horizontal and "Horizontal" or "Vertical")
        local signature=table.concat({layout,w,h,spec.stride,spec.padding,spec.count,ob.FillCorner(settings),
            spec.icons,spec.exposed,art and table.concat({art.x,art.y,art.w,art.h},",") or "-"},"/")
        if previous~=signature then
            profile=s.tools.actionGrid(id,spec)
            previous=signature
        end
        if not profile then return false end
        return layout,grid.box,grid,w,h,nil,profile
    end,function()
        return ob.swapped and not ob.editing
    end)
end

-- Match the selected texture, including faction overrides and neutral
-- players. An invisible or unknown cap must not fall back to a gryphon.
local function cap(s,ob,side)
    local key="actioncap"..side:lower()
    s.add(key,function()
        if not ob.swapped then return end
        local frame=ob.Cap("cap"..side)
        s.observe(key,frame,{"SetScale"})
        s.fade(key,frame)
        local texture=frame and frame.Texture
        local b=A.bounds(texture)
        if ob.editing or not b or texture:GetTextureFileID()~=7948326 then return false end
        local l,t,_,bottom,right=texture:GetTexCoord()
        for _,faction in ipairs({"Alliance","Horde"}) do
            local u=ob.CapCoords(side,faction)
            if math.abs(l-u[1])<.0001 and math.abs(right-u[2])<.0001
                and math.abs(t-u[3])<.0001 and math.abs(bottom-u[4])<.0001 then
                local art=faction=="Alliance" and "Gryphon" or "Wyvern"
                return "UI-HUD-ActionBar-"..art.."-"..side.."-C60",frame,texture,b.width,b.height
            end
        end
        return false
    end)
end

local utilityEnds={
    actionmenu={"MicroMenu","CharacterMicroButton","MainMenuMicroButton","Camelot-Menu","borderlessMenu"},
    actionbags={"BagsBar","KeyRingButton","MainMenuBarBackpackButton","Camelot-Bags","collapsibleBags"},
}

-- Use the same physical bookends as Blizzard. A folded strip can retain
-- a full-sized holder even though its buttons and border are gone.
local function utilityBox(s,id)
    local refs=utilityEnds[id]
    local host,first,last=_G[refs[1]],_G[refs[2]],_G[refs[3]]
    if not host or not first or not last then return end
    s.observeShelf(host)
    s.observeShelf(host.BorderArt)
    s.observeShelf(first)
    s.observeShelf(last)
    if id=="actionmenu" then s.observeShelf(MicroMenuContainer) end
    if host.isHorizontal==false or first:GetParent()~=host or last:GetParent()~=host
        or host.Selection and host.Selection:IsShown() then return end
    local a,b=A.bounds(first),A.bounds(last)
    if not a or not b then return end
    -- SetArt hides the border even on an expanded, fully visible strip.
    local db=s.host.db
    local settings=db and db.profile and db.profile.actionbars
    if host.BorderArt and not (settings and settings.enabled and settings[refs[5]])
        and not A.bounds(host.BorderArt) then return end
    local k=b.scale/a.scale
    local span=(b.x+b.width)*k-a.x
    if math.abs(b.top*k-a.top)>6 or span<100 or span>600 then return end
    a.width=span
    return a,host,first,refs[4]
end

local function dataBox(s,data)
    if type(data)~="table" or type(data.GetFrame)~="function" then return end
    local bar=data:GetFrame()
    if not bar or not data.cells then return end
    s.observe("actionmenu",bar,{"SetScale"},true)
    s.fade("actionmenu",bar)
    local first,box,right,count
    for _,cell in ipairs(data.cells) do
        if cell.item=="micro" then
            local b=A.bounds(cell)
            if cell:GetParent()~=bar or not b then return end
            if not first then first,box,right,count=cell,b,b.x,0 end
            if math.abs(b.x-right)>.05 or math.abs(b.top-box.top)>.05
                or b.scale~=box.scale or b.height~=box.height then return end
            right,count=b.x+b.width,count+1
        end
    end
    if count==10 and not data.reordering then
        box.width=right-box.x
        return box,first,first,"FlareUI-MicroMenu"
    end
end

local function utility(s,id,edgeVisible)
    local previous,profile
    local refs=utilityEnds[id]
    -- In lockdown the driver checks the parent and first button. The
    -- other bookend can disappear without either of those changing.
    local function visible(host,first,layout)
        if layout=="FlareUI-MicroMenu" then return not s.host.DataBar.reordering end
        local ob=s.host.OwnBars
        local last=_G[refs[3]]
        return ob and ob.swapped and not ob.editing and host==_G[refs[1]] and first==_G[refs[2]]
            and edgeVisible(last) and first:GetParent()==host and last:GetParent()==host
    end
    s.add(id,function(_,lookup)
        local box,host,anchor,layout
        if id=="actionmenu" then box,host,anchor,layout=dataBox(s,s.host.DataBar) end
        local data=box~=nil
        if not data then
            if not (s.host.OwnBars and s.host.OwnBars.swapped) then return end
            if s.host.OwnBars.editing then return false end
            box,host,anchor,layout=utilityBox(s,id)
        end
        if not box then return end
        local source=lookup(refs[4])
        if not source then return false end
        local w,h=anchor:GetSize()
        local span=box.width
        local count=math.max(2,math.min(12,math.floor(span/47+.5)))
        local spec={count=count,stride=count,horizontal=true,padding=(span-count*45)/(count-1),
            icons=0,support=2^count-1}
        -- The movable Data Bar retains only its native menu interior.
        spec.exposed=data and 0 or s.tools.actionExposure(spec,shadows(s,box))
        local signature=table.concat({layout,w,h,span,spec.exposed},"/")
        if previous~=signature then
            local p=s.tools.actionGrid(id,spec)
            if not p then return false end
            p.width,p.height,p.immersive=w,h,{}
            p.detached=not data
            for i,layer in ipairs(source.immersive) do
                p.immersive[i]=A.place(layer,0,0,span/source.immersive[1].width,h/source.height)
            end
            previous,profile=signature,p
        end
        return layout,host,anchor,w,h,nil,profile
    end,visible)
end

local events
table.insert(A.modules,function(s)
    local ob=s.host.OwnBars
    local function refresh()
        for i=1,8 do s.recheck(key(i)) end
        s.recheck("actionmenu")
        s.recheck("actionbags")
        s.recheck("xp")
    end
    local observed=setmetatable({},{__mode="k"})
    function s.observeShelf(region)
        if not region or observed[region] then return end
        observed[region]=true
        s.watch(region,"layout",refresh)
        s.watch(region,{"SetScale","SetPoint","ClearAllPoints","StopMovingOrSizing"},refresh)
        local shown
        s.watch(region,{"SetAlpha"},function(_,alpha)
            if A.finite(alpha) and shown~=(alpha>.002) then
                shown=alpha>.002
                refresh()
            end
        end)
    end
    s.refreshShelves=refresh
    function s.xpExposure(box)
        return s.tools.xpExposure(box.width,shadows(s,box,"xp"))
    end
    function s.freeFoot(box)
        if box.top-box.height<32 then return false end
        for i=1,8 do
            local b,holder=active(ob,i)
            if b then
                local left,right=s.tools.actionContact(b,box,32*box.scale/b.scale)
                if left then
                    if not sparse(holder) then return false end
                    local spec=sockets(ob,i,holder.layoutSettings,true)
                    -- Exposure samples centres. Include a button touching
                    -- either end of the XP span, even at a different scale.
                    if s.tools.actionExposure(spec,{{left-22.5,right+22.5}})~=spec.support then return false end
                end
            end
        end
        for id in pairs(utilityEnds) do
            local b=utilityBox(s,id)
            if b and s.tools.actionContact(b,box,32*box.scale/b.scale) then return false end
        end
        return true
    end
    if ob then
        for i=1,8 do bar(s,ob,i) end
        cap(s,ob,"Left")
        cap(s,ob,"Right")
    end
    local edgeVisible=SkycoatWeatherProfiles.GetLayoutTools(1).edgeVisible
    for id in pairs(utilityEnds) do utility(s,id,edgeVisible) end
    return function()
        local function caps()
            s.invalidate("actioncapleft")
            s.invalidate("actioncapright")
        end
        if s.host.DataBar then
            s.watch(s.host.DataBar,{"Position","Place","StartReorder","StopReorder"},function()
                s.recheck("actionmenu")
            end)
        end
        if s.host.ActionBars then
            s.watch(s.host.ActionBars,{"Refresh","ApplyMenuBags","FoldMicroButtons","ApplyMicroFold"},refresh)
        end
        if not ob then return end
        s.watch(ob,{"Activate","LayoutAll","UpdateVisibilityAll","OnBarShow","OnBarHide"},function()
            refresh()
            caps()
        end)
        s.watch(ob,{"Layout","MainArt"},refresh)
        s.watch(ob,{"LayoutCaps"},caps)
        events=events or CreateFrame("Frame")
        local names={"ACTIONBAR_SLOT_CHANGED","ACTIONBAR_PAGE_CHANGED","ACTIONBAR_SHOWGRID","ACTIONBAR_HIDEGRID"}
        events:SetScript("OnEvent",function()
            if ob.swapped then
                -- Keep existing panels during combat. Refit masks and all
                -- dependent ledges together at the next safe layout pass.
                refresh()
            end
        end)
        for _,name in ipairs(names) do events:RegisterEvent(name) end
        s.cleanup(function()
            events:SetScript("OnEvent",nil)
            for _,name in ipairs(names) do events:UnregisterEvent(name) end
        end)
    end
end)
