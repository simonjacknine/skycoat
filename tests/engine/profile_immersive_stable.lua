-- The main row and both utility strips need no Lua animation clock.
local C,A,groups=dofile("tests/fixtures/action_winter_fixture.lua")(6257,false,false,
    dofile("tests/fixtures/immersive_utility_fixture.lua"))
local renderer=A.profileRenderer
C.command("effect immersive")
C.run(.75,60)
local keys={"actionbar","actionmenu","actionbags"}
local wanted,panels={},{}
for _,key in ipairs(keys) do
    assert(renderer:isBound(key))
    wanted[select(2,A.resolveWeatherProfile(key))]=key
end
for _,p in ipairs(C.frames) do
    if p.anchor and wanted[p.anchor] and p.parent==UIParent then
        local key=wanted[p.anchor]
        panels[key]=p
        -- Three winter layers, four water channels and one shared fog strip.
        assert(#p.textures<=8,"per-button animation on a stock strip")
    end
end
local s=A.newWeatherState(6257)
local now=GetTime()+10
local function draw()
    now=now+.25
    renderer:update(s,now,now,true,1)
end
local function check(id)
    for _,key in ipairs(keys) do
        local found=false
        for _,t in ipairs(panels[key].textures) do
            if t.shown and t.path:find(id,1,true) then found=true end
        end
        assert(found,key.." missing "..id)
    end
end
s.kind,s.snow,s.fall,s.surfaceC="snow",1,1,-10
s.mist=.16
draw()
check("Full")
check("S01")
check("Fog/MainH02")
s.kind,s.snow,s.fall,s.surfaceC,s.melt="clear",.7,0,9,.9
draw()
check("Thaw5")
check("R04")
local changes=0
local function unexpected() changes=changes+1 end
for _,panel in pairs(panels) do
    for _,t in ipairs(panel.textures) do
        t.SetTexture,t.SetTexCoord,t.SetPoint,t.ClearAllPoints,t.SetSize=unexpected,unexpected,unexpected,unexpected,unexpected
    end
end
for _,g in ipairs(groups) do
    if wanted[g.texture.owner.anchor] and g.playing then g.Play=unexpected end
end
for i=1,1200 do draw() end
assert(changes==0)
check("R04")
print("1,200 steady samples on three Immersive strips without geometry writes, texture swaps, UV writes or loop restarts.")
