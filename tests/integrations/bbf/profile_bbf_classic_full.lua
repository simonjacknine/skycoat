-- Inspect the layers playback actually binds, including the selected
-- portrait variant and the painted (rather than padded) fracture sockets.
local C,A=dofile("tests/fixtures/bbf_fixture.lua")(true)
local bbf=C.addons.Skycoat_BetterBlizzFrames.bbf
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
local tga=dofile("tests/helpers/tga.lua")
local function find(view,class,fragment)
    for _,row in ipairs(view.classes[class] or {}) do
        if row.phases[1]:find(fragment,1,true) then return row end
    end
end
local function bounds(row)
    local b=row.texture
    local left,top,right,bottom=math.huge,math.huge,-math.huge,-math.huge
    tga(row.phases[#row.phases],function(x,y,a,w,h)
        if a<30 then return end
        x,y=b.x+(x+.5)*b.w/w,-b.y+(y+.5)*b.h/h
        left,top=math.min(left,x),math.min(top,y)
        right,bottom=math.max(right,x),math.max(bottom,y)
    end)
    return left,top,right,bottom
end
local function release(view,class,row)
    local flight=row.flight
    local base,book=row.texture,flight.texture
    assert(base.x==book.x and base.y==book.y and base.w==book.w)
    assert(book.h==base.h*(class=="icicle" and 2 or 1))
    view:setClass(class,1,0,false)
    view:setClass(class,.04,1,true,true,false,.1,true)
    assert(flight.shown and flight.group.playing and row.path==row.split.rest)
    flight.group.scripts.OnFinished()
end

for _,key in ipairs({"player","target"}) do
    local player=key=="player"
    local parent,anchor,source=A.resolveWeatherProfile(key)
    local view=A.newProfilePlayback(key)
    assert(view:bind(parent,anchor,source,source.width,source.height,nil,3,1))
    local sourceClasses=view.classes
    for _,big in ipairs({false,true}) do
        for _,name in ipairs({"classic","elite","rare","rareElite"}) do
            local label=key.." "..name..(big and " big" or "")
            local profile=bbf.fit(key,source,{style=big and "classicBig" or name,big=big,ornament=name})
            local function bind(tier,variant,scale)
                assert(view:bind(parent,anchor,profile,232*scale,100*scale,nil,tier,variant))
            end
            bind(3,1,1)
            for class in pairs(sourceClasses) do assert(view.classes[class],label.." missing "..class) end
            for _,native in ipairs(source.immersive) do
                local row=assert(find(view,native.class,"Immersive"),label.." missing "..native.class)
                assert(row.phases==native.phases and row.texture.w>176 and row.texture.h>=60,
                    label.." squeezed "..native.class)
            end
            local l,t,r,b=bounds(find(view,"ice","Immersive"))
            assert(math.abs((player and r or l)-(player and 228.6 or 3.4))<3 and t<18 and b>69,
                label.." interior misses the portrait or outer edge")
            assert(find(view,"runoff","R02"),label.." missing inner rain")
            assert(find(view,"snow","BBFRelease").stageSplits,label.." missing snow lip release")
            local plate=assert(find(view,"glaze","I05"),label.." missing side plate")
            l,t,r,b=bounds(plate)
            assert(plate.split and math.abs((player and l or r)-(player and 228.6 or 3.4))<2
                and t>21 and b<66,label.." floating side plate")
            if not player then assert(profile.targetFoot.icicle=="hide") end
            local sockets={}
            for i=1,3 do
                bind(2,i,.75)
                assert(not find(view,"ice","Immersive") and not find(view,"runoff","R02"))
                local residue=assert(find(view,"snow","S03"),label.." missing residual snow")
                assert(residue.thaw~=residue.phases)
                local tip=assert(find(view,"icicle","I03Tip"),label.." missing long icicle")
                assert(tip.split and tip.thaw~=tip.phases and tip.texture.h==24)
                l,t,r,b=bounds(tip)
                local center=(l+r)/1.5
                assert(math.abs(t/.75-65)<1.5 and center>(player and 119 or 5)
                    and center<(player and 227 or 113),label.." misplaced icicle socket")
                if player then assert(not sockets[center],label.." repeated socket") end
                sockets[center]=true
                release(view,"icicle",tip)
                release(view,"glaze",find(view,"glaze","I05"))
            end
            bind(1,1,1)
            assert(not view.classes.icicle and find(view,"ice","PortraitFrost"))
        end
    end
end
print("Classic BBF interiors, rain and breakable ice follow the portrait and exposed rim.")
