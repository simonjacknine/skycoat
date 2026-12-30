local _,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local parent,anchor,profile,w,h=A.resolveWeatherProfile("target")
local seeds={6257,6258,6264,6269}
local function bind(scale)
    local view=A.newProfilePlayback()
    assert(view:bind(parent,anchor,profile,w*scale,h*scale,nil,3))
    assert(#view.snowCovers==4,"TargetFrame needs four coordinated snow covers")
    return view
end
local function pose(view,s,broken,event,repair)
    view:setClass("snow",s.snow,0,s.melt>0,event,false,.1,broken,s.snowlipBreakAmount,s,repair)
    for _,row in ipairs(view.snowCovers) do
        assert((row.shown==true)==(row==view.activeCover))
        if row~=view.activeCover then assert(not row.flight.shown) end
    end
    return view.activeCover
end
local function deposit(seed)
    local s=A.newWeatherState(seed)
    A.advanceWeather(s,0,"snow",3,1,200,false,-12)
    return s
end
-- Both live outcomes must remain possible for each motif. Test mode forces
-- a release and cannot reveal correlations between the two random draws.
A.runtime.mode="live"
local drops,holds={},{}
local view=bind(1)
for seed=1,300 do
    local s=deposit(seed)
    local row=pose(view,s,false)
    s.snowlipBreakAmount=1
    pose(view,s,true,true)
    for i,cover in ipairs(view.snowCovers) do
        if cover==row then
            if row.flight.shown then drops[i]=seed else holds[i]=seed end
        end
    end
    s.snow=0
    assert(not pose(view,s,false))
end
for i=1,4 do assert(drops[i] and holds[i],"biased target release for V0"..i) end
for _,scale in ipairs({.75,1}) do
    view=bind(scale)
    for i,seed in ipairs(seeds) do
        local tag="V0"..i
        local suffix=i==1 and "" or tag
        for phase=7,9 do
            local s=deposit(seed)
            s.snow=(phase-.15)/9
            local row=pose(view,s,false)
            assert(row==view.snowCovers[i],"wrong target cover for seed "..seed)
            local split=row.split
            local stage=split.stages[phase-6]
            assert(row.path==row.phases[phase] and stage.phase==phase)
            assert(row.path:find((phase==9 and "S02Full" or "S02Grow"..phase)..suffix..".tga",1,true))
            local book=split.flipbook
            local flight=row.flight
            assert(flight.texture.x==row.texture.x+scale*book.offsetX)
            assert(flight.texture.y==row.texture.y+scale*book.offsetY)
            assert(flight.texture.w==book.width*scale and flight.texture.h==book.height*scale)
            assert((book.offsetX<0)==(i%2==0))
            s.snowlipBreakAmount=s.snow
            pose(view,s,true,true)
            assert(row.path==stage.rest and flight.shown and flight.path==stage.texture)
            assert(flight.path:find("S04"..tag.."Motion.tga",1,true))
            flight.group.scripts.OnFinished()
            s.snow,s.melt=.36,.7
            assert(pose(view,s,true).path==stage.after[4])
            -- Restore a partially melted edge without replaying the initial burst.
            view:bind(nil)
            view=bind(scale)
            row=pose(view,s,true)
            assert(row.path==stage.after[4] and not row.flight.shown)
            s.melt=0
            for step,mass in ipairs({.92,.95,.98}) do
                s.snow=mass
                assert(pose(view,s,true,false,step).path:find("S04"..tag.."Repair"..step..".tga",1,true))
            end
            s.snow=1
            assert(pose(view,s,false).path:find("S02Full"..suffix..".tga",1,true))
            s.melt=.7
            for step=8,1,-1 do
                s.snow=step/9
                assert(pose(view,s,false).path:find("R05Thaw"..step..suffix..".tga",1,true))
            end
            s.snow=0
            assert(not pose(view,s,false))
        end
    end
end
-- Exercise real module events and the model-owned motif through a switch
-- to a hidden target and back. No stale flight or replacement bank.
for i,seed in ipairs(seeds) do
    local C,addon,groups=dofile("tests/fixtures/player_winter_fixture.lua")(seed,true,true)
    C.command("seed "..seed)
    C.command("test night snow heavy")
    C.command("temperature cold")
    C.run(100,30)
    local host=TargetFrame.TargetFrameContainer
    local panel
    for _,g in ipairs(groups) do
        if g.texture.owner.parent==host then panel=g.texture.owner; break end
    end
    local function visible(name)
        for _,tex in ipairs(panel.textures) do
            if tex.shown and tex.path:find("/"..name,1,true) then return true end
        end
    end
    local cover=addon.runtime.sim.coverSeed
    local tag="V0"..i
    local full="S02Full"..(i==1 and "" or tag)
    assert(visible(full))
    C.command("weather wind")
    C.run(.4,30)
    assert(visible("S04"..tag.."Motion"))
    C.unitTargetExists=false
    C.event("PLAYER_TARGET_CHANGED")
    C.run(.4,30)
    assert(not addon.profileRenderer:isBound("target") and not visible("S04"))
    C.unitTargetExists=true
    C.event("PLAYER_TARGET_CHANGED")
    C.run(.4,30)
    assert(visible("S04"..tag.."Rest9") and not visible("S04"..tag.."Motion"))
    assert(cover==addon.runtime.sim.coverSeed)
end
print("Target C60 covers: four stable draws, twelve releases, both scales, rebind, regrowth and thaw.")
