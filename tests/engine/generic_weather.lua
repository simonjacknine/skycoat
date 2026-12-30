-- Exercise the public API through the actual provider, driver and motion policy.
local C=dofile("tests/client.lua")
dofile("tests/fixtures/native_flight_fixture.lua")()
SkycoatDB={effectSetupComplete=true,effekt=3,seed=3007,seedRandom=false,
    player=true,target=false,minimap=false,tracker=false,xp=false,chat=false,actionbar=false}
local A=C.load()
local driver,api=A.profileRenderer,SkycoatWeatherProfiles
C.loadAddon("Skycoat_Palettes")
local host=C.native(UIParent,"Frame",275,716,120,40)
local view
local newView=A.newProfilePlayback
A.newProfilePlayback=function(key)
    local result=newView(key)
    if key=="player" then view=result end
    return result
end
local expected={
    snow={"snowfall","snow"},sandstorm={"sandstorm","sand"},
    rain={"rain","rainfilm","runoff"},storm={"storm"},wind={"wind"},fog={"fog"},
}
-- Exercise the renderer against fixed material states. A mature bank can
-- shed snow, a dusting cannot. Native groups own motion between samples.
local function winter(preset)
    local s=A.newWeatherState(3007)
    local now=GetTime()+10
    local function draw(rate)
        now=now+.25
        driver:update(s,now,now,true,rate or 1)
    end
    local slides=assert(view.classes.snowslide,preset)
    local function playing(active)
        for _,row in ipairs(slides) do
            assert((row.repeatGroup.playing==true)==active,preset.." slide state")
        end
    end
    s.kind,s.surfaceC,s.snow,s.fall="snow",-12,.08,1
    draw()
    playing(false)
    s.snow,s.frost,s.icicle=1,1,1
    draw()
    playing(true)
    local id=view.classes.icicle and "icicle" or "icefringe"
    local ice=view.classes[id][1]
    assert(ice.shown and ice.path==ice.phases[#ice.phases])
    draw(0)
    playing(false)
    draw(1)
    playing(true)
    A.setProfileClassEnabled("snow",false)
    playing(false)
    A.setProfileClassEnabled("snow",true)
    draw()
    playing(true)
    A.setProfileClassEnabled(id,false)
    assert(not ice.shown)
    A.setProfileClassEnabled(id,true)
    draw()
    assert(ice.shown)
    if ice.canFall then
        s.icicle,s.icicleBreaks=.04,1
        draw()
        local flight=ice.flight
        assert(flight.group.playing and flight.texture.h==64)
        assert(flight.texture.point==ice.texture.point and flight.texture.relative==ice.texture.relative)
        assert(flight.texture.x==ice.texture.x and flight.texture.y==ice.texture.y)
    end
    s.snow,s.frost,s.icicle,s.fall=0,0,0,0
    draw()
    playing(false)
end
local function exercise(preset,width,height)
    host.w,host.h=width,height
    local remove=assert(api.RegisterIntegration("Shared",{
        apiVersion=1,kind="generic",resolveSurfaces=function()
            return {{id="player",preset=preset,getFrame=function() return host end}}
        end,
    }))
    for _,weather in ipairs({"snow","sandstorm","rain","storm","wind","fog"}) do
        C.command("test day "..weather.." heavy")
        local seen={}
        for i=1,200 do
            C.advance(.05)
            for _,id in ipairs(expected[weather]) do
                for _,row in ipairs(view.classes[id] or {}) do
                    if row.shown then seen[id]=true end
                end
            end
        end
        for _,id in ipairs(expected[weather]) do
            assert(seen[id],preset.." missing "..id.." at "..width)
        end
        assert(driver:boundLayout("player")==preset)
    end
    local slide=assert(view.classes.snowslide,preset.." lacks snow slides")
    assert(#slide==2 and slide[1].loop and slide[2].loop)
    if preset=="circle_ring_standard" or preset=="grid_slot_square" then
        local fringe=assert(view.classes.icefringe)[1]
        assert(#fringe.phases==7 and #fringe.thaw==7 and view.classes.meltwater)
        assert(not view.classes.icicle)
    else
        local tip=assert(view.classes.icicle)[1]
        assert(tip.canFall and tip.flight and #tip.phases==10)
        assert(tip.texture.w==16 and tip.texture.h==32)
    end
    local air=assert(view.activeAir)
    for _,id in ipairs({"snowfall","sandstorm","wind","fog","lightning","rain","storm"}) do
        local t=assert(view.classes[id])[1].texture
        if id=="snowfall" and preset=="circle_ring_standard" then
            assert(t.masks[1]==view.activeClip.mask)
        else
            assert(t.owner==view.frame and t.masks[1]==air.mask,preset.." / "..id)
            assert((t.all or t).w>=air.width,id)
        end
    end
    if preset=="rail_vertical" then
        local clip=view.clip.frame
        assert(clip:GetClipsChildren() and clip:IsShown())
        assert(#view.classes.sand==1 and view.classes.sand[1].texture.owner==view.frame)
        assert(view.classes.sand[1].texture.w==width)
        for _,id in ipairs({"snow","snowfall","sandstorm","fog","snowdrift","icewind","storm","rain"}) do
            local rows=view.classes[id]
            assert(#rows==3,id)
            local head=rows[1].texture
            assert((head.all or head).w==(id=="snow" and width+6 or (width+6)*1.2) and head.owner==view.frame,id)
            for i=2,3 do
                local t=rows[i].texture
                local box=t.all or t
                assert(box.w==(i==2 and 2 or 4),id)
                if id=="snow" then
                    assert(t.owner==clip and box.h==562)
                else
                    assert(t.owner==view.frame and t.masks[1]==air.mask and box.h>=air.bottom,id)
                    assert(box.x==(i==2 and -2 or 4) and box.y==0)
                end
            end
        end
        for _,id in ipairs({"snowslide","runoff"}) do
            assert(#view.classes[id]==2 and air.bottom>height)
            for _,row in ipairs(view.classes[id]) do
                local t=row.texture
                local box=t.all or t
                assert(t.owner==view.frame and t.masks[1]==air.mask and box.h>=air.bottom+box.y)
            end
        end
    end
    local sand=view.classes.sand[1]
    assert(sand.wash and sand.thaw and #sand.thaw==#sand.phases)
    if preset:match("^rect_") then
        for _,id in ipairs({"rainfilm","sand","runoff","sandstorm"}) do
            local sides=view.classes[id]
            assert(#sides==3,id.." needs two independent ends")
            for i=2,3 do
                local row=sides[i]
                assert(row.texture.owner==view.frame)
                if id=="sand" or id=="rainfilm" then
                    assert(row.texture.w==30.6)
                    local uv=row.texture.uv
                    assert((uv and uv[1] or 0)==(i==2 and 1 or 0))
                    if id=="sand" then
                        assert(row.wash and row.thaw and #row.phases==#row.thaw)
                        assert(row.wash.texture.uv[1]==(i==2 and 1 or 0))
                    end
                else
                    assert(row.loop and (id~="sandstorm" or row.loop.support=="sand"))
                end
            end
        end
        local mask=view.clip.mask
        assert(sand.texture.masks[1]==mask and sand.wash.texture.masks[1]==mask)
        if sand.dune then assert(sand.dune.texture.masks[1]==mask and sand.dune.wash.texture.masks[1]==mask) end
    end
    winter(preset)
    remove()
    C.run(.5,60)
    assert(not driver:boundIntegration("player"))
end
for _,width in ipairs({120,240,420,560,900}) do
    exercise("rect_3slice_pixelborder",width,40)
    exercise("rect_3slice_rounded",width,40)
end
for _,size in ipairs({24,28,32,36,40,45,48,56,64,72,80,96}) do exercise("grid_slot_square",size,size) end
for _,size in ipairs({32,36,40,48,56,64,80,96,120,128,144,160,192,224,256}) do exercise("circle_ring_standard",size,size) end
exercise("rail_vertical",40,276)
exercise("rail_vertical",32,80)
exercise("rail_vertical",64,562)
