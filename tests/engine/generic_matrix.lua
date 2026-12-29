-- Exercise every supported whole-unit rail geometry and quarter-unit
-- diameter. Keep expected contacts independent of the provider's table.
local C=dofile("tests/client.lua")
local A=C.load()
local palette=C.loadAddon("Skycoat_Palettes")
local fit=A.selectGenericProfile
local checked=0
local function family(name)
    local profiles=assert(palette.genericPreset(name))
    assert(profiles==palette.genericPreset(name),"rebuilt "..name)
    return profiles
end
for _,id in ipairs({"rect_3slice_pixelborder","rect_3slice_rounded"}) do
    local profiles=family(id)
    assert(#profiles==5)
    for width=80,1060 do
        local p=assert(fit(profiles,width,12))
        local expected=width<=192 and 192 or width<=308 and 308 or width<=460 and 460
            or width<=600 and 600 or 1060
        assert(p.width==expected and p==fit(profiles,width,200))
        assert((p.clip.shoulders~=nil)==(id=="rect_3slice_rounded"))
        for _,layer in ipairs(p.layers) do
            if layer.center and layer.class~="lightning" then
                assert(layer.width>=width-p.clip.left-p.clip.right,layer.class.." gap at "..width)
            end
        end
        checked=checked+1
    end
    assert(not fit(profiles,79.99,40) and not fit(profiles,1060.01,40) and not fit(profiles,80,11.99))
end
local rail=family("rail_vertical")
for width=32,64 do
    for height=80,562 do
        assert(fit(rail,width,height)==rail[1])
        checked=checked+1
    end
end
assert(not fit(rail,31.99,100) and not fit(rail,64.01,100))
assert(not fit(rail,45,79.99) and not fit(rail,45,562.01))

local function sweep(name,refs,low,high)
    local profiles=family(name)
    assert(#profiles==#refs)
    for i,size in ipairs(refs) do
        assert(profiles[i].width==size and profiles[i].height==size and profiles[i].uniform)
    end
    for size=low,high,.25 do
        local p=assert(fit(profiles,size,size),name.." gap at "..size)
        assert(math.abs(size/p.width-1)<=.125)
        for _,other in ipairs(refs) do
            local delta=math.abs(other-size)
            if delta<=other/8 then
                assert(math.abs(p.width-size)<=delta)
                if math.abs(p.width-size)==delta then assert(p.width<=other) end
            end
        end
        assert(not fit(profiles,size,size+.02) and not fit(profiles,size,size-.02))
        checked=checked+1
    end
    assert(not fit(profiles,low-.01,low-.01) and not fit(profiles,high+.01,high+.01))
end
sweep("grid_slot_square",{24,28,32,36,40,45,48,56,64,72,80,96},21,108)
sweep("circle_ring_standard",{32,36,40,48,56,64,80,96,120,128,144,160,192,224,256},28,288)
print(checked.." generic surface dimensions verified.")
