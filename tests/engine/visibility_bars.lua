-- XP owns the main lip while the status container is visible. The menu
-- and bags only have immersive button weather. Each end cap has its own
-- airborne sand, with no separate horizontal wind strip.
local matrix=dofile("tests/helpers/weather_visibility.lua")
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257,false,false,
    dofile("tests/fixtures/immersive_utility_fixture.lua"))
local driver=A.profileRenderer
C.command("effect immersive")
matrix.check(C,A,{xp="full",actionbar="utility",actionmenu="utility",actionbags="utility",
    actioncapleft="rim",actioncapright="rim"})

-- Replace the whole XP lip by each exposed half, then cover both halves.
for _,side in ipairs({"Left","Right"}) do
    C.setActionBar(2,side=="Right")
    C.setActionBar(3,side=="Left")
    matrix.check(C,A,{xp="full"})
    assert(driver:boundLayout("xp")=="UI-HUD-ExperienceBar-Frame-"..side)
end
C.setActionBar(3,true)
C.run(.5,30)
assert(not driver:isBound("xp") and driver:visibleRegionCount("xp")==0)

-- With XP removed, the main bar gets the full top strip. Mix horizontal
-- rows, scaled vertical rails and the alternate faction end caps.
MainStatusTrackingBarContainer.visible=false
A.weatherProfileChanged("xp")
for n=6,8 do C.setActionBar(n,true) end
C.verticalBars(true,.8)
for _,side in ipairs({"Left","Right"}) do C.setActionCap(side,"Wyvern",7948326) end
matrix.check(C,A,{actionbar="full",actionbar2="full",actionbar3="full",actionbar4="full",
    actionbar5="full",actionbar6="full",actionbar7="full",actionbar8="full",
    actioncapleft="rim",actioncapright="rim"})
