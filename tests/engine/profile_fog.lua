local C,A,groups=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
dofile("tests/fixtures/tracker_fixture.lua")(C,8268353)
C.command("module tracker on")
local function check(count,range)
    local paths={}
    for _,g in ipairs(groups) do
        local tex=g.texture
        if tex.path and tex.path:match("^Fog/") then
            if tex.shown then
                assert(g.playing and g.looping=="REPEAT" and g.FlipBook.frames==128)
                assert(g.FlipBook.duration>=6 and g.FlipBook.duration<=7.5)
                assert(g.scripts.OnLoop and not g.scripts.OnUpdate)
                local rate,starts,alpha=g.rate,g.plays,tex.alpha
                g.scripts.OnLoop(g)
                assert(g.rate>0 and g.rate~=rate and g.plays==starts and tex.alpha==alpha,
                    "fog must vary its cadence without interrupting the veil")
                assert(not paths[tex.path])
                paths[tex.path]=true
                if range then assert(tex.alpha>0 and tex.alpha<1) end
                count=count-1
            else assert(not g.playing) end
        end
    end
    assert(count==0,"missing or duplicate fog loops: "..count)
end
for _,tier in ipairs({"1","2","3"}) do
    C.command("effect "..tier)
    assert(SkycoatDB.effekt==tonumber(tier))
    C.command("test day fog heavy")
    C.run(35)
    check(6)
    A.setProfileClassEnabled("fog",false)
    check(0)
    A.setProfileClassEnabled("fog",true)
    C.run(.5)
    check(6)
    C.command("test day clear")
    C.run(1)
    check(6,true)
    C.run(15)
    check(0)
end
for _,kind in ipairs({"snow","rain","sandstorm"}) do
    C.command("test day "..kind.." heavy")
    C.run(10)
    check(6,true)
end
