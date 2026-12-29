local events={}
EventRegistry={RegisterCallback=function(_,name,listener) events[name]=listener end}
local C,A,_,fixture=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
local driver=A.profileRenderer
local bar=MultiBarBottomLeft
local function configure(b,horizontal,count,lines,cols,rows,padding,scale)
    b.visible,b.isHorizontal,b.numButtonsShowable,b.numRows,b.buttonPadding=true,horizontal,count,lines,padding
    b.w,b.h=(cols*45+(cols-1)*padding)*scale,(rows*45+(rows-1)*padding)*scale
end
local function update()
    C.event("EDIT_MODE_LAYOUTS_UPDATED")
    C.run(.4,60)
end
-- Bar 2 in the reported layout. Width/height alone would select the wrong family.
configure(bar,true,12,4,3,4,2,1)
update()
assert(driver:boundLayout("actionbar2")=="Blizzard-ActionBar-Horizontal-3x4-P2")
local panel=assert(C.actionPanels().actionbar2)
assert(panel.parent==UIParent and panel.anchor==bar and not panel.mouse and not panel.wheel)
assert(panel.textures[1].w==139 and panel.textures[1].h==18)
local uv=assert(panel.textures[1].uv,"preserve the scale of the frost by taking a window from the strip")
assert(math.abs(uv[2]-uv[1]-139/562)<.001 and uv[3]==0 and uv[4]==1)
configure(bar,true,12,1,12,1,2,1)
update()
assert(panel.textures[1].uv[1]==0 and panel.textures[1].uv[2]==1,"reset UVs on pooled textures")
configure(bar,true,9,3,3,3,2,1)
update()
assert(driver:boundLayout("actionbar2")=="Blizzard-ActionBar-Horizontal-3x3-P2")
bar.isHorizontal=false
update()
assert(driver:boundLayout("actionbar2")=="Blizzard-ActionBar-Vertical-3x3-P2")
assert(C.actionPanels().actionbar2==panel and panel.textures[2].h==139)

-- A real orientation change can leave all outer dimensions unchanged.
-- Do not read the bar during Edit Mode. Exit itself must be enough to rebind.
local read,rect=0,bar.GetRect
function bar:GetRect() read=read+1; return rect(self) end
events["EditMode.Enter"]()
bar.isHorizontal=true
for i=1,10 do bar.hooks.OnSizeChanged(bar) end
update()
assert(read==0 and not driver:isBound("actionbar2"))
events["EditMode.Exit"]()
C.run(.4,60)
assert(read==1 and driver:boundLayout("actionbar2")=="Blizzard-ActionBar-Horizontal-3x3-P2")
bar.GetRect=rect
fixture.layout({count=10,rows=3,padding=7,iconScale=1.3,horizontal=false})
fixture.bar.hideBarArt,fixture.bar.BorderArt.visible=true,false
assert(select(6,A.resolveWeatherProfile("actionbar"))=="Blizzard-ActionBar-Vertical-3x4-P7-N10")
fixture.bar.hideBarArt,fixture.bar.BorderArt.visible=false,true
assert(select(6,A.resolveWeatherProfile("actionbar"))=="UI-HUD-ActionBar-Frame-Vertical-3x4-P7-N10")

-- One missing cell on the top right. The exposed edges step down/in by one slot.
local function partial(horizontal)
    configure(bar,horizontal,11,4,horizontal and 3 or 4,horizontal and 4 or 3,2,1)
    local host,anchor,p,w,h,id=A.resolveWeatherProfile("actionbar2")
    assert(id:match("%-N11$"))
    local view=A.newProfilePlayback()
    assert(view:bind(host,anchor,p,w,h))
    for seed=1,16 do
        view:setClass("snow",1,0,false,false,false,.1,false,nil,{coverSeed=seed})
        local drawn={}
        for _,r in ipairs(view.classes.snow) do
            if r.shown then drawn[#drawn+1]=r.texture end
        end
        if horizontal then
            assert(#drawn==2 and drawn[1].w==92 and drawn[1].x==0)
            assert(drawn[2].x==94 and drawn[2].w==45 and drawn[2].y==drawn[1].y-47)
            assert(drawn[1].path==drawn[2].path,"both parts must use the same motif")
            assert(drawn[1].uv[2]<drawn[2].uv[1],"stepped edges sample different parts of the source")
        else
            assert(#drawn==4 and drawn[2].h==139 and drawn[3].h==92)
            assert(drawn[4].x==-47 and drawn[4].y==-94 and drawn[4].h==45)
            assert(drawn[3].uv[4]<drawn[4].uv[3])
        end
    end
    view:setClass("snow",0,1,true)
    for _,r in ipairs(view.classes.snow) do assert(not r.shown) end
end

-- An explicit replacement for a complete grid must win over the template.
configure(bar,true,12,4,3,4,2,1)
local id="Blizzard-ActionBar-Horizontal-3x4-P2"
local fitted=select(3,A.resolveWeatherProfile("actionbar2"))
local custom={width=139,height=186,layers=fitted.layers}
A.registerWeatherProfile("actionbar2",id,custom)
assert(select(3,A.resolveWeatherProfile("actionbar2"))==custom)
update()
assert(driver:boundLayout("actionbar2")==id and panel.parent==UIParent and panel.anchor==bar,
    "authored overrides must stay outside the protected bar hierarchy")
A.registerWeatherProfile("actionbar2",id,nil)
assert(select(3,A.resolveWeatherProfile("actionbar2"))==fitted)
partial(true)
partial(false)

-- Expected stride and occupied lanes, independent of the production calculation.
local grids={
    [6]={{6,1},{3,2},{2,3},{2,3}},
    [7]={{7,1},{4,2},{3,3},{2,4}},
    [8]={{8,1},{4,2},{3,3},{2,4}},
    [9]={{9,1},{5,2},{3,3},{3,3}},
    [10]={{10,1},{5,2},{4,3},{3,4}},
    [11]={{11,1},{6,2},{4,3},{3,4}},
    [12]={{12,1},{6,2},{4,3},{3,4}},
}
local checked=0
for key,name in pairs(A.actionBarNames) do
    local b=_G[name]
    for count,choices in pairs(grids) do
        for lines,pair in ipairs(choices) do
            for _,horizontal in ipairs({true,false}) do
                local cols,rows=pair[1],pair[2]
                if not horizontal then cols,rows=rows,cols end
                for padding=2,10 do
                    local last
                    for percent=50,200,10 do
                        local scale=percent/100
                        local framed=key=="actionbar"
                        if framed then
                            fixture.layout({horizontal=horizontal,rows=lines,count=count,padding=padding,iconScale=scale})
                        else configure(b,horizontal,count,lines,cols,rows,padding,scale) end
                        local host,anchor,p,w,h,id=A.resolveWeatherProfile(key)
                        assert(host==b and anchor==(framed and b.BorderArt or b),
                            table.concat({key,count,lines,cols,rows,padding,percent},"/"))
                        assert(id:find(horizontal and "Horizontal" or "Vertical"))
                        assert(p.width==cols*45+(cols-1)*padding+(framed and 10 or 0))
                        assert(p.height==rows*45+(rows-1)*padding+(framed and 11 or 0))
                        assert(math.abs(p.width*scale-w)<.01 and math.abs(p.height*scale-h)<.01)
                        assert(not last or last==p,"icon scale should reuse the same prepared profile")
                        last=p
                        checked=checked+1
                    end
                end
            end
        end
    end
end
assert(checked==8*8064)
print("Verified "..checked.." native bar, orientation, icon, lane, padding and size combinations.")
