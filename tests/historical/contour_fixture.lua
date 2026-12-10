-- Instantiate the retired components directly. No addon entry point, events,
-- scheduler or fallback renderer is installed by this fixture.
return function(C)
    C.nativeModuleKeys = {"minimap","tracker","player","target","actionbar"}
    C.nativeContourKeys = {"tracker","target"}
    local A = {}
    local modules = {
        "Scene", "Live", "ClimateCatalog", "ZoneClimate", "Model","ContourModel", "PaletteMasks", "WeatherPalettes",
        "Furrows", "Runoff", "BrushMaterial", "Light", "ProfileGeometry", "EdgeLayout", "Adapters", "UnitEdges",
        "ActionEdges", "UIAdapters", "RunoffPaths", "RenderCadence", "RimMaterial", "Surface",
        "SandWind", "Overhang", "EffectRegistry", "EffectSnowfall", "BrushView", "BrushInput",
    }
    for _, name in ipairs(modules) do
        local loadModule = assert(loadfile("Skycoat/"..name..".lua"))
        if name == "UIAdapters" then
            local loadContours = assert(loadfile("Skycoat/ContourAdapters.lua"))
            loadContours("Skycoat", A, loadModule("Skycoat", A))
        else
            loadModule("Skycoat", A)
        end
    end
    local R = {edges={}, surfaces={}, light={}, effectRate=1, simulationRate=1, effectPhases={}}
    A.runtime = R
    A.mixLight(R.light, 720, true)
    for _, key in ipairs(A.edgeKeys) do R.edges[key] = A.newOverhang(key) end
    R.surfaces.minimap = A.newSurface("minimap")
    R.surfaces.tracker = A.newSurface("tracker")
    local ui = A.inspectUI()
    local host, art, arcs, clip = A.findSurface("tracker", ui)
    R.surfaces.tracker:bind(host, art, arcs, clip)
    R.edges.tracker:bind(A.resolveEdges("tracker", host, art, clip and clip.open or arcs, ui))
    R.edges.target:bind(A.resolveEdges("target", nil, nil, nil, ui))
    return A
end
