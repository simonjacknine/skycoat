local _,A=...
local bbf,art,readable=A.bbf,A.profileArtwork,A.readableProfileValue

-- BBF 2.2.5 retailTextures.lua, RetailArtCoords. SetRetailArt replaces
-- the atlas with either a crop of sheet 4642466 or a whole PNG.
local media="interface/addons/betterblizzframes/media/"
local roots={retail=media.."retailtextures/",prepatch=media.."prepatchtextures/"}
local sheets={
    ["Player-PortraitOn"]={.00048828125,.19384765625,.1669921875,.3056640625},
    ["Target-PortraitOn"]={.00048828125,.18798828125,.4404296875,.5712890625},
    ["Target-Rare-PortraitOn"]={.00048828125,.18798828125,.5732421875,.7041015625},
    ["Target-MinusMob-PortraitOn"]={.00048828125,.18798828125,.3076171875,.4384765625},
}
local modifiers={
    ["-NoMana"]={noMana=true},
    ["-BigHealthbar"]={big="xl"},
    ["-BigHealthbar-NoMana"]={big="xl",noMana=true},
    ["-BigHealthbar-Reduced"]={big="big"},
    ["-BigHealthbar-Reduced-NoMana"]={big="big",noMana=true},
}
local names={}
for name in pairs(sheets) do names[name:lower()]=name end
for suffix in pairs(modifiers) do
    for _,prefix in ipairs({"Player","Target"}) do
        local name=prefix..suffix
        names[name:lower()]=name
    end
end

