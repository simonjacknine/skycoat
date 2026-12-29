local addonName, palette = ...
local api = palette
local data = palette.actionWinter
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\ActionBar\\"

-- Only horizontal ledges can hold a deposit. Side lanes play the native
-- falling-grain book and disappear when airborne sand stops.
local function crestWindows(centres,spans)
    local windows={}
    for i,x in ipairs(centres) do
        local half=spans and spans[i]/2 or 38
        windows[i]={(x-half)/562,(x+half)/562}
    end
    return windows
end
local dunes={
    Grid=crestWindows({43,161,392,513},{76,49,66,72}),
    GridB=crestWindows({109,314,137,487},{54,62,50,84}),
    Head={{0,1}},
}
local function sandStrip(row,depth)
    return {depth=depth or row.height,inset=not depth and row.height-row.y or nil,
        phases=row.phases,thaw=row.thaw,loop=row.loop,motion=row.motion,motionKey=row.motionKey,motionVariants=row.motionVariants}
end
function palette.addBarSand(layers,name,edges)
    local column=name=="Head"
    local flank=palette.sandLayers(column and "Flank" or "ShortFlank")[1]
    if not column then palette.shortFlank=flank end
    local left,right=sandStrip(flank,edges.left),sandStrip(flank,edges.right)
    for _,layer in ipairs(palette.sandLayers(name)) do
        local row={class=layer.class,minEffect=layer.minEffect,top=sandStrip(layer)}
        if layer.class=="sand" and dunes[name] then
            row.top.crowns,row.top.artWidth=dunes[name],layer.width
        end
        if column then
            if layer.class=="sand" then row.headOnly=true
            else row.left,row.right=left,right end
        end
        layers[#layers+1]=row
    end
    if not column then
        layers[#layers+1]={class=flank.class,minEffect=flank.minEffect,flanks=true,left=left,right=right}
    end
end

-- Centres of broad crests in each 562-unit GridS02 master. An isolated
-- button can borrow a complete hill instead of a valley or a cut slope.
local crests={
    {41,112,212,335,507},
    {136,211,308,395,500},
    {96,266,328,404,511},
    {68,141,238,361,428},
}

-- One row per whole surface, never one per slot. The main frame, caps
-- and all XP spans use the same draw. Extra bars draw independently.
local function register(spec,alternate)
    local layers = {}
    local rim=spec.rim or spec.id
    local function add(id, class, stages, suffix, movie)
        local box = movie and movie.box or spec.box
        local cover = class=="snow" or nil
        local row = palette.winterLayer(media,id,{
            class=class, x=box[1], y=-box[2], width=box[3], height=box[4],
            stages=stages, thaw=cover and rim.."R05",
            loop=movie and movie.loop, minEffect=movie and movie.minEffect,
            motion=movie and movie.motion, motionKey=movie and movie.motionKey,
            motionVariants=movie and movie.motionVariants,
        },suffix,"ActionBar")
        if not spec.target then
            -- RegisterActionBarPalette anchors the bottom edge of the strip.
            row = {class=class, snowCover=cover, minEffect=row.minEffect,
                top={depth=box[4], inset=box[2]+box[4], phases=row.phases, thaw=row.thaw, loop=row.loop,
                    motion=row.motion,motionKey=row.motionKey,motionVariants=row.motionVariants}}
        else
            row.snowCover=cover
            if spec.target=="xp" then
                -- The original 3.75-unit strip defines the contact with
                -- the metal. Grow upward on the exposed part of the track.
                row.point="BOTTOMLEFT"
                row.y=-box[2]-box[4]
                row.height=cover and 14 or 6
            end
        end
        layers[#layers+1]=row
    end
    add(rim.."I01","ice",data.frostStages,alternate and "V02" or nil)
    for i=1,data.motifs do
        add(rim.."S02","snow",data.snowStages,i>1 and ("V%02d"):format(i) or "")
        if spec.id=="Grid" and crests[i] then
            layers[#layers].top.crowns=crestWindows(crests[i])
        end
    end
    for _,movie in ipairs(spec.movies or {}) do add(movie.id,movie.class,nil,nil,movie) end
    if spec.id=="Main" then
        local row=palette.flurry("Main")
        layers[#layers+1]={class=row.class,top={depth=row.height,inset=row.height-row.y,
            phases=row.phases,loop=row.loop,motion=row.motion,motionKey=row.motionKey,motionVariants=row.motionVariants}}
    elseif spec.target then
        local row=palette.flurry(spec.id)
        if spec.target=="xp" then row.point,row.y="BOTTOMLEFT",row.y-row.height end
        layers[#layers+1]=row
    end
    if spec.target then
        local contour=spec.target=="xp" and "XP" or spec.id
        local light,storm=palette.addWinds(layers,contour)
        palette.addRain(layers,spec.id)
        for _,row in ipairs(palette.sandLayers(spec.id)) do
            if spec.target=="xp" then row.point,row.y="BOTTOMLEFT",row.y-row.height end
            layers[#layers+1]=row
        end
        local fog=palette.addFog(layers,contour)
        if spec.target=="xp" then
            for _,edge in ipairs({light,storm,fog}) do
                edge.width=spec.width
                edge.point,edge.y="BOTTOMLEFT",edge.y-edge.height
            end
            light.height,storm.height=9,16
        end
        api.RegisterProfile(spec.target,spec.layout,{
            width=spec.width, height=spec.height, layers=layers, snowCoverSalt=3491,
            immersive=spec.target=="xp" and palette.xpInterior(spec) or palette.capInterior(spec),
        })
    else
        -- A grid carries the storm above the flakes, below the flank slides.
        local gustIndex=spec.id=="Grid" and #layers+1 or nil
        palette.addActionFlanks(layers,media,spec,"ActionBar")
        palette.addBarWind(layers,spec.id,nil,gustIndex)
        local surface=alternate and "GridB" or spec.id
        palette.addBarRain(layers,surface)
        palette.addBarSand(layers,surface,spec.flanks)
        palette.addBarFog(layers,spec.id)
        if alternate then
            for i=3,7,2 do api.RegisterActionBarPalette(spec.layout,layers,"actionbar"..i,true,palette.buttonWeather) end
        else
            api.RegisterActionBarPalette(spec.layout,layers,nil,true,palette.buttonWeather)
        end
    end
end
for _,spec in ipairs(data) do
    register(spec)
    if spec.id=="Grid" then register(spec,true) end
    if spec.id=="XPLeft" then
        -- Gamepad has the width of one desktop half. Its own two ends
        -- need a complete winter contour, with the half-width motion.
        local pad={}
        for k,v in pairs(spec) do pad[k]=v end
        pad.layout,pad.rim="UI-HUD-ExperienceBar-Frame-Gamepad","XP"
        register(pad)
    end
end
