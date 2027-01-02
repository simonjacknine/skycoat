local _,A=...
local full="UI-HUD-ExperienceBar-Frame"

-- Pair corresponding XP motifs before playback draws one. Appending all
-- left banks before all right banks would leave one side bare on every seed.
local function ledge(p,source,left,other,right)
    p.snowCoverSalt=source.snowCoverSalt
    for _,kind in ipairs({"layers","immersive"}) do
        for i,layer in ipairs(source[kind] or {}) do
            table.insert(p[kind],A.place(layer,left.x+layer.x*left.w/source.width,
                layer.y-left.y,left.w/source.width,1))
            if other then
                local mate=other[kind][i]
                assert(mate.class==layer.class and mate.snowCover==layer.snowCover)
                local scale=right.w/other.width
                local row=A.place(mate,right.x+mate.x*scale,mate.y-right.y,scale,1)
                row.extendCover=mate.snowCover
                table.insert(p[kind],row)
            end
        end
    end
end

table.insert(A.modules,function(s)
    local xp=s.host.XPBar
    if type(xp)~="table" or type(xp.GetFrame)~="function" then return end
    local previous,profile
    s.add("xp",function(key,lookup)
        if xp.ShouldLoad and not xp:ShouldLoad() then return end
        local frame=xp:GetFrame()
        if not frame or frame~=FlareUI_XPBar then return false end
        s.observeShelf(frame)
        s.observe(key,frame.Left)
        s.observe(key,frame.Right)
        local b=A.bounds(frame)
        if not b or frame.fuiSample then return false end
        local left=A.localBox(frame.Left,b)
        local right=A.localBox(frame.Right,b)
        if not left then return false end
        local split=right and math.abs(left.y-right.y)<.05
        local style=split and "Split" or right and "Stacked" or "Single"
        local lbits,rbits=s.xpExposure(b)
        if lbits==0 and rbits==0 then return false end
        local free=s.freeFoot(b)
        local id=table.concat({lbits,rbits,free and 1 or 0,style,b.width,b.height,left.x,left.y,left.w,left.h,
            right and right.x or 0,right and right.w or 0},"/")
        if previous~=id then
            local p={width=b.width,height=b.height,unitFace=true,layers={},immersive={}}
            -- Only the upper section of a stack has an exposed ledge.
            -- Side-by-side sections keep their distinct left/right artwork.
            if lbits~=4095 or rbits~=4095 then
                -- Keep the native banks and animations at their authored
                -- scale. The XP masks crop only the sheltered columns.
                local function half(side)
                    local preset=lookup(full.."-"..side)
                    local segment={width=b.width/2,height=b.height,layers={},immersive={}}
                    ledge(segment,preset,{x=0,y=left.y,w=segment.width})
                    return segment
                end
                p=s.tools.maskedXP(half("Left"),half("Right"),lbits,rbits)
                p.unitFace=true
            elseif split then
                ledge(p,lookup(full.."-Left"),left,lookup(full.."-Right"),right)
            else
                ledge(p,lookup(full),left)
            end
            if free and not p.xpSlots then
                local foot=A.rails(s.tools.rails,b.width,b.height,0,0,b.width,b.height,.85)
                for _,layer in ipairs(foot.layers) do
                    if layer.class=="icefringe" then table.insert(p.layers,layer) end
                end
                A.addTip(p,s.tools,b.width*.28,b.height)
                if b.width>=400 then A.addTip(p,s.tools,b.width*.83,b.height) end
            end
            profile,previous=p,id
        end
        return "FlareUI-XP-"..style,frame.Border or frame,frame,b.width,b.height,nil,profile
    end,function(_,frame)
        return frame==FlareUI_XPBar and not frame.fuiSample and (not xp.ShouldLoad or xp:ShouldLoad())
    end)
    return function()
        s.watch(xp,{"Init","Refresh"},s.refreshShelves)
    end
end)
