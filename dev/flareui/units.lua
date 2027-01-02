-- FlareUI's settings preview supplies the style and one unit's dimensions.
-- Execute the layout and API getters, excluding textures, secure unit logic,
-- combat, combo points and the extra shapeshift mana row.
local function no() return false end
local function noop() end

local function layout(sim,sample,frames)
    local ring={}
    local env={
        ns={UFSample=sample,UFRing=ring}, Ring=ring, frames=frames,
        UF={SetBarStarts=noop,ShiftManaShown=no}, -- status bar fills only
        UNITS={player=true,target=true,focus=true},
        InCombatLockdown=no, IsComboShown=no, GetDb=function() return sample end,
    }
    local function unit(first,last,tail)
        return sim.block("Modules/UnitFrames.lua",first,last,env,"","\n"..(tail or ""))
    end
    local function art(first,last,tail,head)
        return sim.block("Modules/UnitFramesRing.lua",first,last,env,(head or "").."\n","\n"..(tail or ""))
    end

    -- The public portrait is smaller than the painted circle. Keep the
    -- latter as an independent check against the probe's ring bounds.
    env.RING_UNITS,env.BLIZZ,env.PLATE,env.BAR_INSET,env.RING_SHARE,
        env.PORTRAIT_SHARE,env.RowY,env.PlateRows,env.FOREVER,env.SMALL_FRAMES=
        art("local RING_UNITS =","local FOREVER_TOTEMS =",
            "return RING_UNITS,BLIZZ,PLATE,BAR_INSET,RING_SHARE,PORTRAIT_SHARE,RowY,PlateRows,FOREVER,SMALL_FRAMES")
    env.Geometry,env.PlateScale,env.Db,env.ApplyPlateScale,env.Kind,env.Readable=
        art("local function GetDb()","-- how far into the frame",
            "return Geometry,PlateScale,Db,ApplyPlateScale,Kind,Readable")
    -- Style cards apply a setup over each preset. In particular, Focus has
    -- different power heights in this layer than LayoutBars' fallback.
    env.FillSetup=art("Ring.STYLE_SETUP = {","function Ring.ApplySetup(db, style)","return FillSetup")
    env.PLATE_PRESET=art("local PLATE_PRESET = {","local PLATE_TOTEMS =","return PLATE_PRESET")
    env.FirstLook=art("local function FirstLook(style, unit)","-- A style's setup for a unit","return FirstLook")
    local circle=art("    ring:ClearAllPoints()\n    ring:SetSize(g.D, g.D)","    ring.Art:ClearAllPoints()",
        "end","return function(f,ring,g,left)")
    local portrait=art("    local size = g.D * PORTRAIT_SHARE","    ring.PortraitBack:ClearAllPoints()",
        "end","return function(f,ring,g)")
    ring.Reset=noop -- each sample starts with a new frame
    function ring.Layout(f)
        local g=env.Geometry(f)
        local widget=sim.frame(f,1,1,0,0)
        widget.Centre=sim.frame(widget,1,1,0,0)
        widget.PortraitMask={} -- the probe checks presence only
        f.RingFrame=widget
        circle(f,widget,g,g.side=="LEFT")
        portrait(f,widget,g)
    end

    -- Forever's plate is sliced horizontally and vertically. Use its own
    -- row math, mirroring, power-off branch and anchors, skipping painting.
    art("function Ring.PlatePower(f)","function Ring.PlatePowerText(f)")
    env.PlaceOnPlate=art("local function EdgeX(x, s)","local function BuildPlate(f)","return PlaceOnPlate")
    env.PlaceBar=art("local function PlaceBar(bar, f, s, flip, slot)",
        "    -- for the heal and absorb overlays (LayoutIndicators)","end\nreturn PlaceBar")
    local plateBars=art("    if power > 0 then\n        PlaceBar(f.Health,","    Ring.UpdatePlate(f)",
        "end","return function(f,s,flip,power)")
    local plateName=art("    local n = PLATE.name\n    PlaceOnPlate(plate.NameBox","    -- the glow's atlas",
        "end","return function(f,plate,s,flip)")
    function ring.LayoutPlate(f)
        local g,power=env.Geometry(f),ring.PlatePower(f)
        f.plateRows=env.PlateRows(power)
        f.PlateFrame={NameBox=sim.frame(f,1,1,0,0)}
        plateBars(f,g.s,g.side=="LEFT",power)
        plateName(f,f.PlateFrame,g.s,g.side=="LEFT")
    end

    env.INSET,env.PORTRAIT_GAP,env.SEPARATOR_HEIGHT=unit("local INSET         =","local CAST_HEIGHT",
        "return INSET,PORTRAIT_GAP,SEPARATOR_HEIGHT")
    env.GetUnitDb,env.PortraitMode,env.PortraitSpace=unit("local function GetUnitDb(unit)","-- The frame icons:",
        "return GetUnitDb,PortraitMode,PortraitSpace")
    unit("function UF.LayoutMirrored(f)","local function LayoutIndicators(f)")
    env.UpdatePortrait=function(f) f.Portrait:SetShown(env.PortraitMode(f)~="none") end
    local size=unit("local function LayoutFrame(f)","\n\n    if plate then\n        f:SetBackdrop(nil)",
        "end\nreturn LayoutFrame")
    local bars=unit("local function LayoutBars(f)","-- the bar, its line and its texts","return LayoutBars")
    sim.globals.FlareUI_UnitFramesAPI=unit("UF.PortraitAPI = {","-- Total RP 3 sent new data:",
        "return FlareUI_UnitFramesAPI")
    return env,size,bars
