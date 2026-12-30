local C,A,_,fixture=dofile("tests/fixtures/action_winter_fixture.lua")(1729,false,false,function()
    SkycoatDB.effekt=3
    MainStatusTrackingBarContainer.visible=false
end)
fixture.bar.hideBarArt,fixture.bar.BorderArt.visible=true,false
local bar,anchor,p,w,h=A.resolveWeatherProfile("actionbar")
local v=A.newProfilePlayback("actionbar")
dofile("tests/fixtures/native_flight_fixture.lua")(nil,{cold={}})
C_Timer={After=function() error("unexpected load") end}
assert(v:bind(bar,anchor,p,w,h,nil,3,nil,nil,nil,p.slotGrid))
local grid=v.slotLayout
A.updateSlotMasks(grid,4095)
local function snow(amount,thaw)
    v:setClass("snow",amount,0,thaw,false,false,.1,false,amount,{seed=11})
end
snow(.5,false)
local row=assert(v.activeCover)
local function finish()
    local group=row.mix.group
    assert(group.playing)
    group.playing=false
    group.scripts.OnFinished()
end
finish()
snow(1,false)
assert(row.mix.overlap)
A.updateSlotMasks(grid,4095-32)
local mask=assert(row.texture.masks[1])
assert(row.mix.texture.masks[1]==mask)
assert(mask.path=="ActionSnowEnds" and mask.x==0 and mask.w==233)
local nextMask=assert(row.single[2].texture.masks[1])
assert(nextMask.x==282 and nextMask.w==280 and nextMask==row.single[2].mix.texture.masks[1])
assert(v.classes.ice[1].texture.masks[1]==mask,"frost must stop at the same contour")
assert(row.texture.uv[2]==row.mix.texture.uv[2] and math.abs(row.texture.uv[2]-233/562)<.00001)
finish()
snow(.25,true)
assert(row.mix.texture.masks[1]==mask and row.texture.masks[1]==mask)
finish()
local sand=v.classes.sand[1]
v:setClass("sand",.75,0,false,false,false,.1,false,0,{seed=11})
local sandMask=assert(sand.texture.masks[1])
assert(sandMask==mask and sand.wash.texture.masks[1]==sandMask)
assert(sand.dune.original.w==233 and sand.dune.wash.original.w==233)
assert(sand.dune.texture.masks[1]==sandMask and sand.dune.wash.texture.masks[1]==sandMask)
A.updateSlotMasks(grid,0)
for _,t in ipairs(v.frame.textures) do assert(not t.shown and #t.masks==0,t.path) end
A.updateSlotMasks(grid,1)
v:setClass("sand",.75,0,false,false,false,.1,false,0,{seed=11,wet=.04})
assert(sand.wash.shown and sand.wash.path:match("D03") and sand.path:match("D02"))
-- The two pairs have swapped since the last slot change. Move an
-- isolated dune with both finishes still visible.
A.updateSlotMasks(grid,4)
assert(sand.dune.original.x==94 and sand.dune.wash.original.x==94)
for _,plane in ipairs({sand,sand.wash,sand.dune,sand.dune.wash}) do
    local uv=plane.texture.uv
    assert(uv[1]==sand.texture.uv[1] and uv[2]==sand.texture.uv[2])
end
for _,anchor in ipairs({sand.dune.original,sand.dune.wash.original}) do
    local uv=sand.texture.uv
    local scale=anchor.w/((uv[2]-uv[1])*562)
    assert(anchor.w==45 and math.abs(anchor.h-33.5*scale)<.00001)
    assert(math.abs(anchor.y+1.5*scale)<.00001)
end
v:setClass("sand",.75,0,true,false,false,.1,false,0,{seed=11,wet=1})
assert(not sand.wash.shown and sand.path:match("D03") and sand.texture.masks[1]==mask)
assert(math.abs(row.texture.uv[2]-row.texture.uv[1]-76/562)<.00001)
assert(row.texture.uv[1]==row.mix.texture.uv[1] and row.texture.uv[2]==row.mix.texture.uv[2])
A.updateSlotMasks(grid,4095)
assert(row.mix.original.w==562 and math.abs(row.texture.uv[2]-row.texture.uv[1]-1)<.00001)
assert(sand.dune.original.w==562 and sand.dune.wash.original.w==562)
assert(sand.dune.original.h==33.5 and sand.dune.wash.original.h==33.5)
assert(#row.mix.texture.masks==0 and #row.texture.masks==0)
print("Overlapping snow, thaw and sand buffers follow the same visible slots.")
