local addon,A=...
local textures=A.profileTextures
A.slotMaskPath="Interface\\AddOns\\"..addon.."\\Media\\ActionSlots.tga"
A.verticalSlotMaskPath="Interface\\AddOns\\"..addon.."\\Media\\ActionSlotsVertical.tga"
A.xpSlotMaskPath="Interface\\AddOns\\"..addon.."\\Media\\ActionSlotsXP.tga"
A.snowEndMaskPath="Interface\\AddOns\\"..addon.."\\Media\\ActionSnowEnds.tga"
A.wetEndMaskPath="Interface\\AddOns\\"..addon.."\\Media\\ActionWetEnds.tga"

-- Coordinates are zero based, measured from the top left. The native index
-- runs from the bottom left across rows, or from the top left down columns.
-- The plan belongs to a layout. Visibility and mask regions belong to a view.
function A.projectSlotGrid(grid,bits,edges)
    local top,left,right=edges.top,edges.left,edges.right
    for i=1,grid.columns do top[i]=false end
    for i=1,grid.rows do left[i],right[i]=false,false end
    for _,cell in ipairs(grid.cells) do
        local x,y=cell.x,cell.y
        local visible=bits%2==1
        if edges.rows then edges.rows[y][x+1]=visible end
        if visible then
            if not top[x+1] or y<top[x+1] then top[x+1]=y end
            if not left[y+1] or x<left[y+1] then left[y+1]=x end
            if not right[y+1] or x>right[y+1] then right[y+1]=x end
        end
        bits=math.floor(bits/2)
    end
end

-- Flank grains slide off a deposit. Only the upper sandstorm is a gust.
local function wind(layer)
    local class=layer.class
    return class=="wind" or class=="icewind" or class=="snowdrift"
        or class=="sandstorm" and layer.point=="BOTTOMLEFT"
end

local function clone(source)
    local layer={}
    for k,v in pairs(source) do layer[k]=v end
    return layer
end

local function winterTop(layer)
    return layer.point=="BOTTOMLEFT" and (layer.class=="snow" or layer.class=="ice")
end

-- Snow, frost and dry/wet dunes taper toward the support. A droplet
-- needs a soft horizontal edge all the way up its flight path.
function A.slotSurface(layer)
    if winterTop(layer) or layer.class=="sand" and layer.point=="BOTTOMLEFT" then return "bank" end
    local class=layer.class
    if class=="rain" or class=="storm" or class=="rainfilm" or class=="runoff" then return "water" end
end

local function flank(layer)
    return layer.point~="BOTTOMLEFT" and (layer.class=="sandstorm" or A.slotSurface(layer)=="water")
end

local function strip(grid,layer,surface)
    local top=layer.point=="BOTTOMLEFT"
    local left=layer.point=="TOPRIGHT" or layer.relativePoint=="TOPLEFT" and layer.x<0
    local edge=top and "top" or left and "left" or "right"
    local pitch=grid.pitch
    local first=math.max(0,math.floor((top and layer.x or -layer.y)/pitch+.5))
    local length=math.floor((top and layer.width or layer.height)/pitch+.5)
    local depth=top and math.floor(-layer.y/pitch+.5) or left and 0 or grid.columns-1
    if not top and layer.relativePoint=="TOPRIGHT" and layer.x<0 then depth=depth-1 end
    if surface then first,length=0,grid.columns end
    local side=flank(layer)
    local key=edge..first.."/"..length..(surface or side and "flank" or "")
    -- A cropped dune needs rounded ends even with all columns showing.
    -- Keep the authored full-width winter cap independent in that case.
    if surface=="bank" and layer.crop then key=key.."crop" end
    local band=grid.bands[key]
    if not band then
        local limit=top and grid.rows or grid.columns
        local copies=math.min(length,limit)
        -- The most disconnected surface is a checkerboard.
        if surface then copies=math.ceil(grid.count/2) end
        if surface=="wide" then copies=math.min(copies,grid.rows*math.floor((grid.columns+1)/3)) end
        if side then copies=math.min(grid.columns,math.ceil(grid.count/2)) end
        band={edge=edge,first=first,length=length,depth=depth,copies=copies,
            surface=surface,flank=side,cropped=layer.crop~=nil}
        grid.bands[key]=band
    end
    if layer.windowed then band.cropped=true end
    return band
