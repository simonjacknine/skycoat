-- Replay the live classification branches on a frame laid out with sample
-- settings. Unit state and Blizzard atlas dimensions are explicit inputs.
-- Sizes in UI units from Ketho/BlizzardInterfaceResources AtlasInfo.lua at
-- e230342a476eb4ef484ba7b34adc0da6ecc6acc1, see the native Elite README.
local sizes={
    ["UI-HUD-UnitFrame-SmallCircle"]={39,39},
    ["UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star"]={26,26},
    ["UI-HUD-UnitFrame-Target-PortraitOn-Boss-Quest"]={26,26},
    ["UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold"]={100,100},
    ["UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged"]={110,90},
    ["UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged"]={110,89},
}
local function noop() end

return function(sim,env)
    local function ring(start,stop,suffix,prefix)
        return sim.block("Modules/UnitFramesRing.lua",start,stop,env,prefix,suffix)
    end
    local function unit(start,stop,suffix,prefix)
        return sim.block("Modules/UnitFrames.lua",start,stop,env,prefix,suffix)
    end
    local state
    env.canaccessvalue=function() return true end
    env.UnitClassification=function() return state.classification end
    env.UnitIsBossMob=function() return state.bossMob end
    env.ns.EditPreviewing=function() return false end
    env.C_Texture={GetAtlasInfo=function(atlas)
        local size=assert(sizes[atlas],atlas)
        return {width=size[1],height=size[2]}
    end}
    sim.block("Modules/UnitFramesDragon.lua","local Dragon = {}",nil,env)
    env.BLIZZ_FRAME_W=ring("local SAMPLE_BOSS_ART =","local SKULL =","return BLIZZ_FRAME_W")
    env.GetBossPortraitFrameData=function(_,classification)
        -- Camelot/TargetFrameUtils.lua checks UnitIsBossMob first. Reuse
        -- FlareUI's sample atlas names and exact native TOPRIGHT offsets.
        if state.bossMob then return env.Ring.SampleBossArt(1) end
        if classification=="rare" or classification=="rareelite" then return env.Ring.SampleBossArt(5) end
        if classification=="elite" then return env.Ring.SampleBossArt(4) end
    end
    env.Ring.TintPlateArt=noop
    env.SetAtlasSafe=ring("Ring.atlasFound = {}","-- The ring and level disc stand","return SetAtlasSafe")
    env.Place=ring("local function Place(f, g, e, atlasOverride)","-- The PvP crest's centre","return Place")
    env.PlaceRegion=ring("local function PlaceRegion(","-- An addon that draws on the portraits","return PlaceRegion")
    env.LEVEL_SCALE=ring("local LEVEL_SCALE =","-- Each style keeps","return LEVEL_SCALE")
    ring("function Ring.LayoutLevel(f, g)","-- the skull and the number at the disc",
        "ring.Disc:SetShown(own and own.showLevel) end")
    env.ICON_KEYS=ring("local ICON_KEYS =","-- 2. HELPERS","return ICON_KEYS")
    ring("function Ring.IconSpot(f, key)","-- 6.")
    ring("-- the elite / rare frame, as Forever picks it","-- the level disc's skull","end",[[
        function Ring.Update(f)
        local unit,ring,blizz=f.fuiUnit,f.RingFrame,BLIZZ[f.fuiUnit]
        local exists,sample=true,false
    ]])
    env.ICON_UI=unit("local ICON_UI = {","-- The icons a frame has","return ICON_UI","local _G,L={},{}\n")
    env.ICON_UI.UpdateReady,env.ICON_UI.Preview,env.ICON_UI.UpdatePvPTimer=noop,noop,noop
    env.ICON_UI.QuestShown=function() return state.questObjective end
    unit("function ICON_UI.Store(","-- Where the pet's happiness")
    unit("function ICON_UI.Shown(","-- Threat Glow / Combat Glow")
    unit("function ICON_UI.Place(","-- Percent curve")
    unit("local function LayoutIndicators(f)","-- FlareUI's own placement","end\nLayoutRingIcons=LayoutIndicators")
    env.SetIconArt=function(tex,atlas) tex:SetAtlas(atlas) end
    local update=unit("if f.ClassIcon then\n        -- Addon Style: Blizzard","-- The Elite & Rare icon's spot",nil,
        "return function(f) local unit,readable=f.fuiUnit,Readable\n")

    return function(f,params,classification,bossMob,quest)
        state=params
        params.classification=classification or "normal"
        params.bossMob=bossMob or classification=="worldboss"
        params.questObjective=quest==true
        f.Overlay=sim.frame(f)
        f.Overlay:SetAllPoints()
        local r=f.RingFrame
        if r then
            -- Live decorations sit above the portrait and its overlay.
            r.Icons=sim.frame(r)
            r.Icons:SetAllPoints(f)
            r.Icons:SetFrameLevel(f:GetFrameLevel()+36)
            r.Boss=r.Icons:CreateTexture()
            r.Boss:Hide()
            r.Disc=sim.frame(r)
            env.Ring.LayoutLevel(f)
            params.levelDisc=r.Disc:IsShown()
        end
        if f.fuiUnit=="player" then
            assert(not classification and not env.Ring.ShowsRank(f))
            return
        end
        f.ClassIcon=f.Overlay:CreateTexture()
        f.QuestIcon=f.Overlay:CreateTexture()
        if r then env.LayoutRingIcons(f) end
        update(f)
        if r then
            if r.Boss:IsShown() then
                params.rankAtlas=r.Boss:GetAtlas()
                params.rankSide=params.ringSide
                params.rankKind=env.ns.UFDragon.Kind(f.fuiUnit)
            end
        else
            params.classificationEnabled=env.ICON_UI.Shown(f.fuiUnit,"classification")
            local d=f.FUIDragon
            if d then
                params.rankKind,params.rankSide,params.dragonTiles=d.kind,d.side,#d.run
            end
        end
    end
end
