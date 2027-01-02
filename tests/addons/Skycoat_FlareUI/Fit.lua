-- Only positions and dimensions vary. Leave immutable phase and motion data
-- shared with the adapter's private palette snapshot.
local _,A=...
function A.place(layer,x,y,sx,sy)
    local row={}
    for k,v in pairs(layer) do row[k]=v end
    row.x,row.y=x,y
    row.width,row.height=layer.width*sx,layer.height*sy
    return row
end

-- A single-density book leaves byAmount absent. An explicit false
-- makes the renderer reject the entire layer, even on a valid atlas.
function A.wetBook(class,columns,rows,seconds)
    if not columns then return end
    local loop={columns=columns,rows=rows,frames=columns*rows,seconds=seconds}
    if class=="rain" then loop.byAmount=true end
    return loop
end

-- The two painted contact lines are at (12,7) and (12,34.25) on the
-- 300 x 40 native quest header. Keep the two lines independent of its text.
function A.rails(bank,w,h,left,top,right,bottom,depth,footLeft,footRight)
    local profile={width=w,height=h,layers={},immersive={}}
    local topScale,sy=(right-left)/269,(bottom-top)/27.25
    local footScale=footLeft and (footRight-footLeft)/269 or topScale
    local function fit(layer,interior)
        local lower=layer.y < -20
        local y=lower and bottom or top
        local origin=lower and footLeft or left
        local sx=lower and footScale or topScale
        local factor=interior and sy or depth
        local row=A.place(layer,origin+(layer.x-12)*sx,
            (layer.y+(lower and 34.25 or 7))*factor-y,sx,factor)
        local out=interior and profile.immersive or profile.layers
        out[#out+1]=row
    end
    for _,layer in ipairs(bank.layers) do fit(layer,false) end
    for _,layer in ipairs(bank.immersive) do fit(layer,true) end
    return profile
end

-- A child reports its own UI units. Convert both origin and extent before
-- fitting a contact to the root, including independently scaled portraits.
function A.localBox(region,root)
    local b=A.bounds(region,root.hiddenRoot)
    if not b then return end
    local k=b.scale/root.scale
    return {x=b.x*k-root.x,y=root.top-b.top*k,w=b.width*k,h=b.height*k}
end

-- Keep only the current fit. Moving a window or repeating a notification
-- must not create another timeline or restart the current animation.
function A.memo(build)
    local last,profile
    return function(...)
        local id=table.concat({...},"/")
        if id~=last then
            profile=build(...)
            last=id
        end
        return profile
    end
end

function A.addTip(profile,tools,x,y)
    -- The same I03Tip/I04 socket is used on the native map and units.
    for _,row in ipairs(tools.minimap.layers) do
        if row.class=="icicle" then
            table.insert(profile.layers,A.place(row,x-row.width/2,2-y,1,1))
            break
        end
    end
end

function A.slides(tools)
    local slides={}
    for i,side in ipairs({"Left","Right"}) do
        slides[i]=tools.winterLayer(tools.sharedMedia.."ActionBar\\","Grid"..side.."S04Slide",
            {class="snowslide",width=6,height=53,minEffect=2,loop=tools.gridFlanks.loop},nil,"ActionBar")
    end
    tools.configureRows(slides)
    return slides
end

function A.slide(profile,slides,side,x,y,depth,maxScale)
    -- The clump starts at 84% (left) or 16% (right), 6.6 units from the top.
    local sy=math.min(maxScale or 1.25,(depth+14)/53)
    table.insert(profile.layers,A.place(slides[side],x-(side==1 and 5 or 1),6.6*sy-y,1,sy))
end

-- A thin frame only catches material shed by its upper corner. Keep the
-- native clump and grain trajectories local even on a very tall frame.
function A.cornerRelease(profile,class,tools,slides,side,x,y,depth)
    if class=="snowslide" then
        A.slide(profile,slides,side,x,y,depth,1)
    elseif class=="sandstorm" then
        local grains=tools.shortFlank
        local left=side==1 and x-grains.width or x
        table.insert(profile.layers,A.place(grains,left,-y,1,math.min(1,depth/grains.height)))
    end
end

-- Native I05 contacts measured from each source canvas. Keep the
-- fragment and its resting plate together, including on shallow frames.
function A.plate(profile,tools,x,y,h,right)
    local layer=tools.unitPlate(right)
    local depth=math.min(1,h/39)
    layer.x=x+layer.x-(right and 195.5 or 2.7)
    layer.y=(layer.y+(right and 11.5 or 8.4))*depth-y
    layer.height=layer.height*depth
    layer.fracture.flipbook.height=layer.height
    table.insert(profile.layers,layer)
end
