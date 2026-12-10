local C=dofile("tests/client.lua")
local A=C.load()
assert(not A.inspectUI and not A.uiOuterEdge, "packaged provider ownership must work without obstacle or contour inspectors")
assert(type(A.registerBuiltinWeatherTarget)=="function","built-in targets must retain their resolver when a skin is removed")

local host=C.native(UIParent,"Frame",100,200,120,18)
local art=C.native(host,"Texture",100,200,120,18)
local calls={native=0,skin=0,external=0}
local function native()
    calls.native=calls.native+1
    return "native",host,art,120,18
end
A.registerBuiltinWeatherTarget("minimap",native)
A.profileSkinAdapters={TestSkin=true}
local claimed=false
A.resolveSkinWeatherTarget=function(key)
    assert(key=="minimap")
    calls.skin=calls.skin+1
    return claimed,"skin",host,art,120,18
end
local function resolve() return select(3,A.resolveWeatherProfile("minimap")) end
assert(not resolve() and calls.native==0 and calls.skin==0,"missing artwork is a zero-probe path")
local stock,skin={},{}
A.registerWeatherProfile("minimap","native",stock)
assert(A.builtinWeatherTargetActive("minimap","native"))
assert(resolve()==stock)
claimed=true
assert(not resolve() and calls.native==1,"a claimed skin without a matching palette must suppress stock art")
A.registerWeatherProfile("minimap","skin",skin)
assert(resolve()==skin)
A.registerUIAdapter({id="Unidentified",keys={"minimap"},inspect=function()
    error("profile resolution must never invoke this obstacle scanner")
end})
assert(not resolve(),"ambiguous ownership must leave the minimap bare")
A.registerWeatherTarget("minimap",function()
    calls.external=calls.external+1
    return "skin",host,art,120,18
end)
assert(not A.builtinWeatherTargetActive("minimap","native"))
assert(resolve()==skin and calls.external==1,"an explicit profile provider owns its target")
A.registerWeatherTarget("minimap",nil)
A.unregisterUIAdapter("Unidentified")
assert(resolve()==skin,"removing an override must restore the built-in resolver")
claimed=false
assert(resolve()==stock)
A.registerWeatherProfile("minimap","native",nil)
assert(not A.hasWeatherProfile("minimap","native") and not resolve())
print("Prepared targets retain native resolvers and exclude missing or ambiguous skins.")
