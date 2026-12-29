-- Losing either S04 subscriber leaves snowfall and deposits visible while
-- the side of a skinned unit never sheds snow. Follow a native wrap past
-- the silent lead-in to check the actual visible FlipBook on each flank.
local C,A,target,layout=dofile("tests/fixtures/bbf_fixture.lua")(true)
local bbf=C.addons.Skycoat_BetterBlizzFrames.bbf
local tga=dofile("tests/helpers/tga.lua")
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
local state=A.newWeatherState(6257)
state.kind,state.surfaceC,state.snow,state.fall,state.coverSeed="snow",-12,1,1,6257
local sample
for _,class in ipairs(A.profileClasses) do
    if class.id=="snowslide" then sample=class.sample end
end
local function settle(row)
    local group=row.mix and row.mix.group
    if group and group.playing then
        group.playing=false
        group.scripts.OnFinished(group)
    end
end

-- Project all painted cells in the lossless atlas. Transparent canvas
-- padding gives no evidence that a clump actually touches the snow.
local function checkPixels(row,box,scale,edge,label)
    local nearest,fall=math.huge,0
    tga(row.phases[#row.phases],function(x,y,a,w,h)
        if a<32 then return end
        local cw,ch=w/row.loop.columns,h/row.loop.rows
        x=(box.x+(x%cw+.5)*box.w/cw)/scale
        y=(-box.y+(y%ch+.5)*box.h/ch)/scale
        nearest=math.min(nearest,(x-edge[1])^2+(y-edge[2])^2)
        fall=math.max(fall,y-edge[2])
    end)
    assert(nearest<2^2 and fall>20,label.." snow misses its ledge or barely travels")
end

for _,key in ipairs({"player","target"}) do
    local player=key=="player"
    local parent,anchor,source=A.resolveWeatherProfile(key)
    local view=A.newProfilePlayback(key)
    local function draw()
        view:setClass("snow",state.snow,0,false,false,false,.1,false,nil,state)
        for _,r in ipairs(view.classes.snow) do settle(r) end
        view:setClass("snowslide",sample(state),0,false,false,true,.05,false,nil,state)
        for _,r in ipairs(view.classes.snowslide or {}) do settle(r) end
    end
    local function check(label,scale,left,right)
        draw()
        local used={}
        for _,row in ipairs(view.classes.snowslide or {}) do
            local g=row.repeatGroup
            if g.playing then
                assert(g.FlipBook and g.scripts.OnLoop and not g.scripts.OnUpdate)
                -- A continuing rail may take a seeded rest at this boundary.
                for pass=1,2 do
                    g.scripts.OnLoop(g)
                    settle(row)
                    if row.texture.alpha>0 then break end
                end
                local t=row.texture
                assert(row.shown and t.shown and t.alpha>0,label.." never shed snow")
                local box=t.all or t
                local isLeft=box.x+box.w/2<view.width/2
                local edge=isLeft and left or right
                assert(not used[edge] and t.path:find(isLeft and "Left" or "Right"),label.." wrong side")
                checkPixels(row,box,scale,edge,key.." "..label)
                if (label=="Reduced" or label=="Retail") and t.path:find("Ring") then
                    -- The loose powder at the very bottom of the book must
                    -- finish before it reaches the level disk on this rim.
                    local badgeTop=label=="Reduced" and 46 or 42
                    assert((-box.y+box.h)/scale<badgeTop,label.." slide enters the level badge")
                end
                used[edge]=g
            else
                assert(not row.shown,label.." left stale snow on a different contour")
            end
        end
        assert(used[left] and used[right],key.." "..label.." missing a moving snow flank")
        return used[player and left or right]
    end
    local function fit(spec,scale)
        local profile=assert(bbf.fit(key,source,spec))
        local variant=profile.variants and 1 or nil
        local function bind(tier)
            assert(view:bind(parent,anchor,profile,profile.width*scale,profile.height*scale,nil,tier,variant))
        end
        bind(1)
        assert(not view.classes.snowslide,"low tier enabled side particles")
        bind(3)
    end
    for _,scale in ipairs({1,.75}) do
        fit({style="classic"},scale)
        local prior
        for _,stage in ipairs({{"classic",176,15},{"elite",211,23},{"rare",202,17},
                               {"rareElite",211,23},{"classic",176,15}}) do
            local name,x,y=unpack(stage)
            if prior then
                assert(view:setContour(name))
                assert(not prior.playing,"previous Classic contour kept its native clock")
            end
            prior=check(name,scale,player and {232-x,y} or {6.5,22.5},player and {225.5,22.5} or {x,y})
        end
        fit({style="big"},scale)
        check("Reduced",scale,player and {19,6} or {2.5,19.5},player and {195.5,19.5} or {179,6})
        fit({style="retail"},scale)
        check("Retail",scale,player and {20,7} or {1.5,9},player and {194,11.5} or {173,5})
        fit({style="pixel",left=2,top=3,right=125,bottom=29,width=128,height=32},scale)
        check("Pixel",scale,{2,3},{125,3})
        if not player then
            fit({style="c60",dragon="winged",dragonX=114/194,dragonY=-12/68,
                dragonW=110/194,dragonH=90/68},scale)
            check("C60 winged",scale,{2.7,8.4},{206,13.5})
        end
        for _,shape in ipairs({"silver","gold","winged"}) do
            local wing=shape=="winged"
            -- TOPLEFT relative to the 198 x 71 Forever base on each unit.
            local x=player and (wing and -30 or -17) or (wing and 115 or 114)
            local y=player and (wing and -9.5 or -14.5) or (wing and -8.5 or -13.5)
            fit({style=wing and "forever" or "big",dragon=shape,dragonX=x/198,dragonY=y/71,
                dragonW=(wing and 110 or 100)/198,dragonH=(wing and player and 91 or wing and 90 or 100)/71},scale)
            local rim={x+(player and (wing and 18 or 16) or (wing and 92 or 84)),y+(wing and 26 or 22)}
            check(shape,scale,player and rim or {2.5,wing and 11.5 or 19.5},
                player and {195.5,wing and 11.5 or 19.5} or rim)
        end
        state.snow=.1
        draw()
        for _,r in ipairs(view.classes.snowslide) do assert(not r.repeatGroup.playing) end
        state.snow=1
    end
    view:bind(nil)
end

-- A weather command must reach the real adapter and driver too. The
-- unmodified Starter target has one native book covering both flanks.
local function targetSlides(expected)
    local count=0
    for _,panel in ipairs(C.frames) do
        if panel.parent==target then
            for _,t in ipairs(panel.textures) do
                if t.shown and t.path and (t.path:find("Slide") or t.path:find("Particles/Ring")) then
                    count=count+1
                end
            end
        end
    end
    assert(count==expected,"incorrect number of active target slides: "..count)
end
C.command("test night snow heavy")
C.run(30,30)
targetSlides(1)
layout("-BigHealthbar-Reduced")
C.event("PLAYER_TARGET_CHANGED")
C.run(1,30)
targetSlides(2)
A.setProfileClassEnabled("snowslide",false)
targetSlides(0)
A.setProfileClassEnabled("snowslide",true)
C.run(1,30)
targetSlides(2)
print("BBF snow sheds on both flanks and retires the previous Classic contour.")
