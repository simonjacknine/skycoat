-- Sample the native player overlays at fixed weather intensities. The game
-- controls the FlipBook and blend clocks, simulated here for offline review.
local fps,seconds,seed=...
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(seed)
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
C_Timer={After=function() error("All preview sheets should be ready") end}
local parent,anchor,profile,w,h=A.resolveWeatherProfile("player")
local definitions={}
for _,def in ipairs(A.profileClasses) do definitions[def.id]=def end

local function advance(row,time)
    local group,mix=row.repeatGroup,row.mix
    local book=row.book
    while time>0 do
        local dt=time
        if book and group.playing then dt=math.min(dt,(book.duration-row.age)/group.rate) end
        local blend=mix and mix.group and mix.group.playing
        if blend then dt=math.min(dt,mix.seconds-row.fadeAge) end
        time=time-dt
        if blend then
            row.fadeAge=row.fadeAge+dt
            if row.fadeAge>=mix.seconds-1e-8 then
                row.fadeAge=0
                mix.group.playing=false
                mix.group.scripts.OnFinished()
            end
        end
        if book and group.playing then
            row.age=row.age+dt*group.rate
            if row.age>=book.duration-1e-8 then
                row.age=0
                group.scripts.OnLoop()
            end
        end
    end
end

local function alpha(row,tex)
    local mix=row.mix
    if not (mix and mix.group and mix.group.playing) then return tex.alpha or 1 end
    local a=tex==row.texture and mix.front or mix.back
    local t=row.fadeAge/a.duration
    if a.smoothing=="IN_OUT" then t=t*t*(3-2*t)
    elseif a.smoothing=="OUT" then t=1-(1-t)^2
    elseif a.smoothing=="IN" then t=t*t end
    return a.start+(a.finish-a.start)*t
end

local function trace(classes)
    local view=A.newProfilePlayback("player")
    assert(view:bind(parent,anchor,profile,w,h,nil,3,1))
    local state={seed=seed,coverSeed=seed,snow=classes.snow or 0,dust=classes.sand or 0}
    local rows,owners={},{}
    for _,def in ipairs(A.profileClasses) do
        local id=def.id
        if classes[id] then
            assert(view.classes[id],id)
            view:setClass(id,classes[id],0,false,false,def.fade,nil,nil,nil,state)
        end
    end
    for id in pairs(classes) do assert(definitions[id],id) end
    for _,row in ipairs(view.pool) do
        if row.shown then
            row.age,row.fadeAge=0,0
            rows[#rows+1]=row
            owners[row.texture]=row
            if row.mix then owners[row.mix.texture]=row end
        end
    end
    local order=C.drawOrder(view.frame)
    local frames={}
    for tick=1,fps*seconds do
        local poses={}
        for _,row in ipairs(rows) do advance(row,1/fps) end
        for _,tex in ipairs(order) do
            local row=owners[tex]
            if row and tex.shown and alpha(row,tex)>0 then
                local b=row.book
                local cell=b and math.floor(row.age*b.frames/b.duration) or 0
                local box=tex.all or tex
                assert(box.relative=="TOPLEFT" and box.point=="TOPLEFT",tex.path)
                poses[#poses+1]=table.concat({tex.path,box.x,-box.y,box.w,box.h,alpha(row,tex),
                    cell,b and b.columns or 1,b and b.rows or 1,tex.r or 1,tex.g or 1,tex.b or 1},",")
            end
        end
        frames[tick]=table.concat(poses,";")
    end
    view:bind(nil)
    return table.concat(frames,"\n")
end

return table.concat({
    trace({snow=1,icefringe=1,icicle=1,snowslide=.96,icechips=.85}),
    trace({sand=.91,sandstorm=1}),
    trace({rainfilm=.82,rain=.87,runoff=.84}),
    trace({fog=.75,wind=.78}),
},"\n")
