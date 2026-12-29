local addonName,palette=...
local media="Interface\\AddOns\\"..addonName.."\\Media\\"
local vertical=media.."ActionBarVertical\\"
local ring=media.."Minimap\\StandardRing\\"
local buttons=palette.buttonWeather

-- Share the native animation books and material phases with the keyboard
-- bars. Each contact gets a new box, never mutate another profile's rows.
local function place(rows,source,x,y,w,h,point,tier)
    local row={}
    for k,v in pairs(source) do row[k]=v end
    row.point,row.relativePoint=point or "CENTER","CENTER"
    row.x,row.y,row.width,row.height=x,y,w,h
    row.minEffect=tier or source.minEffect
    rows[#rows+1]=row
    return row
end

local function cross(x,dx,dy)
    return {{x=x-dx,y=0},{x=x,y=dy},{x=x+dx,y=0},{x=x,y=-dy}}
end

local sandHead=palette.sandLayers("Head",true)[1]
local shower=palette.addRain({},"Head")
-- The water books are authored around each button centre, in focus units.
-- Film and travel share one transform, including the free fall below the rim.
local squareWater=palette.addRain({},"PadSquare")
local roundWater=palette.addRain({},"PadRound")
-- The upper button drains into the narrow gap above its neighbour.
-- These short takes keep both icons clear even at compact size.
local upper={
    [squareWater]=palette.addRain({},"PadSquareUpper")[1],
    [roundWater]=palette.addRain({},"PadRoundUpper")[1],
}
local function water(rows,book,i,c,k)
    for _,source in ipairs(book) do
        local row=i==2 and source.class=="runoff" and upper[book] or source
        local layer=place(rows,row,c.x+row.x*k,c.y+row.y*k,row.width*k,row.height*k,"TOPLEFT")
        if row.class=="rainfilm" and i>=3 then layer.crop={1,0,0,1} end
    end
end

local function squareSlot(p,i,c)
    local size,rows=p.size,p.layers
    local x,y=c.x,c.y+size/2
    local span=size-2
    local head=i==2 and "Bar5Head" or "Bar4Head"
    water(rows,squareWater,i,c,size/40)
    local frost=palette.winterLayer(vertical,head.."I01",{class="ice",stages=4})
    place(rows,frost,x,y-1,span,span/4,"BOTTOM")
    -- Only 2 or 6 UI units separate up and down. Seat the lower deposit
    -- inside the border and reserve a full snow cap for the open ledges.
    local gap=2*p.contacts[2].y-size
    local inset=i==4 and 2 or 1
    local height=i==4 and gap+inset-1 or span/4
    local dune=place(rows,sandHead,x,y-inset,span,i==4 and math.min(span/2,height*3) or span/2,"BOTTOM")
    if i==1 or i==4 then dune.crop={1,0,0,1} end
    local snow=palette.winterLayer(vertical,head.."S02",{class="snow",stages=9,thaw=head.."R05"})
    local cap=place(rows,snow,x,y-inset,span,height,"BOTTOM")
    if i==1 then cap.crop={1,0,0,1} end
    place(p.immersive,buttons.tiles[i==4 and 2 or i],x,c.y,size,size)
    if i~=4 then
        for _,row in ipairs(shower) do
            if row.class=="rain" or row.class=="storm" then
                place(rows,row,x,y,size,row.height*size/row.width,"BOTTOM")
            end
        end
    end
    place(rows,buttons.drops,x,c.y,size,size,"CENTER",2)
end

-- The portrait caps follow a circular rim. Measure from their painted
-- radius rather than shrinking the padded square to the button diameter.
local portrait=palette.portraitArc
local circleRain=palette.addRain({},"Tracking")
local innerRing
for _,row in ipairs(palette.interior("minimap")) do
    if row.class=="snow" then innerRing=row end
end
local ringDiameter=207.6
local function roundSlot(p,i,c)
    local diameter,rows=p.diameter,p.layers
    water(rows,roundWater,i,c,diameter/38)
    local scale=diameter/23
    for _,row in ipairs(circleRain) do
        if i~=4 and (row.class=="rain" or row.class=="storm") then
            place(rows,row,c.x+(row.x-11.5)*scale,c.y+(row.y+11.5)*scale,
                row.width*scale,row.height*scale,"TOPLEFT")
        end
    end
    -- The minimap's circular contact has radius 103.8 around (126.5,126.5).
    -- Keep falling drops out of the narrow gap between up and down.
    local k=diameter/ringDiameter
    for _,id in ipairs({"I01","R04"}) do
        if id=="I01" or i~=2 then
            local row=palette.winterLayer(ring,id,palette.minimapWinter.layers[id],nil,"Minimap.StandardRing")
            place(rows,row,c.x+(row.x-126.5)*k,c.y+(row.y+126.5)*k,
                row.width*k,row.height*k,"TOPLEFT",id=="R04" and 2 or 1)
        end
    end
    local arc=diameter/(2*portrait.radius)
    for _,row in ipairs(portrait.arc) do
        if row.class=="ice" or row.class=="sand" or row.class=="snow" then
            local cap=place(rows,row,c.x,c.y,row.width*arc,row.height*arc)
            if i==3 or i==4 then cap.crop={1,0,0,1} end
        end
    end
    place(p.immersive,innerRing,c.x,c.y,innerRing.width*k,innerRing.height*k)
end

-- One continuous weather field per group. Rain impacts stay on the
-- individual contacts so there are no splashes between the buttons.
local function atmosphere(p)
    local rows=p.layers
    local left=p.contacts[1].x-p.size/2
    local right=p.circles[3].x+p.diameter/2
    local width,mid=right-left,(left+right)/2
    local top=p.contacts[2].y+p.size/2
    local scale=width/269
    local function air(row,base)
        place(rows,row,mid,base,width,row.height*scale,"BOTTOM")
    end
    for _,row in ipairs(palette.trackerRails.layers) do
        if row.class=="snowfall" or row.class=="icewind" or row.class=="snowdrift" then air(row,top-4)
        elseif row.class=="wind" or row.class=="lightning" then air(row,top-row.height*scale*.65) end
    end
    air(palette.addFog({},"Tracker"),top-9)
    -- Only D01 moves here. The dry/wet dunes belong to individual buttons.
    air(palette.sandLayers("GridB")[2],top-6)
    local slide=palette.emitter("S04Rail")
    place(rows,slide,left,p.size/2-slide.height*scale/4,slide.width*scale/2,slide.height*scale/2)
    local fall=palette.emitter("RingRight")
    local k=p.diameter/ringDiameter
    place(rows,fall,p.circles[3].x+(fall.x-126.5)*k,(fall.y+126.5)*k,fall.width*k,fall.height*k,"TOPLEFT")
end

local function gamepad(size,w,h,squares,circles)
    -- A shared centre and canvas let the renderer swap prepared panels
    -- in combat. Slot offsets remain in native UI units in both states.
    local p={layoutID="Blizzard-Gamepad-DPad-"..size,width=266,height=86,buttonFaces=true,barWidth=w,barHeight=h,
        contacts=squares,circles=circles,size=size,diameter=size-2,layers={},immersive={}}
    for i,c in ipairs(squares) do squareSlot(p,i,c) end
    for i,c in ipairs(circles) do roundSlot(p,i,c) end
    atmosphere(p)
    return p
end
local compact=gamepad(32,208,68,cross(-58,34,17),cross(55,30,18))
local focused=gamepad(40,266,86,cross(-75,44,23),cross(70,38,23))
for _,name in ipairs({"top","left","right","bottom","stance"}) do
    palette.RegisterProfile("gamepad"..name,compact.layoutID,compact)
    palette.RegisterProfile("gamepad"..name,focused.layoutID,focused)
end
