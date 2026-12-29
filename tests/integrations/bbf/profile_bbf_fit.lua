-- Source contact pixels from the Target C60 masters, destination contacts
-- from the mirrored 396 x 142 BBF textures. Coordinates below are UI units.
local C,A,t,layout,_,units=dofile("tests/fixtures/bbf_fixture.lua")(true)
local view=A.newProfilePlayback("target")
local function bind(variant)
    local parent,anchor,profile,w,h=A.resolveWeatherProfile("target")
    assert(view:bind(parent,anchor,profile,w,h,nil,3,variant))
    assert(view.frame.anchor==t.FrameTexture and view.frame.mouse==false and view.frame.wheel==false)
end
local function layer(name)
    for i=1,view.used do
        local row=view.pool[i]
        if row.phases[1]:find(name,1,true) then return row.texture end
    end
    error("missing layer "..name)
end
local function near(a,b,epsilon)
    assert(math.abs(a-b)<(epsilon or .01),("contact at %.3f, expected %.3f"):format(a,b))
end
for _,scale in ipairs({1,.75}) do
    units.scale("target",scale)
    layout("-NoMana")
    for variant=1,3 do
        bind(variant)
        local film=layer("TargetR031.tga")
        near(-film.y+film.h*3.4/54,11.5)
        near(-film.y+film.h*50/54,60,.25)
        local glass=layer("PortraitFrost")
        near(glass.x+glass.w/2,161.5)
        near(-glass.y+glass.h/2,35.5)
        local sand=layer("TargetD02P1")
        near(-sand.y+sand.h*30.4/104,11.5)
        local fringe=layer("TargetFringeGrow1")
        near(-fringe.y+fringe.h*8.4/65,11.5)
        assert(#view.snowCovers==4)
        for _,cover in ipairs(view.snowCovers) do
            local snow=cover.texture
            near(snow.x+snow.w*10.7/216,2.5)
            near(-snow.y+snow.h*24.4/108,11.5)
            near(-snow.y+snow.h*71.2/108,60)
        end
    end
    layout("stock")
    bind(1)
    near(layer("TargetR031.tga").y,-5)
    near(layer("PortraitFrost").x,127.5)
    near(layer("S02Grow1.tga").y,16)
end
print("BBF rails and portrait follow their measured contacts without moving native layers.")
