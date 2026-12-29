local _, A = ...
local bbf, art = A.bbf, A.profileArtwork
local readable, finite = A.readableProfileValue, A.finite

-- BBF 2.2.5 classicFrames.lua and healthbarLayouts.lua. Original, HD and
-- file-backed dragon variants all use the same cropped 232 x 100 canvas.
local textures
local layouts={}
local function classicTextures()
    local files={}
    local base="interface/addons/betterblizzframes/media/classictextures/"
    local function stock(name,style,fileID)
        local path="interface/targetingframe/"..name
        files[path],files[path..".blp"]=style,style
        -- The client can expose the FileDataID alone even when lookup
        -- by legacy BLP path returns zero.
        files[fileID]=style
        if GetFileIDFromPath then
            local id=GetFileIDFromPath(path:gsub("/","\\")..".blp")
            if finite(id) and id>0 then files[id]=style end
        end
    end
    local function family(suffix,fileID,ornament)
        local name="ui-targetingframe"..suffix
        local normal={style=ornament or "classic",ornament=ornament}
        local big={style="classicBig",big=true,ornament=ornament}
        local hidden={style=normal.style,ornament=ornament,noMana=true}
        local bigHidden={style=big.style,big=true,ornament=ornament,noMana=true}
        layouts[normal.style]={normal=normal,big=big,hidden=hidden,bigHidden=bigHidden}
        stock(name,normal,fileID)
        if not ornament then stock("ui-focusframe-large",normal,322906) end
        files[base.."original/"..name..".png"]=normal
        for _,level in ipairs({"","-nolevel"}) do
            local part=name..level
            files[base..part..".png"]=normal
            files[base..part.."-retail.png"]=big
            files[base.."nomanas/"..part.."-nomana.png"]=hidden
            files[base.."nomanas/"..part.."-big-nomana.png"]=bigHidden
            if not ornament then files[base..part.."-retail-nomana.png"]=bigHidden end
        end
    end
    family("",137026)
    family("-elite",137015,"elite")
    family("-rare",137021,"rare")
    family("-rare-elite",137020,"rareElite")
    local hd=base.."motextures/"
    local name="ui-targetingframe-nolevel"
    layouts.hd={
        normal={style="classicHD",hd=true},big={style="classicHDLarge",hd=true,big=true},
        hidden={style="classicHD",hd=true,noMana=true},bigHidden={style="classicHDLarge",hd=true,big=true,noMana=true},
    }
    files[hd..name..".png"]=layouts.hd.normal
    files[hd..name.."-retail.png"]=layouts.hd.big
    files[hd.."nomanas/"..name.."-nomana.png"]=layouts.hd.hidden
    files[hd.."nomanas/"..name.."-retail-nomana.png"]=layouts.hd.bigHidden
    return files
end

-- Capture the actual file after BBF.GetClassicTexture has resolved its
-- bundled / no-level / HD replacements. The adapter's assignment observer
-- runs before any ordinary listener rechecks the prepared art in combat.
local assigned=setmetatable({},{__mode="k"})
function bbf.clearClassic()
    bbf.watchClassic=nil
    for rim in pairs(assigned) do assigned[rim]=nil end
end
local function remember(rim,file)
    if not readable(rim) then return end
    assigned[rim]=finite(file) and file or bbf.path(file) or false
end
local function clear(rim)
    if readable(rim) then assigned[rim]=false end
end
local function observe(rim,host)
    if not bbf.watchClassic or not A.availableWeatherRegion(rim)
        or assigned[rim]~=nil or type(rim.SetTexture)~="function" or not rim.GetParent then return end
    local parent=rim:GetParent()
    if not readable(parent) or parent~=host then return end
    bbf.watchClassic(rim,{"SetTexture"},remember,true)
    bbf.watchClassic(rim,{"SetColorTexture"},clear,true)
    assigned[rim]=true -- no assignment observed yet
end

