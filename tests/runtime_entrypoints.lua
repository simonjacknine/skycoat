-- The two shipped addons must work without the retired companion or any
-- private registration, preview or measurement entry points.
local C=dofile("tests/client.lua")
local A=C.load()
C.loadAddon("Skycoat_Palettes")
assert(not io.open("Skycoat_Benchmark/Skycoat_Benchmark.toc"),"retired companion still loadable")
assert(not Skycoat_RegisterBenchmark)
assert(not SLASH_SKYCOATBENCHMARK1 and not SlashCmdList.SKYCOATBENCHMARK)
local hooks={"countBenchmark","measureBenchmarkRoot","sampleBenchmarkPeak","interruptBenchmarkPreview"}
for _,name in ipairs(hooks) do assert(A[name]==nil,name) end

local function output(command)
    local start=#C.messages+1
    C.command(command)
    return table.concat(C.messages,"\n",start)
end
local help=output("unknown-command")
assert(#help>0 and not help:lower():find("benchmark",1,true) and not help:find("/skybench",1,true))
assert(output("benchmark")==help and output("benchmark detail 5")==help)

-- A dormant hook would be nil even if a hot path still consulted it.
for _,addon in ipairs({"Skycoat","Skycoat_Palettes"}) do
    for line in io.lines(addon.."/"..addon..".toc") do
        local path=line:match("^([%w_]+%.lua)%s*$")
        if path then
            local f=assert(io.open(addon.."/"..path))
            local source=f:read("*a")
            f:close()
            for _,name in ipairs(hooks) do
                assert(not source:find(name,1,true),path.." still references "..name)
            end
        end
    end
end
print("Only production commands and runtime entry points are present.")
