-- Shared artwork policies. All times are seconds at 100% effect speed.
-- A layer (or a fitted strip) can supply its own motion table instead.
local _,palette=...
local api=SkycoatWeatherProfiles
-- Unit skins share the straight tracker ledges and have dedicated rims.
palette.unitShapes={}
local material={
    snow={mode="material",blendSeconds=.52},
    ice={mode="material",blendSeconds=.42},
    glaze={mode="material",blendSeconds=.42},
    icefringe={mode="material",blendSeconds=.46},
    icicle={mode="material",blendSeconds=.4},
    rainfilm={mode="material",blendSeconds=.32},
    sand={mode="material"}, -- atomic dry/wet pair at the same mass
}
local triggered={mode="triggered"} -- the event owns the duration and end pose
local flow={
    snowfall={mode="calibrated",jitter=.02},
    snowdrift={mode="intermittent",speedMin=.77,speedMax=1.24,opacityMin=.58,
        leadMin=.45,leadMax=1.8,pauseMin=.9,pauseMax=2.2,pauseChance=.14,weakPauseChance=.56},
    snowslide={mode="intermittent",support="snow",speedMin=.85,speedMax=1.16,opacityMin=.68,
        leadMin=.45,leadMax=1.8,pauseMin=1.2,pauseMax=3.8,pauseChance=.24,weakPauseChance=.74,
        weakDelay=1.2,avoidRepeats=3,blendSeconds=.22},
    icechips={mode="intermittent",speedMin=.91,speedMax=1.09,opacityMin=.76,
        pauseMin=1.1,pauseMax=3.6,pauseChance=.25,weakPauseChance=.69,avoidRepeats=2,blendSeconds=.16},
    meltwater={mode="continuous",speedMin=.84,speedMax=1.13},
    rain={mode="continuous",speedMin=.92,speedMax=1.08,blendSeconds=.14},
    storm={mode="continuous",speedMin=.89,speedMax=1.12,blendSeconds=.15},
    rainfilm={mode="continuous",speedMin=.81,speedMax=1.19},
    runoff={mode="continuous",speedMin=.78,speedMax=1.15,avoidRepeats=3,blendSeconds=.18},
    wind={mode="intermittent",speedMin=.76,speedMax=1.24,opacityMin=.58,
        leadMin=.45,leadMax=1.8,pauseMin=.8,pauseMax=2.6,pauseChance=.14,weakPauseChance=.56},
    sandstorm={mode="continuous",speedMin=.88,speedMax=1.12,avoidRepeats=2,blendSeconds=.28},
    fog={mode="continuous",speedMin=.97,speedMax=1.03,blendSeconds=.65},
    lightning=triggered,icewind=triggered,
}
local drops={mode="intermittent",speedMin=.76,speedMax=1.18,pauseMin=.8,pauseMax=2.4,
    pauseChance=.19,weakPauseChance=.53,avoidRepeats=3,blendSeconds=.14}
local side={mode="intermittent",support="sand",speedMin=.82,speedMax=1.16,opacityMin=.58,
    leadMin=.45,leadMax=1.8,pauseMin=1,pauseMax=2.8,pauseChance=.24,weakPauseChance=.72,
    weakDelay=1.4,avoidRepeats=3,blendSeconds=.28}
local spill={mode="intermittent",support="sand",speedMin=.76,speedMax=1.24,opacityMin=.58,
    leadMin=.45,leadMax=1.8,pauseMin=1,pauseMax=3.25,pauseChance=1,weakDelay=1.6,avoidRepeats=3,contacts=3}

-- Resolve each density once at registration. Both directions share it. The first
-- sheet stays the lossless reference. Alternate books share its Studio box.
local counts={snowslide=6,icechips=5,sandstorm=4,rain=3,storm=3,runoff=6,wind=3,fog=3}
local banks={}
local function addVariants(row,id)
    local count=counts[id]
    if not count or not row.loop or row.loop.gust or row.motionVariants~=nil then return end
    if row.loop.support=="sand" then count=6 end
    local variants={}
    local function add(paths)
        for _,asset in ipairs(paths or {}) do
            local bank=banks[asset]
            if not bank then
                bank={asset}
                local stem=asset:gsub("\\Media\\","\\Media\\Motion\\"):gsub("%.tga$","")
                for i=2,count do bank[i]=stem.."V"..i..".blp" end
                banks[asset]=bank
            end
            variants[asset]=bank
        end
    end
    add(row.phases)
    add(row.thaw)
    row.motionVariants=variants
end

local function configure(row,id)
    if not row then return end
    local loop=row.loop
    if not row.motion then
        if not loop then row.motion=material[id]
        elseif loop.support=="sand" then row.motion=loop.gust and spill or side
        elseif loop.pulse then row.motion=drops
        else row.motion=flow[id] end
    end
    addVariants(row,id)
    if row.compact then configure(row.compact,id) end
    for _,extra in pairs(row.byCover or {}) do configure(extra,id) end
end

local function configureRows(rows)
    for _,row in ipairs(rows or {}) do configure(row,row.class) end
end
palette.configureRows=configureRows

function palette.registerClassic(layers)
    configureRows(layers)
    palette.unitShapes.classic=layers
end

function palette.registerElite(shapes)
    for _,layers in pairs(shapes) do configureRows(layers) end
    palette.unitShapes.elite=shapes
end

function palette.registerPortrait(radius,arc,flat,glass)
    configureRows(arc)
    configureRows(flat)
    configureRows(glass)
    palette.unitShapes.portrait={radius=radius,arc=arc,flat=flat,glass=glass}
end

function palette.RegisterProfile(key,layout,profile)
    if profile.unitFace then profile.unitShapes=palette.unitShapes end
    configureRows(profile.layers)
    configureRows(profile.immersive)
    for _,family in ipairs(profile.variants or {}) do configureRows(family) end
    return api.RegisterProfile(key,layout,profile)
end

function palette.RegisterActionBarPalette(layout,rows,key,fit,buttons)
    for _,row in ipairs(rows) do
        for _,sideName in ipairs({"top","left","right"}) do
            local strip=row[sideName]
            if strip then
                strip.motion=strip.motion or row.motion
                configure(strip,row.class)
            end
        end
    end
    if buttons then
        configure(buttons.flakes,"snowfall")
        configure(buttons.drops,"meltwater")
        for _,kind in ipairs({"horizontal","vertical","tiles"}) do
            configureRows(buttons[kind])
            configureRows(buttons.water and buttons.water[kind])
        end
    end
    return api.RegisterActionBarPalette(layout,rows,key,fit,buttons)
end
