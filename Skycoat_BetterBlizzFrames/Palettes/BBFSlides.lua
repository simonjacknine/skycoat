local addon,palette=...
palette.onPalettes(function()
    -- Fit the existing left/right particle books once when the skin changes.
    -- Native FlipBooks drive their own UVs, so both facings need their own art.
    local media=palette.sharedMedia.."ActionBar\\"
    local grid=palette.gridFlanks
    local function ledge(side)
        return palette.winterLayer(media,"Grid"..side.."S04Slide",
            {class="snowslide",minEffect=2,loop=grid.loop},nil,"ActionBar")
    end
    local left,right=ledge("Left"),ledge("Right")
    local arcLeft,arcRight=palette.emitter("RingLeft"),palette.emitter("RingRight")
    palette.configureRows({left,right,arcLeft,arcRight})

    local function add(profile,source,x,y,w,h,contours)
        local row={}
        for k,v in pairs(source) do row[k]=v end
        row.x,row.y,row.width,row.height=x,-y,w,h
        row.onlyContours=contours
        profile.layers[#profile.layers+1]=row
    end

    -- GridS04 starts 16% of the strip depth from the contact and 6.6 units
    -- down a 53-unit strip. Place that first clump on the outer snow cap.
    local function rail(profile,isLeft,g)
        -- The Classic rail has a rounded corner, with its first painted snow
        -- 1.5 units in and below the outer contact of the straight ledge.
        local inset=g.classic and 1.5 or .5
        local x=isLeft and g.left+inset or g.right-inset
        local top=g.top+(g.classic and 1.5 or 0)
        local w,h=6,math.min(64,g.bottom-top+14)
        add(profile,isLeft and left or right,x-(isLeft and .84 or .16)*w,top-6.6*h/53,w,h)
    end

    -- The two ring tracks start at (65,42) and (187,42) in the minimap master.
    -- Map their first clump and release point independently to the measured
    -- shoulder and outside edge. Coordinates below are UI units, positive Y down.
    local function arc(profile,isLeft,x,y,dx,dy,contours)
        local sx,sy=dx/(isLeft and 42 or 43),dy/(isLeft and 84 or 79)
        add(profile,isLeft and arcLeft or arcRight,x-(isLeft and 68 or 11)*sx,y-18*sy,80*sx,164*sy,contours)
    end

    -- Classic bakes its ornament into a single 232-unit image. A change of
    -- classification in combat selects a prebound track on this same canvas.
    local classic={
        {176,15,17,31,{classic=true}},
        {202,16.5,13.5,23,{rare=true}},
        {211,22.5,21.5,35,{elite=true,rareElite=true}},
    }
    -- The native V02 bank has a detachable outer corner. Only its 32px
    -- contact patch belongs on a custom rim. The free flight keeps its
    -- original grid, with the player facing mirrored within each cell.
    local function release(key)
        local path="Interface\\AddOns\\"..addon.."\\Media\\"
        local player=key=="player"
        local rows={}
        palette.snowCovers(rows,"S02",path.."BBFRelease\\"..key.."\\",{
            release=palette.release,
            motifs={{id="V02",offset={player and 0 or -40.5,11.8125,54,108}}},
            layers={S02={class="snow",x=player and -6.175 or -7.325,y=9.3,
                width=13.5,height=13.5,thaw="R05",stages=9}},
        })
        if not player then
            for _,stage in ipairs(rows[1].fracture.stages) do
                stage.texture=palette.sharedMedia.."Target\\PortraitOnC60\\S04V02Motion.tga"
            end
        end
        palette.configureRows(rows)
        return rows[1]
    end
    palette.unitShapes.release={player=release("player"),target=release("target")}

    local function dragon(profile,player,spec)
        local wing=spec.dragon=="winged" or spec.dragon=="silverWinged"
        local width,height=profile.width*spec.dragonW,profile.height*spec.dragonH
        local sx,sy=width/(wing and 110 or 100),height/(wing and 90 or 100)
        local x=(wing and 92 or 84)*sx
        arc(profile,player,profile.width*spec.dragonX+(player and width-x or x),
            profile.height*spec.dragonY+(wing and 25.5 or 21.5)*sy,
            (wing and 15.5 or 12.5)*sx,(wing and 27.5 or 21)*sy,spec.only)
    end

    function palette.unitShapes.addSlides(profile,key,spec,g)
        local player=key=="player"
        local rim=g.rim
        if not rim or not player then rail(profile,true,g) end
        if not rim or player then rail(profile,false,g) end
        if g.classic then
            for _,path in ipairs(classic) do
                arc(profile,player,player and 232-path[1] or path[1],path[2],path[3],path[4],path[5])
            end
        elseif g.dragons then
            for _,placement in ipairs(g.dragons) do dragon(profile,player,placement) end
        elseif rim then
            local r=rim.radius
            -- A plain portrait has its level badge closer to the ring than
            -- Classic. Leave the rim on the upper shoulder and fade above it.
            arc(profile,player,rim.x+(player and -.52 or .52)*r,rim.y-.9*r,.56*r,.62*r)
        end
    end
end)
