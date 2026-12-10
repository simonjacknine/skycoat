local C=dofile("tests/client.lua")
local A=C.load()
local function rendered()
    local rows={}
    local tracker=A.runtime.surfaces.tracker
    assert(tracker.active and tracker.frame:IsVisible())
    for i,r in ipairs(tracker.frame.textures) do
        if r.shown then rows[i]=("%s/%.7f/%.7f/%.7f/%.7f/%.7f"):format(r.path,r.alpha,r.x or 0,r.y or 0,r.w or 0,r.angle or 0) end
    end
    assert(next(rows),"the tracker must display the loop")
    return rows
end
local function equal(a,b)
    for k,v in pairs(a) do assert(b[k]==v,k) end
    for k in pairs(b) do assert(a[k],k) end
end
C.command("schmelze"); C.run(11.5); C.command("loop")
local initial=rendered()
C.run(5,20); equal(initial,rendered())
C.run(5,40); equal(initial,rendered())
C.command("loop"); equal(initial,rendered())
C.command("test 19:30 regen stark"); C.run(12)
local s=A.runtime.sim; local wet=s.wet; local rainKey=s.rainSeed
C.command("wetter klar"); C.run(.2)
assert(s.wet>wet*.98 and s.rain>0 and s.rainSeed==rainKey)
C.command("wetter sonstiges"); C.run(30)
assert(s.rain==0 and s.fall==0 and s.blow==0)
print("Doppelter Fünf-Sekunden-Umlauf ohne Naht und anhaltende Nässe geprüft.")
