-- D01 on a portrait frame may leave the exposed end of the bar. The
-- opposite end joins the portrait or a dragon, so it has no free drop.
local C,A,target,layout=dofile("tests/fixtures/bbf_fixture.lua")(true)
local bbf=C.addons.Skycoat_BetterBlizzFrames.bbf
local tga=dofile("tests/helpers/tga.lua")
local function check(key,spec,w,h,edge,top,bottom)
    local parent,anchor,source=A.resolveWeatherProfile(key)
    local profile=assert(bbf.fit(key,source,spec))
    local label=key.." "..spec.style.." "..(spec.dragon or "")
    local view=A.newProfilePlayback(key)
    for _,scale in ipairs({1,.75}) do
        assert(view:bind(parent,anchor,profile,w*scale,h*scale,nil,3,1))
        local air,side
        for _,row in ipairs(view.classes.sandstorm) do
            if row.loop.support=="sand" then side=row else air=row end
        end
        assert(air and side,label.." missing wind or falling sand")
        local state={seed=6257,dust=1/8,sandWest=scale==1}
        local function draw()
            view:setClass("sand",state.dust,0,false)
            view:setClass("sandstorm",1,0,false,false,true,nil,nil,nil,state)
        end
        draw()
        assert(air.shown and not side.shown,label.." releases sand from a trace deposit")
        state.dust=1
        draw()
        assert(air.repeatGroup:IsReverse()==state.sandWest and side.shown and side.repeatGroup.playing
            and not side.repeatGroup:IsReverse(),label.." reversed or stopped falling sand")
        side.repeatGroup.scripts.OnLoop()
        assert(side.texture.alpha>0,label.." no visible release after the lead-in")
        -- Project the actual FlipBook cells, ignoring their transparent padding.
        local t=side.texture
        local first,last=math.huge,0
        tga(side.phases[#side.phases],function(x,y,a,width,height)
            if a<16 then return end
            local cw,ch=width/side.loop.columns,height/side.loop.rows
            x=(t.x+(x%cw+.5)*t.w/cw)/scale
            y=(-t.y+(y%ch+.5)*t.h/ch)/scale
            assert(math.abs(x-edge)<2 and y<=bottom,label.." grains outside the free edge")
            first,last=math.min(first,y),math.max(last,y)
        end)
        assert(math.abs(first-top)<3 and last>top+.75*(bottom-top),label.." shortened fall")
    end
    view:bind(nil)
end
for _,key in ipairs({"player","target"}) do
    local player=key=="player"
    -- Starter still owns its full-width release motifs, including the arc.
    local source=select(3,A.resolveWeatherProfile(key))
    local starter=bbf.fit(key,source,{style="forever"})
    local native
    for _,row in ipairs(starter.layers) do
        if row.class=="sandstorm" and row.loop.support=="sand" then native=row end
    end
    assert(native and native.loop.gust and native.phases[3]:find(player and "PlayerD01SpillC" or "TargetD01SpillC"))
    local edge=player and 228.6 or 3.4
    check(key,{style="classic"},232,100,edge,21,66)
    check(key,{style="classicBig",big=true},232,100,edge,21,66)
    edge=player and 195.5 or 2.5
    check(key,{style="forever",dragon="winged",dragonX=(player and -30 or 115)/198,
        dragonY=(player and -9.5 or -8.5)/71,dragonW=110/198,dragonH=(player and 91 or 90)/71},
        198,71,edge,11.5,60)
    check(key,{style="big",dragon="silver",dragonX=(player and -17 or 114)/198,
        dragonY=(player and -14.5 or -13.5)/71,dragonW=100/198,dragonH=100/71},
        198,71,edge,19.5,60)
end

-- Auras below the bar cannot obscure either the wind or this short lane.
layout("-BigHealthbar-Reduced")
local auras=TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras
auras.w,auras.h=87,18
C.event("PLAYER_TARGET_CHANGED")
C.command("test day sandstorm heavy")
C.run(30,30)
local moving=0
for _,panel in ipairs(C.frames) do
    if panel.parent==target then
        for _,t in ipairs(panel.textures) do
            if t.shown and t.path and t.path:find("D01",1,true) then moving=moving+1 end
        end
    end
end
assert(moving>=2,"occupied target foot suppressed the sandstorm")
print("BBF sand falls down the free end with both wind directions and clears target auras.")
