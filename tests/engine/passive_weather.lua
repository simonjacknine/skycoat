-- Effect overlays must leave the pointer alone. The minimap button is
-- independently draggable and has its own interaction tests.
local calls=0
local function readPointer() calls=calls+1; return 100,200 end
GetCursorPosition,GetMouseFoci,GetMouseFocus=readPointer,readPointer,readPointer
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(1729,true,true)
assert(A.journeyStroke==nil and A.pollBrush==nil)
C.command("demo")
C.run(A.preview.period.demo+1,20)
assert(A.profileRenderer:isBound("player") and calls==0)
print("A complete weather journey runs without pointer sampling.")
