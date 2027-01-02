-- FlareUI 7.4.12. Rounded native boxes, relative to the unit, with y down.
-- The Studio capture includes transparent space outside the painted ring.
local spec=dofile("tests/contracts/Skycoat_FlareUI_fixture.lua")
local C,A=spec.open("early",{measureOnly=true,saved={tracker=false,effectSetupComplete=true,
    effekt=3,seed=6257,seedRandom=false,player=true,target=true}})
local driver=A.profileRenderer
local metadata=C_AddOns.GetAddOnMetadata
function C_AddOns.GetAddOnMetadata(name,field)
    if name=="FlareUI" and field=="Version" then return "7.4.12" end
    return metadata(name,field)
end
function GetBuildInfo() return "offline","0","",16001 end
local units={}
FlareUI={db={profile={}},UnitFrames={}}
FlareUI_UnitFramesAPI={version=1,GetFrame=function(_,key) return units[key] end,
    GetPortrait=function(_,key) return units[key].Portrait,units[key].RingFrame~=nil end}

local function make(key,style,scale)
    local left=key=="player"
    local plate=style=="Forever"
    local modern=style=="Modern" or style=="Square"
    local w,h=modern and (left and 220 or 240) or 200,plate and 64 or 60
    local f=C.native(UIParent,"Button",500,400,w,h)
    f.scale=scale
    local function box(x,y,width,height)
        if not left then x=w-x-width end
        return C.native(f,"Frame",500-w/2+x+width/2,400+h/2-y-height/2,width,height)
    end
    f.Overlay=box(0,0,w,h)
    if not modern then
        local x,y=plate and -36.85 or -22.46,plate and 33.45 or 30
        f.Portrait=box(x-36,y-36,72,72)
        f.RingFrame={Centre=box(x-40,y-40,80,80),Icons=box(0,0,w,h)}
    end
    if plate then
        f.PlateFrame={NameBox=box(7.77,3.88,188.35,16.11)}
        f.Health,f.Power=box(8.15,22.58,186.93,21.87),box(8.15,47.17,186.93,11.52)
    else
        local d=modern and 1 or 0
        f.Border=box(d,d,w-2*d,h-2*d)
        local inset=style=="Square" and 52 or 0
        if inset>0 then f.Portrait=box(4,4,inset,inset) end
        f.Health=box(4+inset,4,w-8-inset,modern and 37 or 40)
        f.Power=box(4+inset,modern and 41 or 44,w-8-inset,modern and 15 or 12)
    end
    local scripts={}
    function f.Power:HookScript(event,fn) scripts[event]=fn end
    function f.Power:SetShown(shown)
        self.visible=shown
        local fn=scripts[shown and "OnShow" or "OnHide"]
        if fn then fn(self) end
    end
    return f
end

