-- Forever's MainActionBar is a ResizeLayoutFrame. Button containers and the
-- border texture use the Edit Mode icon scale independently of the bar frame.
return function(C)
    local bar=C.native(UIParent,"Frame",0,0,1,1)
    MainActionBar=bar
    bar.buttonTemplate="MainBarActionBarButtonTemplate"
    bar.isNormalBar=true
    bar.numButtons=12
    bar.actionButtons={}
    bar.shownButtonContainers={}
    bar.BorderArt=C.native(bar,"Texture",0,0,1,1,"UI-HUD-ActionBar-Frame")
    bar.Selection=C.native(bar,"Frame",0,0,1,1)
    bar.Selection.visible=false
    bar.EndCaps=C.native(bar,"Frame",0,0,1,1)
    for _,side in ipairs({"Left","Right"}) do
        local cap=C.native(bar.EndCaps,"Frame",0,0,1,1)
        bar.EndCaps[side.."EndCap"]=cap
        cap.Texture=C.native(cap,"Texture",0,0,1,1,"ui-hud-actionbar-gryphon-"..side:lower())
    end
    local page=C.native(bar,"Frame",0,0,1,1)
    bar.ActionBarPageNumber=page
    page.Text=C.native(page,"FontString",0,0,1,1)
    page.UpButton=C.native(page,"Button",0,0,1,1)
    page.DownButton=C.native(page,"Button",0,0,1,1)

    for i=1,bar.numButtons do
        local container=C.native(bar,"Frame",0,0,45,45)
        local b=C.native(container,"Button",0,0,45,45)
        b.objectType="CheckButton"
        b.container,b.bar,b.index=container,bar,i
        _G["ActionButton"..i]=b
        bar.actionButtons[i]=b
        b.icon=C.native(b,"Texture",0,0,45,45)
        b.SlotArt=C.native(b,"Texture",0,0,45,45,"ui-hud-actionbar-iconframe-slot")
        b.NormalTexture=C.native(b,"Texture",0,0,46,45,"UI-HUD-ActionBar-IconFrame")
        b.Name=C.native(b,"FontString",0,0,36,10)
        b.TextOverlayContainer=C.native(b,"Frame",0,0,45,45)
        b.HotKey=C.native(b.TextOverlayContainer,"FontString",0,0,32,10)
        b.Count=C.native(b.TextOverlayContainer,"FontString",0,0,12,10)
        b.TextOverlayContainer.HotKey,b.TextOverlayContainer.Count=b.HotKey,b.Count
        b.cooldown=C.native(b,"Frame",0,0,39,39)
        b.cooldown.objectType="Cooldown"
        b.SpellActivationAlert=C.native(b,"Frame",0,0,63,63)
        b.SpellActivationAlert.visible=false
    end

    local config={x=500,y=100,scale=1,iconScale=1,rows=1,count=12,
        horizontal=true,padding=2,size=45,endcaps=true,paging=true}
    local f={bar=bar,buttons=bar.actionButtons,config=config}
    -- Coordinates and distances passed to place() are in UIParent units.
    -- GetRect/GetCenter on a native region report units at its own scale.
    local function place(obj,x,y,w,h,scale)
        obj.scale=UIParent:GetEffectiveScale()*scale
        obj.x,obj.y,obj.w,obj.h=x/scale,y/scale,w/scale,h/scale
    end
    function f.layout(settings)
        for k,v in pairs(settings or {}) do config[k]=v end
        local c=config
        local stride=math.ceil(c.count/c.rows)
        local lanes=math.ceil(c.count/stride)
        local cols,rows=stride,lanes
        if not c.horizontal then cols,rows=lanes,stride end
        local s=c.scale*c.iconScale
        local capScale=c.scale*math.min(1,c.iconScale)
        local size=c.size*s
        local step=(c.size+c.padding)*s
        local w,h=size+(cols-1)*step,size+(rows-1)*step
        local left,right,bottom,top=c.x-w/2,c.x+w/2,c.y-h/2,c.y+h/2
        place(bar,c.x,c.y,w,h,c.scale)
        place(bar.BorderArt,c.x-s,c.y+s*.5,w+10*s,h+11*s,s)
        place(bar.Selection,c.x,c.y,w,h,c.scale)
        place(bar.EndCaps,c.x,c.y,w,h,capScale)
        bar.EndCaps.visible=c.endcaps
        -- Camelot's independently movable left cap is anchored to the bar.
        -- Its right cap belongs at the far end of the micro menu and bag slots.
        local capWidth,capHeight=154*capScale,95*capScale
        local leftCapX=left+(30-77)*capScale
        local bagsRight=c.bagsRight or (right+240*c.scale)
        local rightCapX=bagsRight+(77-30)*capScale
        for i,key in ipairs({"LeftEndCap","RightEndCap"}) do
            local cap=bar.EndCaps[key]
            local capX=i==1 and leftCapX or rightCapX
            place(cap,capX,c.y+5*capScale,capWidth,capHeight,capScale)
            place(cap.Texture,capX,c.y+5*capScale,capWidth,capHeight,capScale)
        end
        local pageX=left-(4+9)*capScale
        local pageY=bottom+(9+17)*capScale
        page.visible=c.paging
        place(page,pageX,pageY,18*capScale,34*capScale,capScale)
        place(page.Text,pageX-capScale,pageY,17*capScale,10*capScale,capScale)
        place(page.UpButton,pageX,pageY+10*capScale,17*capScale,14*capScale,capScale)
        place(page.DownButton,pageX,pageY-10*capScale,17*capScale,14*capScale,capScale)
        bar.numRows,bar.isHorizontal,bar.buttonPadding=c.rows,c.horizontal,c.padding
        bar.numButtonsShowable=c.count
        bar.shownButtonContainers={}
        for i,b in ipairs(bar.actionButtons) do
            local shown=i<=c.count
            b.visible,b.container.visible=shown,shown
            if shown then
                local along,lane=(i-1)%stride,math.floor((i-1)/stride)
                local x,y=left+size*.5+along*step,bottom+size*.5+lane*step
                if not c.horizontal then x,y=left+size*.5+lane*step,top-size*.5-along*step end
                place(b.container,x,y,size,size,s)
                place(b,x,y,size,size,s)
                place(b.icon,x,y,size,size,s)
                place(b.SlotArt,x,y,size,size,s)
                place(b.NormalTexture,x+.5*s,y,size+s,size,s)
                place(b.TextOverlayContainer,x,y,size,size,s)
                place(b.HotKey,x+size*.5-20*s,y+size*.5-10*s,32*s,10*s,s)
                place(b.Count,x+size*.5-11*s,y-size*.5+10*s,12*s,10*s,s)
                place(b.Name,x,y-size*.5+7*s,36*s,10*s,s)
                place(b.cooldown,x,y,size-6*s,size-6*s,s)
                place(b.SpellActivationAlert,x,y,size*1.4,size*1.4,s)
                bar.shownButtonContainers[#bar.shownButtonContainers+1]=b.container
            end
        end
        return f
    end
    -- Direct component tests can draw this measured contour without registering
    -- it with the live weather router. Rebind explicitly after a fixture move.
    function f.contour(A,edge)
        edge=edge or A.newOverhang("actionbar")
        edge:bind(assert(A.resolveEdges("actionbar")))
        assert(edge.active)
        return edge
    end
    function f.contours(A)
        return {tracker=A.runtime.edges.tracker,target=A.runtime.edges.target,actionbar=f.contour(A)}
    end
    return f.layout()
end
