local C=dofile("tests/client.lua")
local bar=dofile("tests/action_fixture.lua")(C)
local x,y,reads=0,0,0
local held,look,carried,focus,unreadable,invisible
function GetCursorPosition()
    reads=reads+1
    if unreadable then error("cursor unavailable") end
    return x,y
end
function IsMouseButtonDown() return held end
function IsMouselooking() return look end
function GetCursorInfo() return carried end
function IsCursorVisible() return not invisible end
function GetMouseFoci() return {focus} end
local A=C.load()
local R=A.runtime
local db=SkycoatDB
local edge=R.edges.actionbar
C.command("test 12:00 klar")
C.command("wischen an"); C.run(.35,40)
assert(reads==0,"a dry frame with no movable weather should let the cursor rest")
C.command("wischen aus")
C.command("klima Tanaris")
C.run(36)
assert(reads==0,"mouse input must be dormant until explicitly enabled")
C.command("wischen an")
assert(db.wischen==true,"the player must be able to opt in to mouse brushing")
local state=R.sim
local corner=state.runoff.actionbar[1]
local other=state.runoff.actionbar[2]
local function profile(c)
    if not c.furrow then return 0 end
    local depth=0
    for _,v in ipairs(c.furrow.cuts) do depth=depth+v end
    return depth/c.drift
end
local function aim(offset)
    local r=edge.pool.sandDrift[1]
    local body=r and r.shown and r
    for _,slice in pairs(edge.pool.sandFurrowBase or {}) do
        if slice.shown and slice.routeID==1 then body=slice.sandBase; break end
    end
    assert(body,"the test gestures cross a visible, settled dune")
    local ax,ay=edge.geom.anchor:GetCenter()
    local scale=edge.geom.anchor:GetEffectiveScale()
    x=(ax+body.x+body.ny*offset-body.nx*body.h*.37)*scale
    y=(ay+body.y-body.nx*offset-body.ny*body.h*.37)*scale
end
local function glide()
    aim(-4); C.advance(.045)
    aim(4); C.advance(.045)
end
local function unchanged(reason)
    local previous,at=profile(corner),corner.furrow and corner.furrow.at
    glide()
    assert(math.abs(profile(corner)-previous)<.0005 and (corner.furrow and corner.furrow.at)==at,reason)
end

aim(0); C.run(.4,40)
assert(corner.drift>.02 and not corner.furrow,"stationary hover and enabling over a dune must leave it in place")
local old,far=corner.drift,other.drift
glide()
assert(profile(corner)>.08 and math.abs(corner.drift-old)<.0005 and not other.furrow,
    "a free moving cursor must push sand into a local endwall")
assert(other.drift>=far-.0001 and R.sim==state and R.mode=="test","the opposite pocket and demo continue")
local disturbed=profile(corner)
C.command("wischen aus")
for _,particle in pairs(edge.pool.brushSpray or {}) do
    assert(not particle.shown,"disabling during a stroke must immediately retire its airborne feedback")
end
assert(profile(corner)==disturbed,"turning brushing off must not undo the local clearing")
C.command("wischen an")
C.run(17)
assert(corner.drift>old*.5 and math.abs(profile(corner)-disturbed)<.002,
    "calm desert deposition must preserve the local cut")

held=true; unchanged("held mouse buttons should leave normal UI dragging alone"); held=false
look=true; unchanged("camera turning should never sweep the frame"); look=false
invisible=true; unchanged("a hidden cursor cannot brush a visible rim"); invisible=false
carried="item"; unchanged("placing an item on the cursor should suspend brushing"); carried=nil
focus=C.native(UIParent,"Button",0,0,20,20)
unchanged("a foreground addon button must block brushing the artwork behind it"); focus=nil
unreadable=true; unchanged("unavailable cursor data must not produce an old stroke"); unreadable=false
aim(30); C.advance(.045)
local before=profile(corner)
aim(-30); C.advance(.6)
assert(math.abs(profile(corner)-before)<.0005,"a frame stall must not join unrelated cursor positions")
aim(460); C.advance(.045); aim(-460); C.advance(.045)
assert(math.abs(profile(corner)-before)<.0005,"a cursor warp must not sweep across the UI")
C.command("wischen aus")
local sleeping=reads
unchanged("the disabled input mode should not remove material")
assert(reads==sleeping and db.wischen==false)

-- A real scale/reflow event updates the anchor, and the next sample only arms.
C.command("wischen an")
bar.layout{scale=1.38,x=540,y=70,endcaps=false}
C.event("UI_SCALE_CHANGED")
C.run(.25)
aim(-6); C.advance(.045); C.advance(.045)
before=profile(corner)
aim(6); C.advance(.045)
assert(profile(corner)>before+.015 and not other.furrow,"cursor pixels must be converted at the native anchor's effective scale")
C.combat=true; C.event("PLAYER_REGEN_DISABLED")
sleeping=reads
x,y=x+55,y+20; C.run(.6)
assert(reads==sleeping and not edge.active,"brushing must sleep during combat")
C.combat=false; C.event("PLAYER_REGEN_ENABLED")
C.command("live")
assert(R.real~=state and R.mode=="live" and R.real.sandImpact==0,"a test stroke must stay inside its demo")
print("Optional passive cursor, native scale, local sand, focus, camera, drag, warp, combat and disable/re-enable passed.")
