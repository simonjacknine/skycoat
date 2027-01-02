-- Classification changes on an already measured unit frame in lockdown.
local C=dofile("tests/client.lua")
local materials={cold={}}
dofile("tests/fixtures/native_flight_fixture.lua")(nil,materials)
local A=C.load()
local host=C.native(UIParent,"Frame",0,0,232,100)
local driver=A.profileRenderer
local key,current="contour","classic"
local layouts={classic="Classic",elite="Elite",rare="Rare",rareElite="Rare Elite"}
local profile={width=232,height=100,contour=current,contourLayouts=layouts,layers={}}
local function stages(name)
    local prefix="Interface\\AddOns\\Skycoat_Palettes\\Media\\Test\\"..name
    return {prefix.."1.blp",prefix.."2.blp"}
end
for _,class in ipairs({"snow","sand"}) do
    local banks={}
    for name in pairs(layouts) do
        banks[name]={phases=stages(name..class)}
        if class=="sand" and name~="rare" then banks[name].thaw=stages(name.."wet") end
    end
    profile.layers[#profile.layers+1]={class=class,point="TOP",relativePoint="TOP",
        width=180,height=20,x=0,y=0,mirrorX=true,contours=banks,
        phases=banks.classic.phases,thaw=banks.classic.thaw}
end
-- The first bank is usable but the second has the wrong phase count.
profile.layers[1].contours.incomplete={phases=stages("invalidsnow")}
profile.layers[2].contours.incomplete={phases={stages("invalidsand")[1]}}
local player
local make=A.newProfilePlayback
function A.newProfilePlayback(id)
    local view=make(id)
    if id==key then player=view end
    return view
end
A.registerBuiltinWeatherTarget(key,function() return "Classic",host,host,232,100 end)
A.registerWeatherProfile(key,"Classic",profile)
A.profileVisibilityChecks[key]=function() return true,current end
local pending
C_Timer={After=function(seconds,callback)
    assert(not pending and seconds>0)
    pending=callback
end}
assert(driver:bind(key,true))
local snow,sand=unpack(player.pool)
local function verifyUV(left,right,top,bottom)
    for _,texture in ipairs({snow.texture,snow.mix.texture,sand.texture,sand.wash.texture,
        sand.dune.texture,sand.dune.wash.texture}) do
        local l,r,t,b=unpack(texture.uv)
        assert(l==left and r==right and t==(top or 0) and b==(bottom or 1))
    end
end
local state=A.newWeatherState(1)
state.snow,state.dust,state.wet=.8,.8,.04
local function paint()
    driver:update(state,0,0,false,0)
    assert(driver:boundLayout(key)==layouts[current])
    assert(sand.shown and sand.texture.path=="Test/"..current.."sand2")
    if current=="rare" then
        assert(not sand.wash.shown)
    else
        assert(sand.wash.shown and sand.wash.texture.path=="Test/"..current.."wet2")
    end
    if materials.cold["Test/"..current.."snow2"] then
        assert(not snow.shown and not snow.texture.shown and pending)
    else
        assert(snow.shown and snow.texture.path=="Test/"..current.."snow2")
    end
    verifyUV(1,0)
end
paint()

local function forbid() error("geometry or allocation during a contour change") end
local objects={host,player.frame,unpack(player.frame.textures)}
local methods={"GetRect","GetSize","GetWidth","GetHeight","SetSize","SetPoint","ClearAllPoints","CreateTexture"}
for _,region in ipairs(objects) do for _,method in ipairs(methods) do region[method]=forbid end end
C.combat=true
local function change(name)
    current=name
    assert(driver:checkVisibility(key) and driver:visibleRegionCount(key)==0)
    paint()
    assert(not driver:checkVisibility(key))
end
materials.cold["Test/raresnow2"]=true
change("rare")
change("elite")
materials.cold["Test/raresnow2"]=false
assert(pending)()
assert(snow.texture.path=="Test/elitesnow2","late rare pixels replaced the active elite")
host.visible=false
assert(driver:checkVisibility(key) and not driver:isBound(key))
host.visible=true
change("rareElite")
current="incomplete"
assert(driver:checkVisibility(key) and not driver:isBound(key))
assert(snow.phases==profile.layers[1].contours.rareElite.phases)
change("rareElite")

-- Returning to the original profile instance must also restore its bank.
C.combat=false
for _,region in ipairs(objects) do for _,method in ipairs(methods) do region[method]=nil end end
current="classic"
assert(driver:bind(key,true))
paint()
driver:unbind(key)
for _,layer in ipairs(profile.layers) do layer.mirrorX=nil end
assert(driver:bind(key,true))
verifyUV(0,1)
-- A fitted panel may expose just one strip of a static native sheet.
-- Crossfading, dampening or reusing its buffers must not reveal other rows.
for _,uv in ipairs({{.1,.9,.25,.5},{.6,.5,0,1},{0,1,-.1,.8},{0,1,0,0/0},{0,1}}) do
    driver:unbind(key)
    for _,layer in ipairs(profile.layers) do layer.sourceUV=uv end
    assert(driver:bind(key,true))
    if uv[1]==.1 then verifyUV(.1,.9,.25,.5) else verifyUV(0,1) end
end
for _,layer in ipairs(profile.layers) do layer.sourceUV=nil end
for _,flags in ipairs({{false,true},{true,true},{false,false}}) do
    driver:unbind(key)
    for _,layer in ipairs(profile.layers) do
        layer.mirrorX,layer.mirrorY=unpack(flags)
    end
    assert(driver:bind(key,true))
    verifyUV(flags[1] and 1 or 0,flags[1] and 0 or 1,flags[2] and 1 or 0,flags[2] and 0 or 1)
end
print("Prepared contour swaps, delayed pixels and mirrored dry/wet buffers verified.")
