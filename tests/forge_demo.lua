local C=dofile("tests/client.lua")
local A=C.load()
C.command("seed 1729")
C.command("schmiede")
local runtime=A.runtime
assert(runtime.mode=="schmiede","the portable forge study must be available as a slash command")
local live=runtime.real
local s=runtime.sim
C.run(27.9)
assert(s~=live and s.snow>.1 and s.ice>.1 and s.surfaceC<0,
    "the cold approach must create actual snow and frozen water before the forge opens")
C.run(.25)
assert(s.glow==0 and s.steam==0 and s.surfaceC<0,"the zone change itself must not light the frame")
local firstSteam,firstGlow,peak
for i=1,32*20 do
    C.advance(.05)
    if not firstSteam and s.steam>.02 then firstSteam=s.age end
    if not firstGlow and s.glow>.02 then firstGlow=s.age end
    if not peak or s.steam>peak then peak=s.steam end
end
assert(firstSteam and firstGlow and firstSteam<firstGlow and peak>.09,
    "the study must visibly vaporize residue before the metal lights up")
assert(s.glow>.65 and s.snow<.03 and s.ice<.03 and s.kind=="clear")
local statusLine=#C.messages+1
C.command("status")
local metal=("Fassung %+.1f °C"):format(s.surfaceC):gsub("%.",",")
assert(C.messages[statusLine]:find("Eisenschmiede · +42 °C",1,true)
    and C.messages[statusLine]:find(metal,1,true),
    "the forge study must identify its simulated air and the lagged metal temperature together")
C.run(22)
assert(s.surfaceC<0 and s.glow==0 and s.steam<.015,"returning to the snowfield must cool the same frame")
C.run(4)
assert(s==runtime.sim and s.kind=="snow","the same portable study must repeat")
local function cue(t)
    local m,k,n,_,day,air,place=A.forgeScene(t)
    return table.concat({m,k,n or "",tostring(day),air,place},"/")
end
for _,t in ipairs({1,17,26,32,63,80}) do assert(cue(t)==cue(t+A.period.schmiede)) end
assert(cue(32):find("Eisenschmiede",1,true))
C.command("schmiede"); C.run(28.15,40)
assert(runtime.sim.seed==s.seed and runtime.sim.snow>.1 and runtime.sim.ice>.1)
C.command("wetter regen")
assert(runtime.mode=="test" and runtime.manual.place=="Eisenschmiede" and runtime.manual.thermal==42
    and runtime.sim.ice>.1 and runtime.sim.kind=="rain","changing one input must preserve the sampled zone and residue")
C.command("live")
assert(runtime.mode=="live" and runtime.real==live and live.kind=="clear" and (live.glow or 0)==0)
print("Schmiedeprobe mit Schneebelag, Eis, Dampf, anhaltender Glut, Abkühlung und Rückkehr in den Live-Modus geprüft.")
