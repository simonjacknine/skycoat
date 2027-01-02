local _,A=...
local function key(index) return index==1 and "chat" or "chat"..index end

-- FlareUI places its separator under the tabs and above the scroll region.
-- The combat log moves that separator independently of the text bounds.
local contact={ice=true,snow=true,icefringe=true,rainfilm=true,meltwater=true,
    runoff=true,icewind=true,fog=true}
local function fit(top,side,w,h,x,y,span,tools,slides)
    local p={width=w,height=h,layers={},immersive={}}
    for _,layer in ipairs(top.layers) do
        table.insert(p.layers,A.place(layer,x,layer.y+29-y,span/layer.width,1))
    end
    for _,layer in ipairs(top.immersive or {}) do
        table.insert(p.immersive,A.place(layer,x,layer.y-y,span/layer.width,1))
    end
    -- The painted trim starts at (12,9) on its 16 x 171 canvas. Follow
    -- the actual separator end, even when the skin has wide padding.
    -- Keep native drainage and release paths short on tall windows.
    local edge,depth=x+span,h-y-12
    local sy=depth/117
    for _,layer in ipairs(side.layers) do
        if contact[layer.class] then
            local scale=layer.loop and math.min(1,sy) or sy
            table.insert(p.layers,A.place(layer,edge+layer.x-12,(layer.y+9)*sy-y,1,scale))
        else
            A.cornerRelease(p,layer.class,tools,slides,2,edge,y,depth)
        end
    end
    return p
end

local function window(s,chat,index,slides)
    local name="ChatFrame"..index
    local previous,profile
    s.add(key(index),function(id,lookup)
        local owner=_G[name]
        local db=s.host.db and s.host.db.profile and s.host.db.profile.chat
        if not owner or chat.otherAddon or not db or db.enabled==false then return end
        if owner.IsForbidden and owner:IsForbidden() then return false end
        local skin=owner.FlareUI_Skin
        if not skin then return end
        s.observe(id,owner,{"SetScale","SetParent"})
        s.observe(id,skin)
        s.fade(id,skin)
        if skin:GetParent()~=owner or owner.minimized or owner.FlareUI_TargetAlpha==0
            or chat.NoFrame and chat.NoFrame(db) then return false end
        local dock=owner.dock or GENERAL_CHAT_DOCK
        local docked=owner.isDocked or index==1 and (not dock or dock.primary==owner)
        if docked and dock and dock.selected and dock.selected~=owner then return false end
        local b=A.bounds(skin)
        if not b then return false end
        local band=db.frameStyle=="flareui" and skin.FlareUI_Band
        local line=A.localBox(band or skin.Separator,b)
        if not line or line.y<0 or line.y+line.h+12>=b.height then return false end
        local edit=owner.editBox or _G[name.."EditBox"]
        s.observe(id,edit,{"SetFocus","ClearFocus"})
        local typing=edit and edit:IsVisible() and edit:HasFocus()
        local layout="Blizzard-Chat-"..(docked and "Docked" or "Undocked")..(typing and "-Typing" or "")
        local y=line.y+(band and line.h or line.h/2)
        local signature=table.concat({layout,b.width,b.height,line.x,y,line.w},"/")
        if previous~=signature then
            profile=fit(lookup(layout.."-Top"),lookup(layout),b.width,b.height,line.x,y,line.w,s.tools,slides)
            previous=signature
        end
        return layout.."-FlareUI",skin,skin,b.width,b.height,nil,profile
    end)
end

table.insert(A.modules,function(s)
    local chat=s.host.Chat
    if not chat then return end
    local slides=A.slides(s.tools)
    for i=1,10 do window(s,chat,i,slides) end
    return function()
        local function refresh()
            for i=1,10 do s.invalidate(key(i)) end
        end
        s.watch(chat,{"StyleChatFrame","RefreshWindows","StyleHeaderButtons","Apply","RefreshAll"},refresh)
        -- The child panel inherits continuous fades. Only crossing zero
        -- requires another layout decision, even on a long host fade.
        local shown=setmetatable({},{__mode="k"})
        s.watch(chat,{"SetChatFrameAlpha"},function(_,owner)
            if not owner then return end
            local alpha=owner.FlareUI_TargetAlpha
            if not A.finite(alpha) or shown[owner]==(alpha>0) then return end
            shown[owner]=alpha>0
            for i=1,10 do
                if _G["ChatFrame"..i]==owner then s.invalidate(key(i)); return end
            end
        end)
    end
end)