-- SetRetailArt and OnSetTexture update the BBF fields after changing the
-- texture. A live SetTexture or SetTexCoord hook can see the previous name.
-- Match the actual file and UVs, including when those fields are missing.
local function artwork(rim,file)
    if file==4642466 then
        local _,top=rim:GetTexCoord()
        for name,uv in pairs(sheets) do
            if art.near(top,uv[3]) then return "retail",name,uv end
        end
        return false
    end
    if type(file)=="string" then
        for style,root in pairs(roots) do
            if file:sub(1,#root)==root then
                local path=file:sub(#root+1)
                local noShadow=path:sub(1,9)=="noshadow/"
                if noShadow then path=path:sub(10) end
                local name=names[path:match("^([^/]+)%.png$")]
                if not name or (style=="retail" and sheets[name] and not noShadow) then return false end
                return style,name,nil,noShadow
            end
        end
    end
end

local function identify(key,rim)
    local sheet,png=rim.bbfRetailArt,rim.bbfRetailFile
    if not readable(sheet) or not readable(png) then return false end
    local atlas=rim:GetAtlas()
    if not readable(atlas) then return false end
    if atlas and atlas~="" then return end
    -- SetTargetPlayerArt can use the same sheet with reversed player UVs.
    -- That is a Forever mirror, even when Retail's bookkeeping is stale.
    if key=="target" and readable(rim.bbfPlayerArt) and rim.bbfPlayerArt==true then return end
    local file,restricted,otherPath=bbf.texture(rim)
    if restricted then return false end
    local unit,flip,pre=rim.bbfRetailUnit,rim.bbfRetailFlip,rim.bbfRetailPrepatch
    if not readable(unit) or not readable(flip) or not readable(pre) then return false end
    local style,name,uv,noShadow=artwork(rim,file)
    -- Some clients report only an opaque ID for local PNGs. Register,
    -- OnSetTexture and SetRetailArt identify the replacement on the rim.
    -- A readable path or the Blizzard sheet always takes precedence.
    if style==nil and not otherPath and unit==key and (file==nil or A.finite(file)) then
        local registered,whole=rim.bbfRetailAlwaysSize,rim.bbfRetailWhole
        if not readable(registered) or not readable(whole) then return false end
        if registered==true then
            if not sheet and type(png)=="string" and names[png:lower()]==png and not sheets[png] then
                style,name=pre and "prepatch" or "retail",png
            elseif not png and whole==true and sheets[sheet] then
                style,name,noShadow=pre and "prepatch" or "retail",sheet,not pre
            end
            -- BBF stores the basename without the noShadow directory.
            -- RetailFile has no shadowless variant for the XL health bar.
            if name and not noShadow and readable(BBF) and type(BBF)=="table"
                and type(BBF.RetailNoShadowOn)=="function" then
                local hidden=BBF.RetailNoShadowOn()
                if not readable(hidden) then return false end
                local mod=modifiers[name:sub(7)]
                noShadow=hidden==true and not (mod and mod.big=="xl")
            end
        end
    end
    if style==nil then
        -- OnSetTexture also records names for Forever art. An unmarked
        -- native or Forever texture belongs to the regular unit resolver.
        if sheet then return false end
        return
    end
    if not style or unit and unit~=key then return false end
    local player=name:sub(1,6)=="Player"
    local mirrored=key=="player" and not player
    if player and key~="player" or flip and not mirrored then return false end
    local l,r,t,b=0,1,0,1
    if uv then l,r,t,b=unpack(uv) end
    if mirrored then l,r=r,l end
    local w,h=player and 198 or 192,player and 71 or 67
    if not art.unmasked(rim) or not art.original(rim,w,h,l,r,t,b) then return false end
    return style,name,mirrored,w,h,modifiers[name:sub(7)],noShadow or false
end

local decorations={
    ["ui-hud-unitframe-target-portraiton-boss-gold"]="elite",
    ["ui-hud-unitframe-target-portraiton-boss-gold-winged"]="rareElite",
    ["ui-hud-unitframe-target-portraiton-boss-rare-silver"]="rare",
    ["ui-hud-unitframe-target-portraiton-boss-rare-silver-winged"]="rare",
}
local function ornament(key,container,watch,visible)
    local dragon=container[key=="player" and "PlayerElite" or "BossPortraitFrameTexture"]
    if not readable(dragon) then return false end
    if not dragon then return end
    if watch and not watch(dragon,"Texture",nil,"local",art.textureChanges) then return false end
    if not visible(dragon) or not A.weatherRegionPainted(dragon) then return end
    return decorations[A.edgeAtlas(dragon)] or false
end

local function overlay(key,container,measure)
    if key=="player" then return bbf.playerDragon(container,measure) end
    return bbf.targetSkin.customDragon(container.BossPortraitFrameTexture,container,measure)
end

local portraitChanges={"AddMaskTexture","RemoveMaskTexture"}
local function face(key,owner,container,spec,watch,visible)
    local player=key=="player"
    local portrait=container[player and "PlayerPortrait" or "Portrait"]
    local mask=container[player and "PlayerPortraitMask" or "PortraitMask"]
    local host=bbf.portraitParent(owner,container,portrait)
    if not host then return false end
    if watch and (not watch(portrait,"Texture",host,"local",portraitChanges)
        or not watch(mask,"MaskTexture",container,"local",art.textureChanges)
        or host~=container and not watch(host,"Frame",container,"local")) then return false end
    if not visible(portrait) or not visible(mask) or not visible(host) then return false end
    local parent,count=mask:GetParent(),portrait:GetNumMaskTextures()
    if not readable(parent) or parent~=container or not A.finite(count) or count~=1 then return false end
    local applied=portrait:GetMaskTexture(1)
    if not readable(applied) or applied~=mask then return false end
    local whole=player and not spec.mirrored
    if whole then
        local file,restricted,otherPath=bbf.texture(mask)
        if restricted or otherPath then return false end
        if not file or A.finite(file) then
            -- BBF marks the full-rim player mask before calling SetAllPoints.
            -- Some clients expose no path for an add-on mask.
            local marked,atlas=mask.bbfRetailMask,mask:GetAtlas()
            if not readable(marked) or marked~=true or not readable(atlas) or atlas and atlas~=""
                or spec.anchor.bbfRetailUnit~="player" then return false end
        elseif file~=roots[spec.style].."base/player-portraitmask.png" then return false end
    elseif A.edgeAtlas(mask)~="circlemask" then return false end
    if not watch then
        -- Combat uses edgeVisible alone, which ignores vertex alpha.
        return A.weatherRegionPainted(portrait) and A.weatherRegionPainted(mask)
    end
    local x,y=container:GetRect()
    local scale=container:GetEffectiveScale()
    if host~=container and not art.rect(host,x,y,232,100,scale) then return false end
    if whole then
        -- RoundFrameArt snaps FrameTexture only. Its all-points mask can
        -- retain the logical footprint while the rim reports rounded edges.
        local rx,ry=spec.anchor:GetRect()
        return art.rect(portrait,x+24,y+21,60,60,scale)
            and (art.rect(mask,rx,ry,spec.width,spec.height,scale)
                or art.rect(mask,x+17,y+14.5,198,71,scale))
    elseif player then
        return art.rect(portrait,x+26,y+23.5,58.5,58.5,scale) and art.rect(mask,x+27,y+24,56,56,scale)
    end
    return art.rect(portrait,x+148,y+23,58,58,scale) and art.rect(mask,x+148,y+23,57,57,scale)
end

function bbf.retail(key,owner,container,watch,visible)
    local rim=container.FrameTexture
    if not A.availableWeatherRegion(rim) then return end
    local style,name,flip,w,h,mod,noShadow=identify(key,rim)
    if style==nil then return end
    if not watch(container,"Frame",owner,"local") or not visible(container)
        or not watch(rim,"Texture",container,"local",bbf.rimChanges) or not style or not visible(rim) then return false end
    if key=="player" and (not readable(owner.state) or owner.state=="vehicle") then return false end
    local x,y,ow,oh=owner:GetRect()
    local scale=owner:GetEffectiveScale()
    if not (A.finite(scale) and scale>0 and A.finite(x) and A.finite(y) and art.near(ow,232)
        and art.near(oh,100) and art.rect(container,x,y,ow,oh,scale)
        and art.near(rim:GetEffectiveScale(),scale)) then return false end
    local width,height=art.unitRim(rim,x+116,y+50,w,h,scale,bbf.rimTolerance(rim,scale))
    if not width then return false end
    local spec={style=style,parent=container,anchor=rim,width=width,height=height,
        retailArt=name,mirrored=flip,big=mod and mod.big,noMana=mod and mod.noMana,noShadow=noShadow,
        ornament=ornament(key,container,watch,visible)}
    if spec.ornament==false or not face(key,owner,container,spec,watch,visible) then return false end
    if spec.ornament then
        local shape=overlay(key,container,true)
        if shape==false then return false end
        if shape then bbf.addDragon(spec,container,key,shape) end
    end
    return spec
end

function bbf.retailVisible(key,owner,container,spec)
    if key=="player" and (not readable(owner.state) or owner.state=="vehicle") then return false end
    if not A.edgeVisible(container) or container~=spec.parent then return false end
    local rim=container.FrameTexture
    if not A.edgeVisible(rim) or rim~=spec.anchor or not A.weatherRegionPainted(rim) then return false end
    local parent,rimParent=container:GetParent(),rim:GetParent()
    if not readable(parent) or parent~=owner or not readable(rimParent) or rimParent~=container then return false end
    local style,name,flip,_,_,mod,noShadow=identify(key,rim)
    if not style or flip~=spec.mirrored or noShadow~=spec.noShadow then return false end
    if style~=spec.style then
        -- BBF 2.2.6b omits Target-Rare-PortraitOn from PREPATCH_BASE.
        -- Its replacement is the Retail rare crop on the same 192x67 rim.
        local rare="Target-Rare-PortraitOn"
        if key~="target" or not (style=="retail" and name==rare or spec.style=="retail" and spec.retailArt==rare) then
            return false
        end
    end
    -- Rare targets and hidden mana change the interior only. Match the
    -- same outer rails as bbf.fit, including the shorter minus-mob frame.
    local minus="Target-MinusMob-PortraitOn"
    if (mod and mod.big)~=spec.big or (name==minus)~=(spec.retailArt==minus) then return false end
    local shape=overlay(key,container)
    if shape==false or not face(key,owner,container,spec,nil,A.edgeVisible) then return false end
    if spec.dragonBank then return not not shape,shape end
    return shape==spec.dragon
end
