local C=dofile("tests/client.lua")
dofile("tests/unit_fixture.lua")(C)
dofile("tests/action_fixture.lua")(C)
local A=C.load()
local R=A.runtime
local live=R.real
C.command("seed 1701")
C.command("material")
assert(R.mode=="material" and A.period.material==128,"the material study needs its own 128 second timeline")
local study=R.sim
assert(study.seed==1701 and study~=live and not SkycoatDB.wischen)
local stages={{0,1446,"sand",3},{24,1446,"rain",1},{27,1446,"clear"},{30,1446,"rain",3},{35,1446,"clear"},
              {40,1446,"sand",3},{68,1429,"rain",3},{91,1426,"rain",2},{107,1426,"clear"},{114,1455,"clear"}}
for i,row in ipairs(stages) do
    local finish=stages[i+1] and stages[i+1][1] or 128
    for _,t in ipairs({row[1],finish-.001,128+row[1]}) do
        local m,k,n,g,day,air,place,ambient=A.materialScene(t)
        assert(m==720 and day and g==1 and k==row[3] and n==row[4] and place)
        assert(air==A.climateCatalog.maps[row[2]] and ambient==A.climateCatalog.ambientByMap[row[2]])
    end
end
C.run(26,8)
assert(study==R.sim and study.kind=="rain" and study.drift>.1 and R.real==live)
C.command("effekt leicht")
C.run(17,8)
assert(R.sim==study and study.kind=="sand" and SkycoatDB.effekt==1)
C.command("live")
assert(R.real==live and R.mode=="live" and not SkycoatDB.wischen and R.real.kind=="clear")
print("Materialstudie mit durchgehendem Zustand, unabhängiger Eingabe und Rückkehr zu Spieldaten geprüft.")
