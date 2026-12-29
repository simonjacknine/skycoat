local addonName, palette = ...
local api = SkycoatWeatherProfiles
local loose = {snow="fall", wind="wind", storm="wind"}
api.RegisterParticleClass({
    id="snowslide", label="Loose snow on edges", material="snow",
    start=.20, full=.72, signals=loose, thaw=true,
})
api.RegisterParticleClass({
    id="icechips", label="Ice chips", material="icefringe",
    start=.48, full=.87, signals=loose, thaw=true, fragments=true,
})

-- Layers are ordinary profile subscribers. Each atlas packs a complete
-- particle system for one contact area, with the layout fixed at bind time.
local root = "Interface\\AddOns\\" .. addonName .. "\\Media\\Particles\\"
local particles=palette.particles
local function emitter(id)
    local spec = particles[id]
    return {class=spec.class, point="TOPLEFT", relativePoint="TOPLEFT",
        x=spec.x, y=spec.y, width=spec.width, height=spec.height, minEffect=spec.minEffect,
        phases={root .. id .. ".tga"}, loop=spec.loop, motionKey=spec.motionKey or "v1.Particles."..id,
        motion=spec.motion, motionVariants=spec.motionVariants}
end
palette.emitter = emitter
