local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
local paths={"Interface\\AddOns\\Skycoat\\Media\\Soft.tga","Interface\\AddOns\\Skycoat\\Media\\Dense.tga"}
local book={columns=4,rows=4,frames=16,seconds=1}
local function strip(d) return {phases=paths,depth=d,loop=book} end
local row={class="snowslide",flanks=true,left=strip(5.5),right=strip(3.5)}
local register=SkycoatWeatherProfiles.RegisterActionBarPalette
local main="UI-HUD-ActionBar-Frame-Horizontal"
assert(not register(main,{row}),"multiple books must be explicitly opted in")
book.byAmount=true
assert(register(main,{row}),"missing native flank contract")
local p=assert(select(3,A.resolveWeatherProfile("actionbar")))
local function reject()
    assert(not register(main,{row}))
    assert(select(3,A.resolveWeatherProfile("actionbar"))==p)
end
row.right.depth=3.6
reject()
row.right=strip(3.5)
row.left.depth=5.6
reject()
row.left=strip(5.5)
row.left.inset=.1
reject()
row.left=strip(5.5)
row.top=strip(1)
reject()
row.top=nil
row.right=nil
reject()
row.right=strip(3.5)
row.right.loop=nil
reject()
row.right=strip(3.5)
assert(not register("Blizzard-ActionBar-Horizontal-6x2-P2",{row}))
assert(not register("Blizzard-ActionBar-Vertical",{row}))
book.byAmount=1
reject()
