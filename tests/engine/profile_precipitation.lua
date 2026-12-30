-- Drive the shipped S01/R01 layers across every cached step in both
-- directions. The labels must never become the input to the renderer.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
local view=A.newProfilePlayback()
local state={seed=6257}
local function noGeometry() error("precipitation queried or changed layout during playback") end
local function paint(id,p)
    local moving,lo,hi=view:setClass(id,p,0,false,false,true,.1,false,nil,state)
    assert(not moving and lo<p and p<=hi,id.." cache missed "..p)
    return view.classes[id][1]
end
for _,key in ipairs({"player","target","minimap","minimapHeader"}) do
    local host,anchor,profile,w,h=A.resolveWeatherProfile(key)
    assert(view:bind(host,anchor,profile,w,h,nil,3))
    for _,id in ipairs({"rain","snowfall"}) do
        local rows=assert(view.classes[id],key.." "..id)
        for _,r in ipairs(rows) do
            r.texture.GetWidth,r.texture.GetHeight,r.texture.GetPoint=noGeometry,noGeometry,noGeometry
        end
        local first=paint(id,.01)
        local starts=first.repeatGroup.starts
        local lastAlpha,lastRate=0,0
        local function check(p)
            local row=paint(id,p/100)
            if id=="rain" then
                local paired=key~="minimapHeader"
                local function bank(r,medium,heavy)
                    local index=p<medium and 1 or p<heavy and 2 or 3
                    assert(r.path==r.phases[index],key.." R01 at "..p)
                end
                bank(row,paired and 35 or 40,paired and 65 or 70)
                if paired then bank(rows[2],45,75) end
            else
                if key=="player" then assert(row.path==row.phases[math.ceil(p/20)]) end
                if rows[2] then
                    assert(rows[2].opacity<row.opacity and rows[2].repeatGroup.rate==row.repeatGroup.rate)
                end
            end
            assert(row.repeatGroup.starts==starts and row.repeatGroup.playing)
            return row.opacity,row.repeatGroup.rate
        end
        for p=1,100 do
            local alpha,rate=check(p)
            assert(alpha>lastAlpha and alpha<=1 and alpha-lastAlpha<=.031)
            if id=="snowfall" then assert(rate>lastRate and rate<=1) end
            lastAlpha,lastRate=alpha,rate
            paint(id,(p-.5)/100)
        end
        assert(lastAlpha==1)
        for p=100,1,-1 do check(p) end
        A.setProfileFlightRate(0)
        assert(not first.repeatGroup.playing)
        paint(id,.5)
        assert(not first.repeatGroup.playing)
        A.setProfileFlightRate(2)
        local g=first.repeatGroup
        assert(g.playing and g.starts==starts)
        if id=="snowfall" then
            assert(math.abs(g.rate-1.68)<1e-8)
            g.scripts.OnLoop()
            assert(math.abs(g.rate-1.68)<.04)
        end
        A.setProfileFlightRate(1)
        paint(id,0)
        for _,row in ipairs(rows) do assert(not row.shown and not row.repeatGroup.playing) end
    end
end
print("Snow and rain: 100 response steps, density lanes, half steps, zero, pause and native clock continuity.")