local playerModes={"rare","rareElite","elite"}
local dragons={rare="rare",rareelite="rareElite",elite="elite",worldboss="elite"}
-- Already drawn at login. Use BBF's own classification (including
-- self-targets). HD dragons are separate overlays with other contours.
local function currentLayout(key,owner,rim)
    local hd=rim.bbfClassicHD=="frame"
    local db=BetterBlizzFramesDB
    if not readable(db) then return end
    if type(db)~="table" then return hd and layouts.hd.normal or layouts.classic.normal end
    local player=key=="player"
    local style
    if hd then
        style="hd"
    elseif player then
        if not readable(db.playerEliteFrame) then return end
        if db.playerEliteFrame and type(BBF.GetPlayerEliteMode)=="function" then
            local mode=BBF.GetPlayerEliteMode()
            if not finite(mode) then return end
            style=playerModes[mode]
        end
    else
        if not readable(db.hideRareDragonTexture) or not readable(db.classicFramesHDElite)
            or not readable(db.classicFramesHDTextures) then return end
        if not db.hideRareDragonTexture and not db.classicFramesHDElite and not db.classicFramesHDTextures
            and type(BBF.GetUnitClassification)=="function" then
            local classification=BBF.GetUnitClassification(key)
            if not readable(classification) then return end
            style=dragons[classification]
        end
    end
    local big,hidden
    if player then
        if type(BBF.BigPlayerHealthbar)=="function" then big=BBF.BigPlayerHealthbar() end
        hidden=db.hideUnitFramePlayerMana
    elseif type(BBF.GetHealthbarMirror)=="function" then
        -- ClassicBigTargetTexture follows the applied mirror, including
        -- while the options and the active target layout are out of sync.
        local mirror=BBF.GetHealthbarMirror(owner)
        if not readable(mirror) then return end
        local layout=mirror and mirror.layout
        if not readable(layout) then return end
        if layout then big,hidden=layout.big,layout.noMana end
    else
        if type(BBF.IsBigHealthbarActive)=="function" then big=BBF.IsBigHealthbarActive(owner) end
        hidden=db.hideUnitFrameTargetMana
    end
    if not readable(big) or not readable(hidden) then return end
    local family=layouts[style or "classic"]
    if hidden then return big and family.bigHidden or family.hidden end
    return big and family.big or family.normal
end

-- For an opaque handle require BBF's own masked backing on the unit
-- button, plus the transparent native rim. A known foreign path fails.
local function backing(key,owner,container,host,rim,watch)
    if not readable(BBF) or type(BBF)~="table" or not readable(BBF.classicFramesBuilt)
        or BBF.classicFramesBuilt~=true or not readable(rim.bbfClassicHD) then return end
    local bg,mask,stock=host.Background,host.BackgroundMask,container.FrameTexture
    if not A.availableWeatherRegion(bg) or not A.availableWeatherRegion(mask)
        or not A.availableWeatherRegion(stock) or not bg.GetNumMaskTextures
        or not bg.GetMaskTexture or not mask.GetParent or not stock.GetAlpha then return end
    if watch and not watch(stock,"Texture",container,"local") then return end
    local alpha,n=stock:GetAlpha(),bg:GetNumMaskTextures()
    if not (finite(alpha) and alpha<=.002 and finite(n) and n==1) then return end
    local p,q,applied=bg:GetParent(),mask:GetParent(),bg:GetMaskTexture(1)
    local parent=stock:GetParent()
    if not readable(parent) or parent~=container
        or not readable(p) or p~=owner or not readable(q) or q~=owner
        or not readable(applied) or applied~=mask then return end
    local file=assigned[rim]
    if file~=nil and file~=true then return textures[file] end
    return currentLayout(key,owner,rim)
end

local function artwork(key,owner,container,host,rim,watch)
    if key=="player" and (not readable(owner.state) or owner.state=="vehicle") then return end
    if not textures then textures=classicTextures() end
    local file,blocked,path=bbf.texture(rim)
    local atlas=rim:GetAtlas()
    if blocked==true or not readable(atlas) or atlas and atlas~="" then return end
    -- An explicit foreign file must never take the opaque-handle branch.
    file=path or file
    local shape=textures[file]
    if not shape and (file==nil or finite(file)) then
        shape=backing(key,owner,container,host,rim,watch)
    end
    local player=key=="player"
    if shape and art.unmasked(rim) and art.original(rim,232,100,player and 1 or .09375,
        player and .09375 or 1,0,.78125) then return shape end
end

