local _, A = ...
local rad,cos,sin = math.rad,math.cos,math.sin
local fixed = "ui-hud-minimap-frame"
local circle = fixed.."-circle"
local pointer = fixed.."-pointer"
A.ownedFrames=setmetatable({},{__mode="k"})
local primary = "ui-questtracker-primary-objective-header"

local function usable(obj)
    return obj and (not obj.IsForbidden or not obj:IsForbidden())
end
local function visible(obj)
    return usable(obj) and obj:IsVisible() and (not obj.GetAlpha or obj:GetAlpha()>.001)
end
local function artName(obj)
    local name=obj:GetAtlas()
    if type(name)=="string" then return name:lower() end
end
local function scale(obj)
    if obj.GetEffectiveScale then return obj:GetEffectiveScale() end
    return obj:GetParent():GetEffectiveScale()
end
local function rect(obj)
    local x,y,w,h=obj:GetRect()
    if not (A.finite(x) and A.finite(y) and A.finite(w) and A.finite(h)) then return end
    local k=scale(obj)
    return x*k,y*k,w*k,h*k
end
local atlasSizes={}
local function knownSize(art,name)
    local fetch=C_Texture and C_Texture.GetAtlasInfo
    if not fetch or (issecretvalue and issecretvalue(name)) then return false end
    local size=atlasSizes[name]
    if not size or size.fetch~=fetch then
        local info=fetch(name)
        if not info or not A.finite(info.width) or not A.finite(info.height) then return false end
        size={fetch=fetch,width=info.width,height=info.height}
        atlasSizes[name]=size
    end
    return math.abs(art:GetWidth()-size.width)<=1 and math.abs(art:GetHeight()-size.height)<=1
end
local function centered(a,b)
    local x,y,w,h=rect(a)
    local bx,by,bw,bh=rect(b)
    return x and bx and math.abs(x+.5*w-bx-.5*bw)<1 and math.abs(y+.5*h-by-.5*bh)<1
end

-- Bounds sample only the four permitted arcs in MapMask. The extra margin is
-- larger than the distance between two consecutive samples and the band width.
local ringSamples={}
for index,arc in ipairs({{11,77},{104,163},{200,257},{280,293}}) do
    local samples={}
    for degree=arc[1],arc[2],3 do
        table.insert(samples,{cos(rad(degree)),sin(rad(degree))})
    end
    ringSamples[index]=samples
end
local function freeArcs(mask,obj,art)
    if not obj or mask.open==0 then return mask end
    if not usable(obj) then mask.open,mask.wide=0,0; return mask end
    if not visible(obj) then return mask end
    local x,y,w,h=mask.x,mask.y,mask.w,mask.h
    local bx,by,bw,bh=rect(obj)
    if not x or not bx then mask.open,mask.wide=0,0; return mask end
    local pad=.026*w
    if bx>x+w+pad or bx+bw<x-pad or by>y+h+pad or by+bh<y-pad then return mask end
    local kind=obj.GetObjectType and obj:GetObjectType()
    local small=(kind=="Button" or kind=="CheckButton") and bw<=.25*w and bh<=.25*h
    local index=#mask.blocks+1
    local box=small and A.edgeBox(obj,art,2,mask.ax,mask.ay,mask.scale,mask.pool[index])
    if box then mask.pool[index],mask.blocks[index]=box,box end
    local radius,cy=mask.radius,mask.cy
    for index,samples in ipairs(ringSamples) do
        local bit=2^(index-1)
        if math.floor(mask.open/bit)%2==1 then
            for _,p in ipairs(samples) do
                local px,py=x+w*.5+p[1]*radius,y+h*.5+cy+p[2]*radius
                if px>bx-pad and px<bx+bw+pad and py>by-pad and py<by+bh+pad then
                    if math.floor(mask.wide/bit)%2==1 then mask.wide=mask.wide-bit end
                    if not box then mask.open=mask.open-bit end
                    break
                end
            end
        end
    end
    return mask
end

local function freeChildren(mask,art,host,...)
    for i=1,select("#",...) do
        local child=select(i,...)
        if not usable(child) then mask.open,mask.wide=0,0; return mask end
        if child~=host and not A.ownedFrames[child] and child:IsVisible()
            and (child:GetObjectType()=="Button" or child:IsMouseEnabled()) then
            mask=freeArcs(mask,child,art)
        end
    end
    return mask
end

local function freeRegions(mask,host,art,...)
    for i=1,select("#",...) do
        local obj=select(i,...)
        if obj~=MinimapCompassTexture and obj~=MinimapCompassTextureUnderlay
            and obj~=host.StaticOverlayTexture then mask=freeArcs(mask,obj,art) end
    end
    return mask
end

