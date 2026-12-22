local C=dofile("tests/client.lua")
local A=C.load()
local host=C.native(UIParent,"Frame",100,200,120,18)
local art=C.native(host,"Texture",100,200,120,18)
local calls={native=0,override=0}
local function native()
    calls.native=calls.native+1
    return "native",host,art,120,18
end
A.registerBuiltinWeatherTarget("minimap",native)
local function resolve() return select(3,A.resolveWeatherProfile("minimap")) end
assert(not resolve() and calls.native==0,"missing artwork is a zero-probe path")
local stock,alternate={},{}
A.registerWeatherProfile("minimap","native",stock)
assert(A.builtinWeatherTargetActive("minimap","native"))
assert(resolve()==stock and calls.native==1)

A.registerWeatherTarget("minimap",function()
    calls.override=calls.override+1
    return "alternate",host,art,120,18
end)
assert(not A.builtinWeatherTargetActive("minimap","native"))
assert(not resolve() and calls.native==1,"missing alternate artwork must not fall through to stock")
A.registerWeatherProfile("minimap","alternate",alternate)
assert(resolve()==alternate and calls.override==2)
A.registerWeatherTarget("minimap",nil)
assert(resolve()==stock and calls.native==2,"releasing a target must restore the built-in resolver")
A.registerWeatherProfile("minimap","native",nil)
assert(not A.hasWeatherProfile("minimap","native") and not resolve())
print("Prepared targets retain native resolvers and exclude mismatched artwork.")