-- PlayerElite modes 4-7 and UpdateClassicHDElite use separate C60
-- textures on both Classic and Classic HD. EliteOverlay is only a tint
-- over a dragon already baked into the Classic texture.
local function overlay(key,container,host,watch)
    local player=key=="player"
    local dragon=(player and container or host)[player and "PlayerElite" or "HDElite"]
    if not readable(dragon) then return false end
    if not dragon then return end
    if not A.availableWeatherRegion(dragon)
        or watch and not watch(dragon,"Texture",nil,"local",art.textureChanges) then return false end
    local shown=dragon:IsShown()
    if not readable(shown) then return false end
    if not shown or not A.weatherRegionPainted(dragon) then return end
    local parent=dragon:GetParent()
    if not readable(parent) or parent~=host or not art.unmasked(dragon) then return false end
    local shape=bbf.dragonAtlas(dragon)
    if not shape then return false end
    if watch then
        local wing=shape=="winged"
        local width=wing and 107 or (player and 99 or 97.5)
        local height=wing and 92 or (player and 103 or 102)
        local dx=player and (wing and -6 or 3) or (wing and 32 or 22)
        local dy=player and (wing and -7 or -2) or (wing and 15 or 20)
        local point=player and "TOPLEFT" or "TOPRIGHT"
        local relative=player and host or container.Portrait
        if not player and not watch(relative,"Texture",nil,"local") then return false end
        local x,y=host:GetRect()
        -- The target's 62-unit portrait is inset 23 from the right and
        -- 22 from the top, even when Big Debuffs reparents it.
        if not player then x,y=x+232-23-width,y-22 end
        if not art.anchored(dragon,point,relative,point,dx,dy)
            or not art.rect(dragon,x+dx,y+100+dy-height,width,height,host:GetEffectiveScale()) then return false end
    end
    return shape,dragon
end

function bbf.classic(key,owner,container,watch,visible)
    local host=owner.ClassicFrame
    if not readable(host) then return false end
    if not host then return end
    -- BBF makes the Blizzard rim transparent and paints a sibling instead.
    -- Observe that sibling before inspecting its current art so a vehicle
    -- swap can wake the normal frame again.
    if not watch(host,"Frame",owner,"local") or not visible(host) then return false end
    local rim=host.Texture
    observe(rim,host)
    if not watch(rim,"Texture",host,"local",bbf.rimChanges)
        or not visible(rim) then return false end
    local shape=artwork(key,owner,container,host,rim,watch)
    if not shape then return false end
    local scale=owner:GetEffectiveScale()
    local x,y,w,h=owner:GetRect()
    if not (finite(scale) and scale>0 and finite(x) and finite(y)
        and art.near(w,232) and art.near(h,100) and art.rect(host,x,y,w,h,scale)
        and art.near(rim:GetEffectiveScale(),scale)) then return false end
    local dx=key=="player" and -19 or 20
    local aw,ah=art.unitRim(rim,x+dx+116,y+42,232,100,scale,bbf.rimTolerance(rim,scale))
    if not aw then return false end
    local name,dragon=overlay(key,container,host,watch)
    if name==false or name and shape.ornament then return false end
    local spec={style=shape.style,parent=host,anchor=rim,width=aw,height=ah,
        ornament=shape.ornament,big=shape.big,hd=shape.hd,noMana=shape.noMana}
    if name then
        spec.overlay=dragon
        bbf.addDragon(spec,container,key,name,dragon,rim)
    end
    return spec
end

function bbf.classicVisible(key,owner,container,spec)
    local host,rim=spec.parent,spec.anchor
    if not readable(owner.ClassicFrame) or owner.ClassicFrame~=host or not A.edgeVisible(host)
        or not readable(host.Texture) or host.Texture~=rim or not A.edgeVisible(rim)
        or not A.weatherRegionPainted(rim) then return false end
    -- Same rails can survive a combat swap, but the active dragon
    -- selects its own prebuilt contour even when the UVs are identical.
    local parent,anchorParent=host:GetParent(),rim:GetParent()
    if not readable(parent) or parent~=owner or not readable(anchorParent) or anchorParent~=host then return false end
    local shape=artwork(key,owner,container,host,rim)
    -- Hiding mana removes the inner divider but leaves both outer edges
    -- and the portrait in place, including the HD and large variants.
    if not shape or shape.big~=spec.big or shape.hd~=spec.hd then return false end
    -- Separate ornaments have different anchors. Only reuse the fitted
    -- overlay while its own region and atlas still match.
    local name,dragon=overlay(key,container,host)
    if name~=spec.dragon or dragon~=spec.overlay or name and shape.ornament then return false end
    return true,shape.ornament or "classic"
end