local function check(key,style)
    local label=style.." "..key
    local profile=assert(driver:boundPlayback(key),label).profile
    local snow,rain,sand,upper,lower,glass,fringe,tip
    for _,row in ipairs(profile.layers) do
        if row.class=="snow" and row.phases[1]:find("RailS02",1,true) then snow=row
        elseif row.class=="rain" and row.width>150 then rain=row
        elseif row.class=="sand" and row.width>150 then sand=row
        elseif row.class=="rainfilm" and row.width>150 then
            if row.y>-20 then upper=row else lower=row end
        elseif row.class=="ice" and row.glass then glass=row
        elseif row.class=="icefringe" then fringe=row
        elseif row.class=="icicle" then tip=row end
    end
    local top,bottom=2.7,57.3
    if style=="Forever" then top,bottom=1,61.3 end
    local function near(actual,expected,what)
        assert(math.abs(actual-expected)<.6,label.." "..what.." at "..actual)
    end
    near(12-snow.y,top,"snow")
    near(2.5-upper.y,top,"upper film")
    near(2.5-lower.y,bottom,"lower film")
    near(2.4-fringe.y,bottom,"fringe")
    near(2-tip.y,bottom,"hanging tip")
    near(snow.x,upper.x,"snow start")
    near(snow.width,upper.width,"snow width")
    near(37-rain.y,top,"rain impact")
    near(rain.x,upper.x,"rain start")
    near(rain.width,upper.width,"rain width")
    -- The sand sheet includes transparent margins around its 269-unit ledge.
    near(25-sand.y,top,"sand")
    near(sand.x+8*sand.width/288,upper.x,"sand start")
    near(269*sand.width/288,upper.width,"sand width")
    local function inside(row)
        return key=="player" and row.x or profile.width-row.x-row.width
    end
    if style=="Forever" then
        assert(inside(upper)<-11 and inside(upper)>-18,label.." broken upper shoulder")
        assert(inside(lower)<-5 and inside(lower)>-11,label.." broken lower shoulder")
    elseif style=="FlareUI" then
        assert(inside(upper)>3 and inside(upper)<9,label.." disconnected shoulder")
    else
        near(upper.x,2.5,"left edge")
        near(upper.x+upper.width,profile.width-2.5,"right edge")
    end
    if style=="Modern" or style=="Square" then assert(not glass,label.." phantom round portrait")
    else assert(glass and (glass.mirrorX==true)==(key=="target"),label.." unmasked level disc") end
    local edge,drip,ring,pendant,air,divider,release,wind
    local cx=style=="Forever" and -36.85 or -22.46
    local function centre(row) return inside(row)+row.width/2 end
    for _,row in ipairs(profile.layers) do
        if row.class=="rainfilm" and row.loop and row.loop.water then
            if centre(row)>profile.width-6 and row.height>20 then edge=true end
            if math.abs(centre(row)-56)<3 then divider=true end
            if centre(row)<cx-12 then ring=true end
        elseif row.class=="runoff" and row.loop and row.loop.water and -row.y+row.height>bottom+14 then
            if centre(row)>profile.width-6 then drip=true end
            if math.abs(centre(row)-56)<3 then release=true end
            if math.abs(centre(row)-cx)<8 then pendant=true end
        elseif row.class=="wind" then
            assert(not wind,label.." double wind")
            wind=row
        elseif row.class=="snowfall" and row.loop.byAmount and #row.phases>1 then air=row end
    end
    local stem=key=="player" and "PlayerW01.tga" or "TargetW01.tga"
    assert(wind and wind.phases[1]:find(stem,1,true),label.." tracker mask in wind")
    assert(wind.motionVariants and #wind.motionVariants[wind.phases[1]]==3,label.." lost wind variants")
    assert(wind.x<0 and wind.x+wind.width>profile.width,label.." wind cut off at the bar")
    if style=="FlareUI" or style=="Forever" then
        assert(inside(wind)<cx-40,label.." wind misses portrait")
    end
    assert(edge and drip,label.." missing moving edge film or falling drops")
    if style=="Square" then
        assert(divider and release,label.." missing square portrait drainage")
    elseif style~="Modern" then
        assert(ring and pendant,label.." missing moving portrait film or falling drops")
        assert(air and inside(air)<cx-30,label.." no density-sensitive snow over the portrait")
    end
    local hp=style=="Forever" and 22.58 or 4
    local frost,flakes,tile,faceFlakes,title
    for _,row in ipairs(profile.immersive) do
        if row.class=="snow" and math.abs(row.width-52)<.01 then tile=row end
        if row.class=="snowfall" and row.width<80 then faceFlakes=true end
        if style=="Forever" and row.width>150 and -row.y<hp-.01 then
            assert(-row.y+row.height<=hp,label.." name weather across health")
            if row.class=="snow" then title=true end
        end
        if row.width>150 then
            if style=="FlareUI" then assert(inside(row)>=17,label.." interior across portrait") end
            if row.class=="ice" and row.height>20 then frost=row end
            if row.class=="snowfall" and row.height>20 then flakes=row end
        end
    end
    assert(frost and flakes and flakes.height>=20,label.." shallow health weather")
    if style=="Square" then near(inside(assert(tile,label.." missing square glass")),4,"square glass") end
    assert((faceFlakes==true)==(style~="Modern"),label.." wrong portrait snowfall")
    if style=="Forever" then assert(title,label.." bare name ledge") end
    near(-frost.y,hp,"health frost")
    assert(-frost.y+frost.height<=bottom+1,label.." interior beyond lower rail")
end

local function playing(view,class,path)
    for _,row in ipairs(view.classes[class] or {}) do
        local t=row.texture
        if row.shown and t.shown and t.path==path and t.alpha>0 and t.owner:IsVisible()
            and row.repeatGroup and row.repeatGroup.playing then return t.alpha end
    end
end

-- Verify the texture and visible part of the sheet actually drawn. A shared
-- player image on both units loses the target's more pronounced inner banks.
local function checkSnow(key,style,tier)
    local label=style.." "..key
    local view=driver:boundPlayback(key)
    local stem=key=="player" and "PlayerLip" or "TargetLip"
    local tops=style=="Forever" and {3.88,22.58,47.17} or {4,style=="FlareUI" and 44 or 41}
    local seen,accents={},0
    for _,row in ipairs(view.classes.snow or {}) do
        local tex=row.texture
        if tex.shown and tex.w>140 and tex.path:find("S03Full",1,true) then
            local player=key=="player"
            assert(tex.path==(player and "PlayerFrame/Winter/S03Full" or "Target/PortraitOnC60/S03Full"))
            assert(tex.uv and tex.h<8 and tex.alpha==1,label.." unmasked metal seam")
            accents=accents+1
        elseif tex.shown and tex.w>140 and tex.y<0 then
            assert(tex.path=="Immersive/HUD/"..stem.."Full",label.." wrong snow on bar "..tex.path)
            assert(tex.alpha==1,label.." dimmed native snow")
            assert(tex.uv,label.." uncut snow sheet")
            local l,r,t,b=unpack(tex.uv)
            assert((key=="player" and l>.33 and r>.98) or (key=="target" and l<.03 and r<.67),
                label.." portrait leaking into bars")
            local ix=t>.6 and #tops or t>.3 and #tops-1 or 1
            assert(not seen[ix] and math.abs(tex.y+tops[ix])<.1,label.." misplaced bank")
            assert(math.abs(tex.h-65*(b-t))<.1,label.." stretched native snow")
            seen[ix]=true
        end
    end
    local expected=key=="target" and 1 or style=="Forever" and 3 or 2
    assert(accents==(tier==3 and expected or 0),label.." missing or duplicate snow on metal seams")
    for i=1,#tops do assert((seen[i]==true)==(tier==3),label.." snow tier "..tier.." strip "..i) end
end

local function playback(style)
    local round=style=="FlareUI" or style=="Forever"
    local keys={"player","target"}
    for tier=1,3 do
        for _,k in ipairs(keys) do A.setSurfaceProfile(k,tier) end
        C.command("temperature cold")
        local previous={player=0,target=0}
        for i,amount in ipairs({"light","moderate","heavy"}) do
            C.command("test night snow "..amount)
            C.run(7,20)
            for _,k in ipairs(keys) do
                local view=driver:boundPlayback(k)
                local label=style.." "..k.." tier "..tier.." "..amount
                local path="PlayerFrame/Winter/S01"..({"D2","D4",""})[i]
                assert(view.tier==tier and playing(view,"snowfall",path),label.." density")
                local inside=playing(view,"snowfall","Immersive/BBF/Flakes")
                if tier==3 then
                    assert(inside and inside>previous[k],label.." foreground")
                    previous[k]=inside
                else assert(not inside,label.." unexpected foreground") end
            end
        end
        C.run(35,20)
        for _,k in ipairs(keys) do checkSnow(k,style,tier) end
        C.command("temperature auto")
        C.command("test day rain heavy")
        C.run(8,20)
        for _,k in ipairs(keys) do
            local view=driver:boundPlayback(k)
            local label=style.." "..k.." tier "..tier
            local left=k=="player"
            local stem=left and "Rain/Player" or "Rain/Target"
            assert(playing(view,"rainfilm",stem.."ArcR03Lane"..(left and 10 or 9)),label.." edge")
            local drip=playing(view,"runoff",stem..(left and "R04Lane7" or "R04"))
            assert((drip~=nil)==(tier>=2),label.." edge release")
            if round then
                assert(playing(view,"rainfilm",stem.."ArcR03Lane3"),label.." rim")
                local pendant=playing(view,"runoff",stem..(left and "R04" or "R04Lane7"))
                assert((pendant~=nil)==(tier>=2),label.." rim release")
            end
        end
    end
end

for _,scale in ipairs({.64,1}) do
    for _,style in ipairs({"FlareUI","Forever","Modern","Square"}) do
        for _,key in ipairs({"player","target"}) do units[key]=make(key,style,scale) end
        C.event("PLAYER_ENTERING_WORLD",false,false)
        C.run(.45,20)
        for _,key in ipairs({"player","target"}) do check(key,style) end
        if scale==1 then playback(style) end
        if style=="Forever" then
            for _,key in ipairs({"player","target"}) do
                -- A resource strip can disappear without changing the
                -- root size or firing a public portrait callback.
                units[key].Power:SetShown(false)
            end
            C.run(.45,20)
            local hidden={}
            for _,key in ipairs({"player","target"}) do
                local view=driver:boundPlayback(key)
                hidden[key]=view.profile
                local banks=0
                for _,row in ipairs(view.profile.immersive) do
                    if row.width>150 and (row.class=="snow" or row.class=="ice") then
                        assert(row.height<22,key.." two-row deposit with hidden power")
                        if row.class=="snow" and row.phases[1]:find("LipGrow",1,true) then
                            assert(-row.y<23,key.." snow on hidden resource bar")
                            banks=banks+1
                        end
                    end
                end
                assert(banks==2,key.." missing name or health snow with hidden power")
                units[key].Power:SetShown(true)
            end
            C.run(.45,20)
            for _,key in ipairs({"player","target"}) do
                assert(driver:boundPlayback(key).profile~=hidden[key],key.." resource weather not restored")
                check(key,style)
            end
        end
    end
end
-- An older renderer would draw the entire native sheet once per bar.
local adapter=C.addons.Skycoat_FlareUI
A.supportsSourceUV=nil
adapter.install(assert(adapter.running))
C.run(.45,20)
local status,reason=SkycoatWeatherProfiles.GetIntegrationState("FlareUI")
assert(status=="FAILED" and reason:find("matching versions",1,true),reason or status)
SlashCmdList.SKYCOATFLARE("stop")