end

-- Root-relative UI units with a downward-positive y axis.
local function bounds(f,region)
    local x,y,_,h=f:GetRect()
    local a,b,w,d=region:GetRect()
    assert(w>0 and d>0)
    return a-x,y+h-b-d,w,d
end

return function(sim)
    local sample,frames={units={}},{}
    local env,size,bars=layout(sim,sample,frames)
    local decorate=dofile("dev/flareui/ranks.lua")(sim,env)
    for _,key in ipairs({"player","target","focus"}) do
        local function capture(name,style,settings,classification,bossMob,quest)
            -- Core.lua defaults for these three units (lines 923–945).
            if settings.showLevel==nil then settings.showLevel=true end
            sample.style,sample.units[key]=style,settings
            if settings.plateScale then env.Ring.ApplyPlateScale(settings,settings.plateScale) end
            local f=sim.frame(sim.root,1,1,300,300)
            frames[key]=f
            f.fuiUnit,f.fuiSample=key,true
            for _,part in ipairs({"Health","Power","Portrait","PortraitDivider","Separator"}) do
                f[part]=sim.frame(f,1,1,0,0)
            end
            size(f)
            bars(f)
            local params={style=style,requestedWidth=settings.width,requestedHeight=settings.height,
                portraitMode=env.PortraitMode(f),mirrorBars=settings.mirror or false}
            local _,_,healthWidth,healthHeight=bounds(f,f.Health)
            if style=="forever" then
                params.plateScale,params.platePower=settings.plateScale,env.Ring.PlatePower(f)
                params.nameLeft,params.nameTop,params.nameWidth,params.nameHeight=bounds(f,f.PlateFrame.NameBox)
            else
                params.powerHeight=settings.powerHeight or 8
                assert(healthWidth==settings.width-2*env.INSET-env.PortraitSpace(f))
                assert(healthHeight==settings.height-2*env.INSET-params.powerHeight)
            end
            assert(f.Power:IsShown()==((params.platePower or params.powerHeight)>0))
            if f.RingFrame then
                params.levelSize=settings.levelSize or 1
                params.ringSide=env.Ring.Side(f)
                params.ringLeft,params.ringTop,params.ringDiameter=bounds(f,f.RingFrame.Centre)
                if style=="flareui" then params.portraitScale=settings.portraitScale or 100 end
            end
            decorate(f,params,classification,bossMob,quest)
            sim.capture(key,name,params)
        end
        capture("addon-preset","addon",{width=key=="focus" and 160 or 240,
            height=key=="focus" and 35 or 60,powerHeight=key=="focus" and 0 or 15,mirror=key~="player"})
        capture("addon-bare","addon",{width=220,height=44})
        capture("addon-square","addon",{width=220,height=44,portrait="3d"})
        capture("addon-class","addon",{width=220,height=44,portrait="class"})
        if key~="player" then
            capture("addon-mirrored","addon",{width=220,height=44,portrait="class",mirror=true})
        end
        capture("addon-wide","addon",{width=500,height=44,portrait="3d"})
        capture("addon-tall","addon",{width=220,height=120,powerHeight=40,portrait="3d"})
        capture("addon-small","addon",{width=60,height=16,powerHeight=0})
        capture("flareui-preset","flareui",env.FirstLook("flareui",key))
        capture("flareui-wide","flareui",{width=400,height=60,powerHeight=15})
        capture("flareui-tall","flareui",{width=200,height=92,powerHeight=15})
        capture("flareui-small-ring","flareui",{width=200,height=60,portraitScale=50})
        capture("flareui-large-ring","flareui",{width=200,height=60,portraitScale=150,powerHeight=0})
        capture("forever-preset","forever",env.FirstLook("forever",key))
        capture("forever-small","forever",{width=140,plateScale=75,platePower=4})
        capture("forever-no-power","forever",{width=200,plateScale=100,platePower=0})
        capture("forever-min-clamp","forever",{width=60,plateScale=250,platePower=15})
        -- One control per sweep. Keep each bar tall enough for its power row.
        for w=60,500 do
            capture("width-"..w,"flareui",{width=w,height=60,powerHeight=12})
        end
        for h=16,120 do
            capture("height-"..h,"flareui",{width=200,height=h,powerHeight=0})
        end
        for h=0,40 do
            capture("power-"..h,"flareui",{width=200,height=60,powerHeight=h})
        end
        for s=50,150,5 do
            capture("portrait-"..s,"flareui",{width=200,height=60,powerHeight=12,portraitScale=s})
        end
        for s=75,250,5 do
            capture("plate-"..s,"forever",{width=200,plateScale=s,platePower=8})
        end
        for _,style in ipairs({"flareui","forever"}) do
            for percent=50,100,5 do
                local settings=env.FirstLook(style,key)
                settings.showLevel,settings.levelSize=true,percent/100
                capture(style.."-level-"..percent,style,settings)
            end
            local settings=env.FirstLook(style,key)
            settings.showLevel=false
            capture(style.."-no-level",style,settings)
        end
        if key~="player" then
            capture("flareui-flipped","flareui",{width=200,height=60,powerHeight=15,portraitRight=false})
            capture("forever-flipped","forever",{width=200,portraitRight=false})
            for _,side in ipairs({"left","right"}) do
                for _,style in ipairs({"flareui","forever","addon"}) do
                    local function ranked(id,classification,bossMob,quest,overrides)
                        local settings=style=="addon" and {width=220,height=44,portrait="3d"}
                            or env.FirstLook(style,key)
                        settings.portraitRight,settings.mirror=side=="right",side=="right"
                        for field,value in pairs(overrides or {}) do settings[field]=value end
                        capture(style.."-"..id.."-"..side,style,settings,classification,bossMob,quest)
                    end
                    for _,c in ipairs({"normal","elite","rare","rareelite","worldboss"}) do
                        ranked(c,c)
                    end
                    ranked("rare-boss","rare",true)
                    if style=="addon" then
                        ranked("elite-hidden","elite",false,false,{icons={classification={shown=false}}})
                        for _,height in ipairs({16,120}) do
                            for _,c in ipairs({"elite","rare","worldboss"}) do
                                ranked(c.."-bare-"..height,c,nil,false,{height=height,powerHeight=0,portrait="none"})
                            end
                        end
                    else
                        ranked("rare-quest","rare",false,true)
                        -- Mirror Bars is independent of Flip Portrait on a ring.
                        ranked("elite-reverse-fill","elite",false,false,{mirror=side=="left"})
                        for _,scale in ipairs({75,150}) do
                            ranked("rare-scale-"..scale,"rare",false,false,
                                {[style=="forever" and "plateScale" or "portraitScale"]=scale})
                        end
                    end
                end
            end
        end
    end
end
