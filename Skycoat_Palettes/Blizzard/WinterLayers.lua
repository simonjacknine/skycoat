local addonName, palette = ...
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\PlayerFrame\\Winter\\"
local winter=palette.winter

local function loopPaths(root,loop)
    if loop.byAmount then return {root.."Light.tga",root.."Medium.tga",root..".tga"} end
    return {root..".tga"}
end

-- These groups and authored IDs predate the package split. Keep them stable
-- when moving or renaming art. New lanes can supply their own motionKey.
local function legacyKey(group,id,loop)
    if group and not loop.once then
        return "v1."..group.."."..id..(loop.byAmount and "Light" or "")
    end
end

function palette.addActionFlanks(rows,media,bar,group)
    local edges=bar.flanks
    if not edges then return end
    local function strip(side,depth)
        local id=bar.id..side.."S04Slide"
        return {depth=depth,phases=loopPaths(media..id,edges.loop),loop=edges.loop,
            motionKey=legacyKey(group,id,edges.loop),
            motion=edges.motion,motionVariants=edges.motionVariants}
    end
    rows[#rows+1]={class="snowslide",minEffect=2,flanks=true,
        left=strip("Left",edges.left),right=strip("Right",edges.right)}
end

function palette.winterLayer(media,id,spec,suffix,group)
    suffix=(suffix or "")..".tga"
    local row = {class=spec.class, glass=spec.glass, point="TOPLEFT", relativePoint="TOPLEFT",
        motion=spec.motion, motionVariants=spec.motionVariants,
        x=spec.x, y=spec.y, width=spec.width, height=spec.height, minEffect=spec.minEffect}
    local root = media .. (spec.asset or id)
    if spec.loop then
        row.motionKey=spec.motionKey or legacyKey(group,id,spec.loop)
        row.phases, row.loop = loopPaths(root,spec.loop), spec.loop
        -- Preserve the baked travel distance when a contact is reused at
        -- a different height (chat and fitted action grids).
        if spec.class=="snowfall" then row.loop.fallHeight=spec.height end
    else
        local n = spec.stages
        row.phases, row.thaw = {}, {}
        for i=1,n-1 do
            row.phases[i] = root .. "Grow" .. i .. suffix
            row.thaw[i] = (spec.thaw and media .. spec.thaw or root) .. "Thaw" .. i .. suffix
        end
        row.phases[n] = root .. "Full" .. suffix
        row.thaw[n] = row.phases[n]
    end
    return row
end

local flurries="Interface\\AddOns\\"..addonName.."\\Media\\Harmony\\"
function palette.flurry(name)
    return palette.winterLayer(flurries,name.."S01",palette.flurries[name],nil,"Harmony")
end

local needle = palette.winterLayer(media,"I03Tip",winter.I03Tip)
local split = winter.fracture
split.intact = needle.phases[#needle.phases]
split.texture = media .. "I04Fall.tga"
split.rest = media .. "I04Rest.tga"
split.after = {split.rest}
function palette.winterTip(socket)
    local tip = {}
    for key,value in pairs(needle) do tip[key]=value end
    tip.x, tip.y = tip.x + socket[1], tip.y - socket[2]
    tip.fracture = split
    return tip
end

function palette.surfaceLayer(path,spec,class,full)
    local box=spec.box
    local row={class=class,point="TOPLEFT",relativePoint="TOPLEFT",motion=spec.motion,
        x=box[1],y=-box[2],width=box[3],height=box[4],phases={},thaw={}}
    for i=1,4 do
        row.phases[i]=i==4 and full or path(spec.id.."Grow"..i)
        row.thaw[i]=path(spec.id.."Thaw"..i)
    end
    row.phases[5]=full or path(spec.id.."Full")
    row.thaw[5]=row.phases[5]
    return row
end

function palette.icePlate(path,spec)
    local function plate(name) return path(spec.id..name) end
    -- The complete outline is present at the 75% arming threshold.
    local lip=palette.surfaceLayer(path,spec,"glaze",plate("Intact"))
    local rest=plate("RestFull")
    lip.fracture={x=0,y=0,seconds=spec.seconds,fadeSeconds=spec.fadeSeconds,
        flipbook={columns=spec.book[1],rows=spec.book[2],frames=spec.book[3],
            offsetX=0,offsetY=0,width=lip.width,height=lip.height},
        intact=lip.phases[5],texture=plate("Motion"),rest=rest,
        after={plate("Rest1"),plate("Rest2"),plate("Rest3"),rest,rest},
        rebuild={plate("Repair1"),plate("Repair2"),plate("Repair3")}}
    return lip
end

local winterLayer=palette.winterLayer
local function covers(rows,id,media,data)
    local function path(name) return media .. name .. ".tga" end
    for _,motif in ipairs(data.motifs) do
        local suffix=motif.id~="V01" and motif.id or ""
        local row=winterLayer(media,id,data.layers[id],suffix)
        row.snowCover=true
        if id=="S02" then
            local function lip(name) return path("S04"..motif.id..name) end
            local release,box=data.release,motif.offset
            local stages,after={},{}
            for i=1,#row.phases do after[i]=lip("Rest"..i) end
            for i,n in ipairs(release.phases) do
                stages[i]={phase=n,cracked=lip("Crack"..n),rest=after[n],
                    texture=lip("Motion"),after=after}
            end
            row.fracture={x=0,y=0,stages=stages,seconds=release.seconds,fadeSeconds=release.fadeSeconds,
                flipbook={columns=release.book[1],rows=release.book[2],frames=release.book[3],
                    offsetX=box[1],offsetY=box[2],width=box[3],height=box[4]},
                rebuild={lip("Repair1"),lip("Repair2"),lip("Repair3")}}
        end
        rows[#rows+1]=row
    end
end

palette.snowCovers=covers

function palette.winterLayers(media,data,order,group)
    local layers,foot={},{}
    local function path(name) return media .. name .. ".tga" end
    for _,id in ipairs(order or data.drawOrder) do
        local layer
        if id=="S02" or id=="HeaderS02" then
            covers(layers,id,media,data)
        elseif id=="I05" then
            layer=palette.icePlate(path,data.plate)
        elseif id=="I03Tip/I04" then
            layer=palette.winterTip(data.socket)
        elseif not data.layers[id] and palette.particles[id] then
            layer=palette.emitter(id)
        else
            layer=palette.winterLayer(media,id,data.layers[id],nil,group)
        end
        if layer then
            layers[#layers+1]=layer
            if data.foot and data.foot[id] then foot[layer.class]="hide" end
        end
    end
    return layers,foot
end
