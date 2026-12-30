-- Exercise shipped palettes, renderer and event dispatch. Sample the physical mask
-- at a UI position, independently of the layout's slot and band assignment.
local C,A,groups,fixture=dofile("tests/fixtures/action_winter_fixture.lua")(1729,false,false,function()
    SkycoatDB.effekt=3
    MainStatusTrackingBarContainer.visible=false
end)
local bar=fixture.bar
local function layout(horizontal,count,lines,padding,scale,framed)
    fixture.layout({horizontal=horizontal,count=count,rows=lines,padding=padding,iconScale=scale})
    bar.hideBarArt,bar.BorderArt.visible=not framed,framed
    C.event("EDIT_MODE_LAYOUTS_UPDATED")
    C.run(.5,60)
    return assert(C.actionPanels().actionbar)
end
local function change(bits)
    for i,button in ipairs(fixture.buttons) do
        button.visible=math.floor(bits/2^(i-1))%2==1
    end
    C.event("ACTIONBAR_SLOT_CHANGED",6)
    C.advance(1/60)
end
local function sample(t,x,y)
    if not t.shown then return false end
    if #t.masks==0 then return true end
    assert(#t.masks==1)
    local m=t.masks[1]
    assert(not m.uv,"native masks can ignore SetTexCoord")
    local u,v=(x-m.x)/m.w,(y+m.y)/m.h
    if m.path=="ActionSnowEnds" or m.path=="ActionWetEnds" then return u>0 and u<1 end
    if m.path=="ActionSlotsVertical" then u,v=v,u end
    local col=math.floor(u*256)
    local bitmap=math.floor(v*256)*16+math.floor(col/16)
    local bit=math.max(0,math.min(11,col%16-2))
    return math.floor(bitmap/2^bit)%2==1
end
local function airborne(t)
    return t.path:match("^Gusts/") or t.path:match("^IceWind/") or t.path:match("^Rain/.*W01")
        or t.point=="BOTTOMLEFT" and (t.path:find("S01",1,true) or t.path:match("^Sand/.*D01"))
end
local function empty(panel)
    for _,t in ipairs(panel.textures) do
        assert(not t.shown or airborne(t),"remaining deposit on empty bare bar: "..tostring(t.path))
    end
end
local function unmasked(panel,short,stepped)
    for _,t in ipairs(panel.textures) do
        if #t.masks>0 then
            local path=t.masks[1].path
            local top=t.point=="BOTTOMLEFT" and (short and path=="ActionSnowEnds" or path=="ActionWetEnds")
            local flank=stepped and path=="ActionSlotsVertical" and t.point=="TOPLEFT"
            assert(#t.masks==1 and (top or flank),"mask escaped its layout")
        end
    end
end
local function occupied(i) return i~=1 and i~=6 and i~=12 end
local partial=4095-1-32-2048
local checks=0
for _,horizontal in ipairs({true,false}) do
    for _,tier in ipairs({"subtle","balanced","immersive"}) do
        C.command("effect "..tier)
        local panel=layout(horizontal,12,1,2,1,false)
        local regions,masks=#panel.textures,#panel.masks
        for _,kind in ipairs({"snow","rain","sandstorm"}) do
            for _,intensity in ipairs({"light","moderate","heavy"}) do
                C.command("test night "..kind.." "..intensity)
                C.run(22,20)
                unmasked(panel)
                local playing={}
                for _,g in ipairs(groups) do
                    local t=g.texture
                    if t and t.owner==panel and g.playing and g.looping=="REPEAT" then playing[g]=g.starts end
                end
                C.combat=true
                change(partial)
                local masked,visible=0,0
                for _,t in ipairs(panel.textures) do
                    if t.shown then
                        visible=visible+1
                        if airborne(t) then
                            assert(#t.masks==0,"airborne weather must cross empty sockets")
                        elseif horizontal and t.masks[1] and (t.masks[1].path=="ActionSnowEnds" or t.masks[1].path=="ActionWetEnds") then
                            masked=masked+1
                            local m=t.masks[1]
                            assert(m.x==47 and m.w==186 or m.x==282 and m.w==233,
                                "one rounded bank per run, including internal padding")
                        elseif horizontal and t.w>500 or t.h>500 then
                            masked=masked+1
                            for i=1,12 do
                                for _,offset in ipairs({1,22.5,44}) do
                                    local p=(i-1)*47+offset
                                    assert(sample(t,horizontal and p or 20,horizontal and 0 or p)==occupied(i),t.path.." at slot "..i)
                                end
                            end
                        elseif not horizontal and t.point=="BOTTOMLEFT" then
                            local inset=(t.path:match("GridR03") or t.path:match("GridR04")) and 1.5 or 0
                            assert(t.y+inset==-47 or t.y+inset==-282,"unexpected exposed head "..t.path)
                        end
                    end
                end
                assert(visible>0 and (masked>0 or not horizontal and kind=="sandstorm"))
                for g,starts in pairs(playing) do
                    assert(g.starts==starts,"slot change restarted a live animation")
                end
                change(0)
                C.run(.2,60)
                empty(panel)
                if kind=="snow" and intensity=="heavy" then
                    assert(A.profileRenderer:visibleRegionCount("actionbar")>0,"empty row lost airborne flakes")
                end
                change(4095)
                assert(A.profileRenderer:visibleRegionCount("actionbar")>0)
                unmasked(panel)
                C.combat=false
                C.event("PLAYER_REGEN_ENABLED")
                C.run(.3,60)
                assert(#panel.textures==regions and #panel.masks==masks,"slot change allocated regions")
                checks=checks+1
            end
        end
    end
end

-- Vertical 3 by 4, once with a solid upper edge and once with six isolated
-- buttons. No horizontal stretching, clipped gusts or extra side seams.
local block=layout(false,12,3,2,1,false)
local function ledges(asset,path,isolated,width)
    local seen={}
    for _,t in ipairs(block.textures) do
        if t.shown and t.path:find(asset,1,true) and t.point=="BOTTOMLEFT" then
            local m=assert(t.masks[1])
            assert(m.path==path and m.w==(isolated and 45 or 139) and t.w==width,asset)
            if asset=="GridD02" then
                local scale=t.w/((t.uv[2]-t.uv[1])*562)
                assert(math.abs(t.h-33.5*scale)<.00001, "distorted sand on a compact grid")
            end
            local col,row=m.x/47,math.floor(-t.y/47+.5)
            local index=row*3+col
            assert(not seen[index] and col>=0 and col<3 and row>=0 and row<4)
            seen[index]=true
        end
    end
    for i=0,11 do
        local expected=isolated and i%2==0 or i==0
        assert((seen[i] or false)==expected,asset.." at "..i)
    end
end
for _,kind in ipairs({"rain","sandstorm"}) do
    C.command("test night "..kind.." heavy")
    C.run(105,20)
    if kind=="rain" then
        ledges("GridR01","ActionWetEnds",false,562)
        ledges("GridR03","ActionWetEnds",false,139)
    else
        ledges("GridD02","ActionSnowEnds",false,139)
    end
    change(1+4+32+128+256+1024)
    if kind=="rain" then
        ledges("HeadR01","ActionWetEnds",true,51)
        ledges("GridR03","ActionWetEnds",true,45)
        ledges("GridR04","ActionWetEnds",true,562)
    else
        ledges("GridD02","ActionSnowEnds",true,45)
    end
    local sides,gusts=0,0
    for _,t in ipairs(block.textures) do
        if t.shown then
            if kind=="rain" and (t.path:match("/WestR03") or t.path:match("/EastR03"))
                or kind=="sandstorm" and t.path:match("FlankD01") then
                assert(t.masks[1].path=="ActionSlotsVertical")
                sides=sides+1
            elseif kind=="sandstorm" and t.path:match("HeadD01") then
                assert(#t.masks==0 and t.w>=139)
                gusts=gusts+1
            end
        end
    end
    assert(sides==6 and (kind=="rain" or gusts==1))
    change(4095)
end
C.command("test night snow heavy")
C.command("temperature cold")
C.run(105,20)
C.command("simulation 0")
C.command("speed 0")
-- Four columns, three rows, with a completely empty cell above each
-- bottom button. Match the user's layout with both clocks paused.
local islands=layout(true,12,3,2,1,false)
local zigzag=2+8+16+64+512+2048
change(zigzag)
local expected={[2]=true,[4]=true,[5]=true,[7]=true,[10]=true,[12]=true}
local lanes={}
for _,t in ipairs(islands.textures) do
    if t.shown and t.path:match("^ActionBar/GridS02Full") then
        local m=assert(t.masks[1])
        assert(m.path=="ActionSnowEnds" and m.w==45 and t.w==45 and m.x==t.x)
        assert(math.abs(m.y-2*m.h/512-t.y-t.h)<.001 and not m.uv,"mask must follow the ledge")
        local slot=1+t.x/47+4*(2+(t.y+1.5)/47)
        assert(expected[slot],"unexpected snow cap at "..slot)
        expected[slot]=nil
    elseif t.shown and airborne(t) then
        assert(t.x==0 and t.w==186 and #t.masks==0,"wind and flakes must span four columns")
        lanes[t.path]=t
    end
end
assert(not next(expected) and lanes["Rain/GridW01"] and lanes["ActionBar/GridS01"])
for _,bits in ipairs({0,4095,zigzag}) do
    change(bits)
    for path,t in pairs(lanes) do
        assert(t.shown and t.path==path and t.w==186 and #t.masks==0,"air lane changed at "..bits)
    end
end

-- Stepped layouts start with eleven cells. Force one exposed edge to move
-- on each axis, while leaving its neighbour on the original ledge.
for _,horizontal in ipairs({true,false}) do
    local scale,pitch=1.3,52
    local panel=layout(horizontal,11,3,7,scale,false)
    change(2047-1-32-512)
    local exposed,tiles,gusts={},0,0
    for _,t in ipairs(panel.textures) do
        if t.shown and t.path:match("^Rain/.*W01") then
            gusts=gusts+1
            assert(#t.masks==0 and t.x==0 and math.abs(t.w-((horizontal and 3 or 2)*pitch+45)*scale)<.001)
        elseif t.shown and t.path:find("S02Full",1,true) and t.point=="BOTTOMLEFT" then
            local y=math.floor(-t.y/(scale*pitch)+.5)
            for x=0,(horizontal and 3 or 2) do
                local at=(x*pitch+22.5)*scale
                if at>=t.x and at<t.x+t.w and sample(t,at,0) then
                    local key=y*4+x
                    assert(not exposed[key],"duplicated deposit")
                    exposed[key]=true
                end
            end
        elseif t.shown and t.path:find("Buttons/",1,true) and t.w==45*scale and not t.path:find("S01",1,true) then
            local x,y=math.floor(t.x/(pitch*scale)+.5),math.floor(-t.y/(pitch*scale)+.5)
            local i=horizontal and (2-y)*4+x+1 or x*4+y+1
            assert(i<=11 and fixture.buttons[i].visible,"unoccupied tile")
            tiles=tiles+1
        end
    end
    assert(gusts==1,"a short last row cannot split wind into two animations")
    assert(tiles==8,"each remaining socket must keep its snow")
    if horizontal then
        assert(exposed[0] and exposed[9] and exposed[2] and exposed[7])
    else
        assert(exposed[4] and exposed[1] and exposed[2] and exposed[9] and exposed[10])
    end
    local total=0
    for _ in pairs(exposed) do total=total+1 end
    assert(total==(horizontal and 4 or 5),"stacked buttons must not get extra deposits")
    change(0)
    empty(panel)
    change(2047)
    unmasked(panel,true,true)
end

-- Reuse the panel across every configured button count and both scale
-- extremes. Alternate even/odd sockets with both clocks paused.
for count=6,12 do
    for _,horizontal in ipairs({true,false}) do
        for lines=1,4 do
            local panel=layout(horizontal,count,lines,lines==1 and 2 or 10,lines%2==1 and .5 or 2,false)
            for _,bits in ipairs({1365,2730}) do
                change(bits)
                assert(A.profileRenderer:visibleRegionCount("actionbar")>0)
            end
            change(0)
            empty(panel)
            change(2^count-1)
            unmasked(panel,horizontal or lines>1,count%math.ceil(count/lines)~=0)
        end
    end
end

local panel=layout(true,12,1,2,1,true)
change(0)
local frame=false
for _,t in ipairs(panel.textures) do
    if t.shown then
        assert(not t.path:find("Buttons/",1,true),"hidden faces under the native frame")
        if t.path:find("S02",1,true) then frame=true end
    end
end
assert(frame,"a visible native border must retain its own snow")
change(4095)
unmasked(panel)
print(checks.." action bar weather cases plus scaled steps, paused changes and native border verified.")
