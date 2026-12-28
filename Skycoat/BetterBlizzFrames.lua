local _, A = ...
local art, readable = A.profileArtwork, A.readableProfileValue

local function rimTolerance(region,scale)
    local rounded=region.bbfPixelRounded
    if not readable(rounded) or rounded~=true or not (PixelUtil and PixelUtil.GetPixelToUIUnitFactor) then return end
    local factor=PixelUtil.GetPixelToUIUnitFactor()
    if A.finite(factor) and factor>0 then return factor/scale+.01 end
end

local portraitChanges={"SetParent","SetScale","SetPoint","ClearAllPoints","AddMaskTexture","RemoveMaskTexture"}
local function playerSkin(container,rim,watch,changed,x,y,scale)
    local rounded=rim.bbfPixelRounded
    if not readable(rounded) then return false end
    if rounded~=true then return true end
    local portrait,mask=container.PlayerPortrait,container.PlayerPortraitMask
    if watch then
        if not watch(portrait,true) or not watch(mask,true) then return false end
        -- Ignore the frequent portrait image updates. Only its shape matters.
        A.watchWeatherMethods("player",portrait,portraitChanges,changed)
        A.watchWeatherMethods("player",mask,portraitChanges,changed)
        A.watchWeatherMethods("player",mask,art.textureChanges,changed)
    end
    if not A.edgeVisible(portrait) or not A.edgeVisible(mask)
        or portrait:GetParent()~=container or mask:GetParent()~=container
        or A.edgeAtlas(mask)~="ui-hud-unitframe-player-portrait-mask" then return false end
    if portrait.GetNumMaskTextures then
        local count=portrait:GetNumMaskTextures()
        if not A.finite(count) or count~=1 then return false end
        local applied=portrait:GetMaskTexture(1)
        if not readable(applied) or applied~=mask then return false end
    end
    if not watch then return true end -- combat visibility check
    local px,py,w,h=portrait:GetRect()
    local mx,my,mw,mh=mask:GetRect()
    local near=art.near
    return near(portrait:GetEffectiveScale(),scale) and near(mask:GetEffectiveScale(),scale)
        and near(w,60) and near(h,60) and near(mw,60) and near(mh,60)
        and near(px,x+24) and near(py,y+21) and near(mx,x+24) and near(my,y+21)
end

-- Forever 2.2.5, healthbarLayouts.lua (SetTargetPlayerArt).
-- The original two-point CircleMask continues to follow the portrait.
local target={
    id="BetterBlizzFrames-Target-PlayerPortrait", width=198,height=71,x=1,y=2,
    portraitSize=60,portraitX=-24,portraitY=-16.5,
}
local playerAtlas="UI-HUD-UnitFrame-Player-PortraitOn"
local root="interface/addons/betterblizzframes/media/forevertextures/player-portraiton"
-- Reduced and NoNameBg move the upper rail, despite identical canvas sizes.
local files={
    [root..".png"]=true, [root.."-nomana.png"]=true,
    [root.."-bighealthbar.png"]=true, [root.."-bighealthbar-nomana.png"]=true,
}

local function path(value)
    if readable(value) and type(value)=="string" then return value:lower():gsub("\\","/") end
end

local function texture(region)
    local file=region:GetTextureFileID()
    if not readable(file) then return end
    if file==nil or file==0 then
        if region.GetTexture then file=region:GetTexture() end
        if not readable(file) then return end
        if (file==nil or file==0 or file=="") and region.GetTextureFilePath then
            file=region:GetTextureFilePath()
        end
    end
    if A.finite(file) and file>0 then return file end
    return path(file)
end

function target.matches(region)
    local marked=region.bbfPlayerArt
    if not readable(marked) or marked~=true then return false end
    local atlas=region:GetAtlas()
    if not readable(atlas) or atlas and atlas~="" then return false end
    local file=texture(region)
    if not file then return false end
    if files[file] then return art.original(region,target.width,target.height,1,0,0,1) end
    -- SetTexture on the player atlas preserves only its file and UV crop.
    local info=C_Texture.GetAtlasInfo(playerAtlas)
    if not readable(info) or not info or not art.near(info.width,target.width) or not art.near(info.height,target.height)
        or not readable(info.file) or not readable(info.filename) then return false end
    local source=info.file or info.filename
    if file~=source and file~=path(source) then return false end
    local l,r,u,b=info.leftTexCoord,info.rightTexCoord,info.topTexCoord,info.bottomTexCoord
    return A.finite(l) and A.finite(r) and A.finite(u) and A.finite(b) and l<r and u<b
        and art.original(region,target.width,target.height,r,l,u,b)
end

-- C60 -> mirrored player artwork. Map the left end and ring center on X,
-- the two rails on Y. Express the new canvas in C60 units so playback can
-- apply the same scale to the layers, detached fragments and motion paths.
local sx=(161.5-2.5)/(157.5-2.7)
local sy=(60-11.5)/(55.2-8.4)
local dx,dy=2.5/sx-2.7,8.4-11.5/sy
-- The portrait frost variants have a separate anchor on the circular rim.
local portraitDY=32.5-35.5/sy
local function shifted(rows,offsetY)
    if not rows then return end
    local result={}
    for i,layer in ipairs(rows) do
        local row={}
        for k,v in pairs(layer) do row[k]=v end
        row.x,row.y=layer.x+dx,layer.y+offsetY
        result[i]=row
    end
    return result
end

local cachedSource,cachedProfile
function target.fit(source)
    if source==cachedSource then return cachedProfile end
    if source.width~=194 or source.height~=68 then return end
    local profile={}
    for k,v in pairs(source) do profile[k]=v end
    profile.width,profile.height=target.width/sx,target.height/sy
    profile.layers=shifted(source.layers,dy)
    profile.immersive=shifted(source.immersive,dy)
    if source.variants then
        profile.variants={}
        for i,rows in ipairs(source.variants) do profile.variants[i]=shifted(rows,portraitDY) end
    end
    cachedSource,cachedProfile=source,profile
    return profile
end

A.whenAddonLoaded("BetterBlizzFrames",function()
    art.rimChanges={"SetRoundLayoutToNearestPixel"}
    for _,method in ipairs(art.textureChanges) do table.insert(art.rimChanges,method) end
    art.rimTolerance=rimTolerance
    art.playerSkin=playerSkin
    art.targetSkin=target
    if A.weatherProfileChanged then
        for _,key in ipairs({"player","target"}) do
            if A.builtinWeatherTargetActive(key) then A.weatherProfileChanged(key) end
        end
    end
end)
