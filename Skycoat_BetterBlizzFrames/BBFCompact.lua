local _, A = ...
local bbf, art = A.bbf, A.profileArtwork
local readable, finite = A.readableProfileValue, A.finite

-- BBF 2.2.5 noPortrait.lua uses the same 254 x 46 canvas for two
-- texture sets. Bounds at alpha 144 exclude the wide transparent margins.
local textures = {}
local function register(prefix, width, height, inset, top, normal, alt, minus)
    local function add(suffix, style, bottom)
        textures["interface/addons/betterblizzframes/media/"..prefix..suffix..".png"] =
            {style=style, inset=inset/width, top=top/height, bottom=bottom/height}
    end
    add("large", "noPortrait", normal)
    add("large-unified", "noPortraitBig", normal)
    add("large-alt", "noPortrait", alt)
    add("large-alt-unified", "noPortraitBig", alt)
    add("minus", "noPortrait", minus)
end
register("forevertextures/portraitoff-", 512,128,127,4,95,125,63)
register("blizztex/ui-hud-unitframe-player-portraitoff-", 256,64,64,2,47,62,31)

local function original(key, rim)
    local flip=key=="target"
    return art.unmasked(rim) and art.original(rim,254,46,flip and 1 or 0,flip and 0 or 1,0,1)
end

local function artwork(host,rim)
    local atlas=rim.GetAtlas and rim:GetAtlas()
    if not readable(atlas) or atlas and atlas~="" then return end
    local file,blocked,otherPath=bbf.texture(rim)
    if blocked or otherPath or not readable(file) then return end
    if type(file)=="string" and file~="" then return file end
    -- BindArtBackground in noPortrait.lua records the argument to SetTexture
    -- even if the client returns only a number for the custom PNG. Never
    -- let an old path override a readable replacement texture or atlas.
    local path,hooked,bg=rim.bbfArtPath,rim.bbfArtHooked,rim.bbfArtBackground
    if not readable(path) or type(path)~="string" or not readable(hooked) or hooked~=true
        or not A.availableWeatherRegion(bg) or not readable(host.Background) or host.Background~=bg then return end
    return bbf.path(path)
end

local function vehicle(key,owner)
    -- BBF makes the native vehicle texture transparent in this layout.
    return key=="player" and (not readable(owner.state) or owner.state=="vehicle")
end

-- shared/pixelBorderLayout.lua places independent boxes on the unit frame.
-- Status bars extend under the borders to hide seams, so measure the boxes
-- and the top edge instead. The user can change the width and border size.
local function pixel(owner, host, health, scale, watch, visible)
    local mana=owner.bbfPixelManaBox
    if not watch(health,"Frame",owner,"local") or not visible(health)
        or not art.near(health:GetEffectiveScale(),scale)
        or not watch(mana,"Frame",owner,"local") then return false end
    local edges=health.edges
    if not readable(edges) or type(edges)~="table" then return false end
    local top=edges[1]
    if not watch(top,"Texture",health,"local") or not visible(top) then return false end
    local border=top:GetHeight()
    local x,y,w,h=health:GetRect()
    if not (finite(x) and finite(y) and finite(w) and finite(h) and w>0 and h>0
        and finite(border) and border>0 and art.near(top:GetWidth(),w+2*border)) then return false end
    local upper,bottom=-border,h+border
    local shown=visible(mana)
    if shown then
        local mx,my,mw,mh=mana:GetRect()
        if not (finite(mx) and finite(my) and finite(mw) and finite(mh) and mw>0 and mh>0
            and art.near(mana:GetEffectiveScale(),scale)) then return false end
        -- ManaY can slide the resource box under or above the health
        -- box. Use only the exposed edges of a single aligned stack.
        local gap=math.max(y-(my+mh),my-(y+h))
        if art.near(mx,x) and art.near(mw,w) and gap<=math.max(1+border,2*border)+.01 then
            upper=math.min(0,y+h-(my+mh))-border
            bottom=math.max(h,y+h-my)+border
        end
    end
    return {style="pixel",parent=host,anchor=health,width=w,height=h,
        left=-border,top=upper,right=w+border,bottom=bottom,
        mana=mana,manaShown=shown,edge=top,rim=host.Texture}
end

function bbf.compact(key,owner,container,watch,visible)
    local host=owner.noPortraitMode
    if not readable(host) then return false end
    if not host then return end
    -- BBF hides the native target container. Its replacement is a sibling.
    if not watch(host,"Frame",owner,"local") or not visible(host) then return false end
    local scale=owner:GetEffectiveScale()
    if not (finite(scale) and scale>0 and art.near(host:GetEffectiveScale(),scale)) then return false end
    local rim,health=host.Texture,owner.bbfPixelHealthBox
    if not watch(rim,"Texture",host,"local",bbf.rimChanges)
        or not readable(health) or vehicle(key,owner) then return false end
    if health and not visible(rim) then return pixel(owner,host,health,scale,watch,visible) end
    if not visible(rim) or not art.near(rim:GetEffectiveScale(),scale) then return false end
    local file=artwork(host,rim)
    local shape=textures[file]
    if not shape or not original(key,rim) then return false end
    -- The decoration is anchored TOPLEFT to the BBF host. Its placement
    -- does not depend on the size or rounding of Blizzard's hidden art.
    local x,y,w,h=host:GetRect()
    if not (finite(x) and finite(y) and finite(w) and finite(h) and w>0 and h>0) then return false end
    local left=key=="player" and 20 or -42
    local aw,ah=art.unitRim(rim,x+left+127,y+h-38-23,254,46,scale,bbf.rimTolerance(rim,scale))
    if not aw then return false end
    local inset=shape.inset*aw
    return {style=shape.style,parent=host,anchor=rim,width=aw,height=ah,file=file,
        left=inset,top=shape.top*ah,right=aw-inset,bottom=shape.bottom*ah}
end

local function same(region,expected)
    return readable(region) and region==expected
end

function bbf.compactVisible(key,owner,container,spec)
    local host,anchor=spec.parent,spec.anchor
    if vehicle(key,owner) or not same(owner.noPortraitMode,host) or not A.edgeVisible(host)
        or not same(host:GetParent(),owner) or not A.edgeVisible(anchor) then return false end
    if spec.style=="pixel" then
        local edges=anchor.edges
        return same(owner.bbfPixelHealthBox,anchor) and same(owner.bbfPixelManaBox,spec.mana)
            and same(anchor:GetParent(),owner) and A.availableWeatherRegion(spec.mana) and same(spec.mana:GetParent(),owner)
            and same(host.Texture,spec.rim) and A.availableWeatherRegion(spec.rim) and same(spec.rim:GetParent(),host)
            and not A.edgeVisible(spec.rim) and readable(edges) and type(edges)=="table" and same(edges[1],spec.edge)
            and A.edgeVisible(spec.edge) and A.weatherRegionPainted(spec.edge) and same(spec.edge:GetParent(),anchor)
            and A.edgeVisible(spec.mana)==spec.manaShown
    end
    return same(host.Texture,anchor) and same(anchor:GetParent(),host) and A.weatherRegionPainted(anchor)
        and artwork(host,anchor)==spec.file and original(key,anchor)
end
