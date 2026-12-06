local C=dofile("tests/client.lua")
dofile("tests/action_fixture.lua")(C)
C.day=true
C_Map={
    GetBestMapForUnit=function() return 1446 end,
    GetMapInfo=function(id) if id==1446 then return {mapID=id,mapType=3,name="Tanaris"} end end,
}
local x,y,reads=0,0,0
function GetCursorPosition() reads=reads+1; return x,y end
SkycoatDB={wischen=true}
local A=C.load()
local R=A.runtime
C.run(36)
assert(reads>0 and R.mode=="live","a saved opt-in must use the live pointer after login")
local corner=R.real.runoff.actionbar[1]
local other=R.real.runoff.actionbar[2]
local function aim(offset)
    local edge=R.edges.actionbar
    local r=edge.pool.sandDrift[1]
    assert(r and r.shown)
    local ax,ay=edge.geom.anchor:GetCenter()
    local scale=edge.geom.anchor:GetEffectiveScale()
    x,y=(ax+r.x+r.ny*offset)*scale,(ay+r.y-r.nx*offset)*scale
end
aim(-10); C.run(.3,40)
local before,opposite=corner.drift,other.drift
aim(10); C.advance(.04)
local function sum(list) local n=0; for _,v in ipairs(list) do n=n+v end; return n end
assert(corner.furrow and sum(corner.furrow.cuts)>before*.05 and sum(corner.furrow.piles)>0
    and math.abs(corner.drift-before)<.0005 and not other.furrow and other.drift>=opposite-.0001
    and R.live.kind=="clear" and R.real.sandImpact==0,"a live stroke must push the local dune into a conserved endwall")
C.event("PLAYER_LOGOUT")
assert(SkycoatDB.wischen and SkycoatSurface.world)
local saved=corner.drift
local fresh=dofile("tests/client.lua")
dofile("tests/action_fixture.lua")(fresh)
local reloaded=fresh.load().runtime
assert(SkycoatDB.wischen and math.abs(reloaded.real.runoff.actionbar[1].drift-saved)<.00001
    and math.abs(reloaded.real.runoff.actionbar[2].drift-other.drift)<.00001,
    "reload must preserve the option and each bank's remaining amount")
local loaded=reloaded.real.runoff.actionbar[1].furrow
assert(loaded and loaded.at==corner.furrow.at and math.abs(sum(loaded.cuts)-sum(corner.furrow.cuts))<.00001
    and math.abs(sum(loaded.piles)-sum(corner.furrow.piles))<.00001 and not reloaded.real.runoff.actionbar[2].furrow)
fresh.command("aus")
local count=reads
fresh.run(1)
assert(reads==count and not reloaded.edges.actionbar.active,"globally hidden weather must not sample the pointer")
fresh.command("an"); fresh.run(.12)
fresh.command("wischen aus")
fresh.command("status")
assert(not SkycoatDB.wischen)
for _,f in ipairs(fresh.frames) do
    if f~=fresh.minimapButton then
        assert(not f:IsMouseEnabled() and not f.mouse and not f.wheel and not f.scripts.OnMouseDown
            and not f.scripts.OnMouseUp and not f.scripts.OnEnter, "weather frames must remain passive")
    end
end
print("Live-Berührung bei klarem Himmel, kontoweite Einstellung, lokaler Rest nach Reload und globales Aus geprüft.")