local function mapTarget(mask)
    local map,host,art=Minimap,MinimapBackdrop,MinimapCompassTexture
    local container=MinimapCluster and MinimapCluster.MinimapContainer
    if not (usable(container) and visible(map) and visible(host) and visible(art)
        and container.Minimap==map and map:GetParent()==container and host:GetParent()==map
        and art:GetParent()==host and map:GetObjectType()=="Minimap") then return end
    if GetMinimapShape and GetMinimapShape()~="ROUND" then return end
    if math.abs(map:GetWidth()-map:GetHeight())>1 then return end
    local name=artName(art)
    if name==pointer or name==pointer.."-c60" then
        art=MinimapCompassTextureUnderlay
        if not (visible(art) and art:GetParent()==host and (artName(art)==circle or artName(art)==circle.."-c60")) then return end
    elseif name~=fixed and name~=fixed.."-c60" then return end
    if not knownSize(art,art:GetAtlas()) or not centered(map,art) then return end
    if host.StaticOverlayTexture and visible(host.StaticOverlayTexture) then return end
    local radius,cy=A.mapRim(art:GetSize())
    local k=scale(art)
    mask=mask or {blocks={},pool={}}
    for i=#mask.blocks,1,-1 do mask.blocks[i]=nil end
    mask.open,mask.wide,mask.radius,mask.cy=15,15,radius*k,cy*k
    mask.x,mask.y,mask.w,mask.h=rect(art)
    mask.ax,mask.ay=art:GetCenter()
    mask.scale=k
    if host.GetRegions then mask=freeRegions(mask,host,art,host:GetRegions()) end
    if map.GetRegions then mask=freeRegions(mask,host,art,map:GetRegions()) end
    mask=freeChildren(mask,art,host,map:GetChildren())
    mask=freeChildren(mask,art,host,host:GetChildren())
    mask=freeArcs(mask,MinimapCluster.ZoneTextButton,art)
    mask=freeArcs(mask,GameTimeFrame,art)
    mask=freeArcs(mask,MinimapCluster.Tracking,art)
    local landing=ExpansionLandingPageMinimapButton
    if visible(landing) then
        mask=freeArcs(mask,landing.AlertText,art)
        mask=freeArcs(mask,landing.AlertBG,art)
    end
    return host,art,mask
end

local function overlapsBand(obj,art)
    if not visible(obj) then return false end
    local x,y,w,h=rect(art)
    local bx,by,bw,bh=rect(obj)
    if not bx or not x then return true end
    local pad=.55*scale(art)
    if bx>x+.775*w+pad or bx+bw<x+.057*w-pad then return false end
    -- GetRect uses bottom-up Y. Media mask uses top-down texture coordinates.
    return (by<y+.977*h+pad and by+bh>y+.825*h-pad)
        or (by<y+.182*h+pad and by+bh>y+.033*h-pad)
end

local function otherHeaderArt(hdr,art,...)
    for i=1,select("#",...) do
        local obj=select(i,...)
        if not usable(obj) then return true end
        if not A.ownedFrames[obj] and obj~=art and obj~=hdr.Text and obj~=hdr.Glow and obj~=hdr.Shine
            and obj~=hdr.MinimizeButton and obj~=hdr.FilterButton and overlapsBand(obj,art) then return true end
    end
    return false
end

local function trackerTarget()
    local container=ObjectiveTrackerFrame
    local hdr=usable(container) and container.Header
    if not visible(hdr) or hdr:GetParent()~=container then return end
    local art=hdr.Background
    if not (visible(art) and art:GetParent()==hdr and usable(hdr.Text) and usable(hdr.MinimizeButton)) then return end
    if hdr.Text:GetParent()~=hdr or hdr.MinimizeButton:GetParent()~=hdr then return end
    local name=artName(art)
    if name~=primary and name~=primary.."-c60" then return end
    if not knownSize(art,art:GetAtlas()) or not centered(hdr,art) then return end
    if hdr.AddAnim and hdr.AddAnim:IsPlaying() then return end
    if visible(hdr.Shine) or visible(hdr.Glow) then return end
    if overlapsBand(hdr.Text,art) or overlapsBand(hdr.MinimizeButton,art) or overlapsBand(hdr.FilterButton,art) then return end
    if hdr.GetRegions and otherHeaderArt(hdr,art,hdr:GetRegions()) then return end
    if otherHeaderArt(hdr,art,hdr:GetChildren()) then return end
    return hdr,art
end

local adapters={minimap=mapTarget,tracker=trackerTarget}
local function nativeSurface(key,ui,mask)
    if ui[key] then return end
    local host,art,arcs=adapters[key](mask)
    if not art then return end
    for _,other in ipairs(A.edgeKeys) do
        if ui[other] then
            for _,obj in ipairs(ui[other].obstacles) do
                if obj~=host and obj~=art and not (key=="minimap" and obj==Minimap) then
                    if key=="minimap" then
                        arcs=freeArcs(arcs,obj,art)
                    elseif not usable(obj) or overlapsBand(obj,art) then return end
                end
            end
        end
    end
    if arcs then return host,art,arcs.wide,arcs end
    return host,art
end
local probeMask,probeUI={blocks={},pool={}},{}
function A.findSurface(key,ui,mask)
    -- A restricted/secret coordinate or an inaccessible third-party frame
    -- invalidates this binding. No method is installed on a Blizzard frame.
    if mask==true then
        mask=probeMask
        ui=ui or A.inspectUI(nil,probeUI)
    end
    local ok,host,art,arcs,clip=pcall(nativeSurface,key,ui or A.inspectUI(),mask)
    if ok then return host,art,arcs,clip end
end