end

local function addStrip(grid,source,surface)
    local band=strip(grid,source,surface)
    for n=1,band.copies do
        local layer=clone(source)
        layer.band,layer.copy=band,n
        if n>1 and source.snowCover then layer.extendCover=true end
        grid.layers[#grid.layers+1]=layer
    end
end

-- Rejoin the two ledges of stepped profiles before finding exposed runs.
local function continuous(grid,source)
    local top=source.point=="BOTTOMLEFT"
    if grid.row and top and (wind(source) or A.slotSurface(source)) then
        if source.x>0 then return end
        local width=(grid.columns-1)*grid.pitch+45
        if source.width<width then
            local layer=clone(source)
            layer.width=width
            local uv=source.crop
            if uv then layer.crop={uv[1],uv[1]+(uv[2]-uv[1])*width/source.width,uv[3],uv[4]} end
            return layer
        end
    elseif flank(source) or not grid.row and not top and wind(source) and source.relativePoint=="TOPRIGHT" then
        if source.relativePoint=="TOPRIGHT" and source.x<0 then return end
        local height=(grid.rows-1)*grid.pitch+45
        if source.height<height then
            local layer=clone(source)
            layer.y,layer.height=0,height
            return layer
        end
    end
    return source
end

-- Keep the original drop size on compact grids. Mask a window of the
-- horizontal book instead of squeezing twelve sockets into three.
local function rainWindow(source,width,master)
    if not master or master<=width or not source.loop then return source end
    local layer=clone(source)
    layer.x,layer.width,layer.windowed=(width-master)/2,master,true
    return layer
end

function A.compileSlotGrid(layers,row,count,columns,rows,padding,framed,companion,masterWidth)
    local grid={row=row,count=count,columns=columns,rows=rows,pitch=45+padding,framed=framed,
        cells={},bands={},layers={},all=2^count-1}
    for i=0,count-1 do
        grid.cells[i+1]={x=row and i%columns or math.floor(i/rows),
            y=row and rows-1-math.floor(i/columns) or i%rows}
    end
    if framed then grid.layers=layers; return grid end
    -- Narrow rain books belong on individual sockets. Conversely the
    -- vertical palette only has side water, so borrow the flat top film
    -- and runoff for its exposed ledges from the matching horizontal bar.
    local width=(columns-1)*grid.pitch+45
    local paired,dune={}
    for _,source in ipairs(companion or {}) do
        if source.point=="BOTTOMLEFT" then
            if (columns>1 or row) and (source.class=="rain" or source.class=="storm") then
                paired[source.class]=row and "wide" or "head"
                if row then addStrip(grid,source,"head")
                else addStrip(grid,rainWindow(source,width,source.width),"wide") end
            elseif not row and columns>1 and source.class=="sand" and source.artWidth
                and source.width>=width and source.crowns and source.crowns[2] then
                -- A single 51-unit Head motif flattens across a whole block.
                -- Pick a native-width view around a broad horizontal crest.
                dune=clone(source)
                local crest,span=source.crowns[2],width/source.width
                local start=math.max(0,math.min(1-span,(crest[1]+crest[2]-span)/2))
                dune.width,dune.crop=width,{start,start+span,0,1}
            elseif not row and (source.class=="rainfilm" or source.class=="runoff") then
                local layer=rainWindow(source,width,source.width)
                if not source.loop then
                    layer=clone(source)
                    layer.width=width
                    local start=(1-width/source.width)/2
                    layer.crop={start,1-start,0,1}
                end
                addStrip(grid,layer,"water")
            end
        end
    end
    for _,original in ipairs(layers) do
        local source=continuous(grid,original)
        if source and (wind(source) or source.class=="snowfall" and source.point=="BOTTOMLEFT") then
            grid.layers[#grid.layers+1]=source
        elseif source then
            local top=source.point=="BOTTOMLEFT"
            if top and source.class=="sand" and dune then source=dune end
            local surface=top and (paired[source.class] or A.slotSurface(source))
            if surface=="head" then
                source=clone(source)
                source.width=source.width-width+45
            elseif surface=="wide" or top and source.class=="runoff" then
                source=rainWindow(source,width,masterWidth)
            end
            addStrip(grid,source,surface)
        end
    end
    return grid
end

-- MaskTexture can ignore SetTexCoord. Align one complete texel row (or
-- column) with the weather by positioning the sheet itself. The animation
-- keeps its original UVs. Only our own detached mask region ever moves.
local function reserveMask(player,layout,group,path,filter)
    local frame=player.frame
    if not frame.CreateMaskTexture then return end
    local pool=player.slotMaskPool or {}
    player.slotMaskPool=pool
    layout.used=layout.used+1
    local mask=pool[layout.used]
    if not mask then
        mask=frame:CreateMaskTexture()
        pool[layout.used]=mask
    end
    if not textures.assign(mask,path,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE",filter) then return end
    group.mask,group.frame=mask,frame
    mask:ClearAllPoints()
    return mask
end

local function prepareMask(player,layout,group,count,vertical,inset,pitch)
    local path=layout.xp and A.xpSlotMaskPath or vertical and A.verticalSlotMaskPath or A.slotMaskPath
    local mask=reserveMask(player,layout,group,path,"NEAREST")
    if not mask then return end
    local scale=vertical and layout.sy or layout.sx
    group.pitch=pitch or layout.grid.pitch*scale
    group.start=pitch and inset or (inset-(layout.grid.pitch-45)/2)*scale
    group.pad=64*math.max(1,(vertical and layout.sx or layout.sy) or 1)
    group.cross=(vertical and player.width or player.height)+2*group.pad
    group.span=layout.xp and 64 or 16
    mask:SetSize(vertical and 256*group.cross or 16*group.span*group.pitch,256*(vertical and group.pitch or group.cross))
    group.vertical,group.count=vertical,count
end

local function maskBits(group,bits)
    local count=group.count
    -- Repeat the last visible boundary into the extra texel of short grids.
    if group.span==64 then bits=bits+4096-2^count
    elseif bits>=2^(count-1) and count<12 then bits=bits+2^count end
    local along=group.start-(group.span*(bits%16)+(group.span-12)/2)*group.pitch
    local across=-group.pad-math.floor(bits/16)*group.cross
    group.mask:SetPoint("TOPLEFT",group.frame,"TOPLEFT",
        group.vertical and across or along,group.vertical and -along or -across)
end

local function attach(group,on)
    if group.attached==on then return end
    for _,texture in ipairs(group.textures) do
        if on then texture:AddMaskTexture(group.mask)
        else texture:RemoveMaskTexture(group.mask) end
    end
    group.attached=on
end

-- Remember the original region references. Material and sand transitions
-- swap front and back while their anchors remain on the original regions.
local function include(group,row)
    local layer=row.slotLayer
    if winterTop(layer) and (not group.crown or layer.height>group.crown.height) then group.crown=layer end
    group.rows[#group.rows+1]=row
    local function add(plane,anchor)
        group.textures[#group.textures+1]=plane.texture
        if anchor and layer.band and not layer.band.surface then
            group.anchors[#group.anchors+1]={texture=plane.texture,layer=layer}
        end
    end
    add(row,true)
    if row.mix then add(row.mix) end
    if row.canFall then add(row.flight,true) end
    if layer.class=="sand" and row.wash then add(row.wash,true) end
    if row.dune then add(row.dune); add(row.dune.wash) end
end

local function newGroup(layout)
    local group={rows={},textures={},anchors={},attached=false}
    layout.groups[#layout.groups+1]=group
    return group
end

local function reserveSurface(layout,group,surface)
    group.surface=surface
    local path=surface=="bank" and A.snowEndMaskPath or A.wetEndMaskPath
    reserveMask(layout.player,layout,group,path,"LINEAR")
end

function A.prepareXPWeather(player,columns,sx,sy)
    local layout={player=player,xp=columns,sx=sx,sy=sy,used=0,groups={},halves={}}
    for i=1,2 do
        local group=newGroup(layout)
        layout.halves[i]=group
        local source=columns[i]
        if type(source)=="table" then
            group.surfaces,group.wind={},newGroup(layout)
            prepareMask(player,layout,group,source.columns,false,source.start,source.pitch)
        end
    end
    for i=1,player.used do
        local row=player.pool[i]
        local layer=row.slotLayer
        local half=layout.halves[layer.xpHalf]
        if layer.xpRun then
            local surface=A.slotSurface(layer)
            local copies=half.surfaces[surface]
            if not copies then copies={}; half.surfaces[surface]=copies end
            local group=copies[layer.xpRun]
            if not group then
                group=newGroup(layout)
                copies[layer.xpRun]=group
                reserveSurface(layout,group,surface)
            end
            include(group,row)
        elseif half.wind and wind(layer) then
            include(half.wind,row)
        else
            include(half,row)
        end
    end
    return layout
end

-- One native FlipBook per four tiled buttons. Measured grids select its
-- anchor once when fitted. Native grids can change occupancy in combat.
function A.flakeSocket(bits,first)
    if not bits then return first end
    bits=math.floor(bits/2^(first-1))
    for i=first,first+3 do
        if bits%2==1 then return i end
        bits=math.floor(bits/2)
    end
end

function A.prepareSlotMasks(player,grid,sx,sy)
    local layout={player=player,grid=grid,sx=sx,sy=sy,used=0,groups={},faces={},bands={},
        edges={top={},left={},right={},rows={}}}
    for y=-1,grid.rows-1 do layout.edges.rows[y]={} end
    for i=1,player.used do
        local row=player.pool[i]
        local layer=row.slotLayer
        local band,index=layer.band,layer.socket
        if band then
            local copies=layout.bands[band]
            if not copies then copies={}; layout.bands[band]=copies end
            local group=copies[layer.copy]
            if not group then
                group=newGroup(layout)
                group.depth=band.depth
                copies[layer.copy]=group
                if band.surface and (band.length>1 or band.cropped) then
                    reserveSurface(layout,group,band.surface)
                elseif band.length>1 then
                    local vertical=band.edge~="top"
                    prepareMask(player,layout,group,vertical and grid.rows or grid.columns,vertical,0)
                end
            end
            include(group,row)
        elseif index and index>0 and layer.class=="snowfall" then
            local group=newGroup(layout)
            layout.flakes=layout.flakes or {}
            layout.flakes[index]=group
            group.socket=index
            include(group,row)
        elseif index then
            local group=layout.faces[index]
            if not group then
                group=newGroup(layout)
                layout.faces[index]=group
                if index==0 then
                    prepareMask(player,layout,group,grid.count,not grid.row,grid.framed and 6 or 0)
                else
                    group.x,group.y=layer.x*sx,layer.y*sy
                end
            end
            include(group,row)
        end
    end
    return layout
end

local function gate(layout,group,hidden)
    if group.hidden==hidden then return end
    if group.hidden then layout.needsPaint=true end
    group.hidden=hidden
    for _,row in ipairs(group.rows) do
        row.slotHidden=hidden
        if hidden then row.owner:hideSlotRow(row) end
    end
end

-- Don't expose a full strip while the mask is loading. A later slot event or
-- rebind cancels the pending publication. No native state is read by the timer.
local loaded={}
function loaded.ready(group) return group.mask:IsObjectLoaded() end
function loaded.expired(group) group.pending=nil end
function loaded.publish(group)
    local layout=group.pending
    group.pending=nil
    gate(layout,group,false)
    if layout.repaint then layout.repaint(layout) end
end
local function display(layout,group,visible,partial)
    if group.pending then textures.cancel(group); group.pending=nil end
    if partial and not group.mask then gate(layout,group,true); return end
    attach(group,partial)
    if partial and textures.supported(group.mask) and textures.wait(group,loaded) then
        group.pending=layout
        gate(layout,group,true)
    else
        gate(layout,group,not visible)
    end
end

local function show(layout,group,bits,full,margin)
    local visible=bits~=0 or margin==true
    local partial=visible and not full
    if partial and group.mask then maskBits(group,bits) end
    display(layout,group,visible,partial)
end

-- Only a changed native contour can move an edge. Positions are relative to
-- Skycoat's own detached panel. Stable playback never scans or moves a bar.
local function place(layout,group,top,depth)
    if group.depth==depth then return end
    group.depth=depth
    for _,anchor in ipairs(group.anchors) do
        local layer=anchor.layer
        local offset=(depth-layer.band.depth)*layout.grid.pitch
        local x=layer.x+(top and 0 or offset)
        local y=layer.y-(top and offset or 0)
        anchor.texture:SetPoint(layer.point,layout.player.frame,layer.relativePoint,x*layout.sx,y*layout.sy)
    end
end

-- Static strips can sample a window. Animated strips retain their flipbook
-- UVs and scale. The narrow rain book travels with an isolated socket.
local function fitSurface(layout,group,left,right,drop,full,slot)
    for _,row in ipairs(group.rows) do
        local layer=row.slotLayer
        local crop=layer.crop
        local u,v=crop and crop[1] or 0,crop and crop[2] or 1
        local x,w=layer.x*layout.sx,layer.width*layout.sx
        if row.loop then
            if group.surface=="head" then
                x=left+x
            end
        elseif not full then
            if slot and layer.crowns then
                local count=#layer.crowns
                local window=layer.crowns[1+(slot+math.floor(slot/count))%count]
                u,v=window[1],window[2]
            else
                local step=(v-u)/w
                u,v=u+(left-x)*step,u+(right-x)*step
            end
            x,w=left,right-left
        end
        -- Scale the height and the contact inset with the chosen source
        -- width. The dry/wet planes and both staging buffers stay aligned.
        local scale=1
        if slot and layer.artWidth then scale=math.min(1,45/(layer.artWidth*(v-u))) end
        local y,h=(layer.y*scale-drop)*layout.sy,layer.height*scale*layout.sy
        local anchor=row.dune and row.dune.original or row.mix and row.mix.original or row.texture
        anchor:SetPoint(layer.point,layout.player.frame,layer.relativePoint,x,y)
        anchor:SetSize(w,h)
        if not row.loop then
            row.texture:SetTexCoord(u,v,0,1)
            row.cropped=true
            if row.mix then
                row.mix.texture:SetTexCoord(u,v,0,1)
                row.mix.cropped=true
            end
            if layer.class=="sand" and row.wash then
                -- Both material pairs can swap while a new stage loads.
                local wash=row.dune and row.dune.wash.original or row.wash.texture
                wash:SetPoint(layer.point,layout.player.frame,layer.relativePoint,x,y)
                wash:SetSize(w,h)
                row.wash.texture:SetTexCoord(u,v,0,1)
                if row.dune then
                    row.dune.texture:SetTexCoord(u,v,0,1)
                    row.dune.wash.texture:SetTexCoord(u,v,0,1)
                end
            end
        end
    end
end

-- Keep the taper about the same size on a single button and a long run.
-- A bank slopes down at the ends. A wet edge only feathers horizontally
-- so the mask covers the complete flight of a drop, including splashes.
local function surfaceRun(layout,group,left,right,drop,full,slot)
    local changed=group.left~=left or group.right~=right or group.drop~=drop or group.full~=full
    if changed then
        fitSurface(layout,group,left,right,drop,full,slot)
        group.left,group.right,group.drop,group.full=left,right,drop,full
    end
    if changed and not full and group.mask then
        local width=right-left
        local lane=math.max(0,math.min(15,math.floor(width/(47*layout.sx)+.5)-1))
        if group.surface=="bank" then
            local layer=group.crown or group.rows[1].slotLayer
            local pixel=layer.height*layout.sy/28
            local top=(layer.y+layer.height-drop)*layout.sy
            group.mask:SetSize(width,512*pixel)
            group.mask:SetPoint("TOPLEFT",group.frame,"TOPLEFT",left,top+(32*lane+2)*pixel)
        else
            local unit=64*math.max(1,layout.sy)
            group.mask:SetSize(width,32*unit)
            group.mask:SetPoint("TOPLEFT",group.frame,"TOPLEFT",left,(2*lane+1)*unit-drop*layout.sy)
        end
    end
    display(layout,group,true,not full)
end

local function endRuns(layout,copies,used)
    for i=used+1,#copies do display(layout,copies[i],false,false) end
end

local function surfaceRuns(layout,band,copies)
    local grid,rows=layout.grid,layout.edges.rows
    local used=0
    -- A gap above an island exposes a new ledge, even when a higher row
    -- has another button in that column. Stacked neighbours share a cap.
    for y=0,grid.rows-1 do
        local row,above=rows[y],rows[y-1]
        local x=0
        while x<band.length do
            if row[x+1] and not above[x+1] then
                local first=x
                repeat x=x+1 until not row[x+1] or above[x+1]
                local single=x-first==1
                if (band.surface~="head" or single) and (band.surface~="wide" or not single) then
                    used=used+1
                    local left=first*grid.pitch*layout.sx
                    local right=((x-1)*grid.pitch+45)*layout.sx
                    local full=not band.cropped and x-first==band.length
                    local slot=single and y*grid.columns+first
                    surfaceRun(layout,copies[used],left,right,y*grid.pitch,full,slot)
                end
            else
                x=x+1
            end
        end
    end
    endRuns(layout,copies,used)
end

-- Cut out the occupied pitches in panel units. The outer gaps include
-- the XP margins, even when a short or scaled bar ends mid-panel.
local function xpRuns(layout,copies,index,source,bits)
    if #copies==0 then return end
    local used=0
    local span=layout.player.width/2
    local cursor,edge=(index-1)*span,index*span
    if bits==source.all then
        surfaceRun(layout,copies[1],cursor,edge,0,true)
        used=1
    elseif bits~=0 or source.margin then
        for i=0,source.columns-1 do
            if bits%2==0 then
                local start=source.start+i*source.pitch
                if start>cursor then
                    used=used+1
                    surfaceRun(layout,copies[used],cursor,math.min(start,edge),0)
                end
                cursor=math.max(cursor,source.start+(i+1)*source.pitch)
                if cursor>=edge then break end
            end
            bits=math.floor(bits/2)
        end
        if cursor<edge then
            used=used+1
            surfaceRun(layout,copies[used],cursor,edge,0)
        end
    end
    endRuns(layout,copies,used)
end

-- Wind follows the upper panel even when every socket is empty. Transfer
-- it back to the exposed XP rim if the panel is disabled or suspended.
function A.setXPWindOwner(layout,key,host,on)
    for i,group in ipairs(layout.halves) do
        local source=layout.xp[i]
        if group.wind and source.key==key and source.host==host then
            local hidden=on or group.bits==0 and not source.margin
            if group.wind.hidden~=hidden then
                gate(layout,group.wind,hidden)
                if not hidden and layout.repaint then layout.repaint(layout) end
            end
        end
    end
end

-- Project all rows onto the XP rim. A populated column catches the
-- precipitation, while the inverse selection reveals the XP surface.
function A.updateXPWeather(layout,read)
    layout.needsPaint=false
    local exposed=false
    for i,group in ipairs(layout.halves) do
        local source=layout.xp[i]
        local bits,all=source and 1 or 0,1
        if type(source)=="table" and source.measured then
            bits,all=source.measured,source.all
            gate(layout,group.wind,true)
        elseif type(source)=="table" then
            local buttons,upper=read(source)
            all=source.all
            bits=buttons and all or 0
            if buttons then
                for _,flag in ipairs(source.flags) do
                    if buttons%2==1 and math.floor(bits/flag)%2==1 then bits=bits-flag end
                    buttons=math.floor(buttons/2)
                end
            end
            gate(layout,group.wind,upper or bits==0 and not source.margin)
        end
        local margin=type(source)=="table" and source.margin
        if bits>0 or margin then exposed=true end
        if group.bits~=bits then
            group.bits=bits
            show(layout,group,bits,bits==all,margin)
            if group.surfaces then
                for _,copies in pairs(group.surfaces) do xpRuns(layout,copies,i,source,bits) end
            end
        end
    end
    layout.covered=not exposed
    return layout.needsPaint
end

local function markEdge(copies,used,depth,i)
    local n=1
    while n<=used and copies[n].target~=depth do n=n+1 end
    local group=copies[n]
    if n>used then
        group.target,group.bits,group.visible=depth,0,0
        used=n
    end
    group.bits,group.visible=group.bits+2^i,group.visible+1
    return used
end

local function updateBand(layout,band,copies)
    local axis=layout.edges[band.edge]
    local used=0
    for i=band.first,band.first+band.length-1 do
        if band.flank then
            -- Water and loose grains fall off every exposed side. Two
            -- adjacent sockets share a rim, so leave their seam dry.
            local row=layout.edges.rows[i]
            local step=band.edge=="left" and -1 or 1
            for x=1,layout.grid.columns do
                if row[x] and not row[x+step] then used=markEdge(copies,used,x-1,i) end
            end
        elseif axis[i+1] then
            used=markEdge(copies,used,axis[i+1],i)
        end
    end
    for n,group in ipairs(copies) do
        if n<=used then
            place(layout,group,band.edge=="top",group.target)
            show(layout,group,group.bits,group.visible==band.length)
        else
            show(layout,group,0,false)
        end
    end
end

function A.updateSlotMasks(layout,bits)
    local grid=layout.grid
    if bits==layout.bits then return false end
    layout.bits,layout.needsPaint=bits,false
    for index,group in pairs(layout.faces) do
        if index==0 then show(layout,group,bits,bits==grid.all)
        else show(layout,group,math.floor(bits/2^(index-1))%2,true) end
    end
    if layout.flakes then
        for first,group in pairs(layout.flakes) do
            local socket=A.flakeSocket(bits,first)
            local face=layout.faces[socket]
            if face and group.socket~=socket then
                group.rows[1].texture:SetPoint("TOPLEFT",layout.player.frame,"TOPLEFT",face.x,face.y)
                group.socket=socket
            end
            gate(layout,group,not face)
        end
    end
    A.projectSlotGrid(grid,bits,layout.edges)
    for band,copies in pairs(layout.bands) do
        if band.surface then surfaceRuns(layout,band,copies)
        else updateBand(layout,band,copies) end
    end
    -- Moving or masking an already playing strip does not need another
    -- weather sample. Only newly exposed, previously stopped rows do.
    return layout.needsPaint
end

function A.releaseSlotMasks(layout)
    for _,group in ipairs(layout.groups) do
        if group.pending then textures.cancel(group); group.pending=nil end
        attach(group,false)
    end
end
