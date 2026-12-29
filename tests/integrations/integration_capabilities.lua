-- Two surfaces share exactly the same preset. Filtering one must leave the
-- other intact, including its selected variant and Immersive rows.
local C=dofile("tests/client.lua")
dofile("tests/fixtures/native_flight_fixture.lua")()
SkycoatDB={effectSetupComplete=true,effekt=3}
local A=C.load()
local api=SkycoatWeatherProfiles
local views,newView={},A.newProfilePlayback
function A.newProfilePlayback(key)
    local view=newView(key)
    views[key]=view
    return view
end
api.RegisterParticleClass({id="dust",label="Dust",signals={snow="fall"}})
api.RegisterParticleClass({id="snowslide",label="Slide",material="snow",signals={snow="fall"}})
api.RegisterParticleClass({id="icechips",label="Fragments",material="icefringe",signals={snow="fall"}})
local function row(id,x,glass)
    return {class=id,glass=glass,point="TOPLEFT",relativePoint="TOPLEFT",x=x or 0,y=-4,
        width=10,height=5,phases={"Interface\\AddOns\\Skycoat\\Media\\"..id..".tga"}}
end
local spill=row("sandstorm")
spill.loop={support="sand",byAmount=true,columns=2,rows=2,frames=4,seconds=1}
local preset={width=100,height=40,
    layers={row("snow"),row("snowlip"),row("ice"),row("icefringe"),row("runoff"),
        row("rainfilm"),row("dust",1),row("dust",2),row("snowfall",1),row("sandstorm"),spill},
    variants={{row("icicle"),row("snowslide"),row("dust",3),row("snowfall",2)}},
    immersive={row("ice",1,true),row("icechips"),row("meltwater"),row("dust",4)}}
local host=C.native(nil,"Frame",200,300,120,54)
local anchor=C.native(host,"Texture",200,300,120,54)
local target=C.native(nil,"Frame",400,300,100,40)
local function register(caps,offsets)
    return assert(api.RegisterIntegration("Shared",{
        apiVersion=1,
        palettes=function() return {shared=preset} end,
        resolveSurfaces=function()
            return {
                {id="player",preset="shared",anchors=offsets,capabilities=caps,
                    getFrame=function() return host,anchor end},
                {id="target",preset="shared",getFrame=function() return target,target end},
            }
        end,
    }))
end
local remove=register({snowCap=false,icicles=false,portraitFrost=false,rainDrips=false,densityScale=.5},
    {top=5,bottom=9,left=8,right=12})
C.command("test night snow heavy")
C.run(1,60)
local view=assert(views.player)
local frame,rows=view.frame,view.classes
assert(frame.parent==host and frame.anchor==anchor and frame.point=="TOPLEFT")
assert(frame.x==8 and frame.y==-5 and frame.w==100 and frame.h==40)
assert(rows.ice[1].texture.w==10 and rows.ice[1].texture.y==-4,"insets were applied twice")
assert(#rows.ice==1 and not rows.icicle and not rows.icefringe and not rows.icechips)
assert(not rows.snow and not rows.snowlip and not rows.snowslide)
assert(not rows.runoff and rows.rainfilm and rows.meltwater)
assert(#rows.snowfall==1 and #rows.dust==2)
assert(rows.dust[1].texture.x==1 and rows.dust[2].texture.x==3)
local full=views.target.classes
assert(#full.ice==2 and full.icicle and full.icefringe and full.icechips)
assert(full.snow and full.snowlip and full.snowslide and full.runoff)
assert(#full.snowfall==2 and #full.dust==4 and #preset.immersive==4)
assert(#full.sandstorm==2 and #rows.sandstorm==2)

local function released()
    assert(not view.profile and not view.surface and not view.frameAnchor and not view.frameParent and not view.owner)
    assert(not frame.anchor and frame.parent==UIParent and not frame:IsShown(),"pooled panel retained its previous host")
end
remove()
C.run(.5,60)
released()
remove=register({allowSlides=false,densityScale=0})
C.run(.5,60)
assert(view.frame==frame and frame:IsVisible() and frame.anchor==anchor and frame.w==120)
assert(view.classes.snow and not view.classes.snowslide and not view.classes.dust and not view.classes.snowfall)
remove()
C.run(.5,60)
remove=register({allowSlides=false})
C.run(.5,60)
assert(view.classes.snow and not view.classes.snowslide and view.classes.icechips)
assert(#view.classes.sandstorm==1 and not view.classes.sandstorm[1].loop,"only the airborne sand should remain")
-- A disabled surface may never bind again. Release its references on the
-- first safe event even when no further layout invalidation arrives.
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
C.command("module player off")
assert(not view.profile and frame.parent==host and frame.anchor==anchor and frame:IsShown())
for _,region in ipairs(frame.textures) do assert(not region.shown) end
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
released()
remove()
C.run(.5,60)
local weak=setmetatable({[host]=true,[anchor]=true,[target]=true},{__mode="k"})
host,anchor,target=nil,nil,nil
collectgarbage("collect")
assert(not next(weak),"a released frame or anchor is still reachable")
print("Integration insets, capabilities, independent emitter density and safe panel release passed.")
