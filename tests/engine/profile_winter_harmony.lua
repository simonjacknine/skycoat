local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local v=A.newProfilePlayback()
local function check(owner,anchor,p,w,h,scale)
    assert(v:bind(owner,anchor,p,w,h,nil,3))
    assert(v.classes.snow and v.classes.ice and v.classes.snowfall,"missing snow layers")
    local function stage(name)
        v:setClass(name,1,1,false,false,false,.1,false,nil,{seed=6257})
        return v.classes[name][1]
    end
    local ice=stage("ice")
    local snow=stage("snow")
    local flakes=stage("snowfall")
    assert(ice.texture.sublevel<snow.texture.sublevel and snow.texture.sublevel<flakes.texture.sublevel)
    for _,row in ipairs(v.classes.ice) do
        if row.phases[1]:find("PortraitFrost",1,true) or row.phases[1]:find("Immersive",1,true) then
            assert((row.texture.alpha or 1)==1)
        else
            assert(row.texture.alpha<.5)
            stage("ice")
            assert(row.texture.alpha<.5,"ice redraw bypassed deep snow")
        end
    end
    for _,row in ipairs(v.classes.snowfall) do
        local book=row.loop
        assert(book.fallHeight and book.seconds==2.4)
        local travel=24*book.seconds*row.texture.h*scale/book.fallHeight
        assert(math.abs(travel/row.book.duration-24)<.00001,"snow speed changes with layout")
    end
    v:clearClass("snow")
    assert(ice.texture.alpha==1,"snow switch did not restore frost")
    stage("snow")
    v:setClass("snow",0,3,true,false,false,.1)
    assert(ice.texture.alpha==1,"thaw did not restore frost")
    -- A failed animation sheet invalidates the paths until the next bind.
    snow.phases=nil
    v:setClass("snow",1,4,false,false,false,.1)
    assert(ice.texture.alpha==1,"a missing snow bank must not dim usable ice")
    v:setClass("snow",.7,5,true,false,false,.1)
    assert(ice.texture.alpha<1,"valid thaw art must still cover the ice")
    v:bind(nil)
end
for _,key in ipairs({"player","target","minimap"}) do
    C.command("module "..key.." on")
    local parent,anchor,profile,w,h=A.resolveWeatherProfile(key)
    assert(profile,key)
    for _,factor in ipairs({.75,1,1.8}) do
        check(parent,anchor,profile,w*factor,h*factor,parent:GetEffectiveScale()/UIParent:GetEffectiveScale())
    end
end
print("Winter layers keep ice below snow and preserve fall speed across anchors.")

-- Check the complete registration surface, including callers that reuse
-- another edge's motion. Typing intentionally suspends all moving layers.
local sheets={}
local function record(key,row)
    if not row then return end
    local loop=row.loop
    assert(loop.fallHeight>0 and loop.seconds==2.4)
    assert(loop.frames==(key=="player" and 64 or 32),key.." S01 frame count")
    local path=row.phases[1]
    sheets[path]=true
    local f=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
    f:close()
end
local function checkPack(key,id,layers)
    if key=="actionmenu" or key=="actionbags" then return assert(#layers==0) end
    local found=0
    for _,row in ipairs(layers) do
        if row.class=="snowfall" then
            found=found+1
            record(key,row.top or row)
            record(key,row.left)
            record(key,row.right)
        end
    end
    assert(found==(id:find("Typing") and 0 or 1),key.." "..id.." S01")
end
SkycoatWeatherProfiles={
    RegisterPaletteProvider=function(version,factory) assert(version==1 and type(factory)=="function") end,
    RegisterParticleClass=function() end,
    RegisterProfile=function(key,id,p) checkPack(key,id,p.layers) end,
    RegisterActionBarPalette=function(id,rows) checkPack("bar",id,rows) end,
}
local env={}
for line in io.lines("Skycoat_Palettes/Skycoat_Palettes.toc") do
    local path=line:gsub("\\","/"):match("^%s*([%w_/%-]+%.lua)%s*$")
    if path then assert(loadfile("Skycoat_Palettes/"..path))("Skycoat_Palettes",env) end
end
local count=0
for _ in pairs(sheets) do count=count+1 end
assert(count==25,count)
print("All 25 S01 sheets registered, including both end cap designs, XP segments and controls.")
