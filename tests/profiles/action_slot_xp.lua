-- Forever's bottom rows start at x=22 and x=606 above the wide XP rim.
-- Leave the spacers visible when the native buttons have no artwork.
local art,left,right
local function prepare(C)
    SkycoatDB.effekt=3
    art=MainStatusTrackingBarContainer.BarFrameTexture
    art.w,art.h=1192,17
    local x,y=art:GetRect()
    local function row(bar,offset)
        bar.x,bar.y=x+offset+bar.w/2,y+art.h+4+bar.h/2
        bar.actionButtons={}
        for i=1,12 do
            local cx=x+offset+(i-1)*47+22.5
            local holder=C.native(bar,"Frame",cx,bar.y,45,45)
            local b=C.native(holder,"Button",cx,bar.y,45,45)
            b.objectType,b.container="CheckButton",holder
            b.icon=C.native(b,"Texture",cx,bar.y,45,45)
            b.visible=bar==MultiBarBottomRight or i==4 or i==9
            b.icon.visible=bar==MultiBarBottomLeft and b.visible
            bar.actionButtons[i]=b
        end
        return bar.actionButtons
    end
    left=row(MultiBarBottomLeft,22)
    right=row(MultiBarBottomRight,606)
end
local C,A=dofile("tests/fixtures/action_winter_fixture.lua")(6257,true,true,prepare)
C.command("test night snow heavy")
C.command("temperature cold")
C.run(110,30)
C.command("simulation 0")
C.command("speed 0")

-- Sample the alpha lookup at physical XP coordinates, independently of
-- the renderer's choice of strip width, mask, or slot-to-bit conversion.
local function covers(t,x)
    if x<t.x or x>=t.x+t.w then return false end
    for _,m in ipairs(t.masks) do
        assert(m.point=="TOPLEFT" and m.relative=="TOPLEFT" and not m.uv)
        if m.path=="ActionSnowEnds" or m.path=="ActionWetEnds" then return x>m.x and x<m.x+m.w end
        local xp=m.path=="ActionSlotsXP"
        local span=xp and 64 or 16
        local col=math.floor((x-m.x)*16*span/m.w)
        local row=math.floor(m.y*256/m.h)
        assert(col>=0 and col<16*span and row>=0 and row<256)
        local bits=row*16+math.floor(col/span)
        local bit=col%span-(span-12)/2
        if not xp then bit=math.max(0,math.min(11,bit)) end
        if bit>=0 and bit<12 and math.floor(bits/2^bit)%2==0 then return false end
    end
    return true
end
local function expect(label)
    local panel
    for _,f in ipairs(C.frames) do
        if f.anchor==art and f.parent==UIParent and #f.textures>0 then
            assert(not panel,"duplicate XP overlay")
            panel=f
        end
    end
    assert(panel and not panel.mouse and not panel.wheel,label.." needs a passive XP overlay")
    local function check(buttons,origin)
        for i,b in ipairs(buttons) do
            assert(b.container:IsVisible())
            local exposed=not b.visible
            for _,inset in ipairs({2,22.5,43}) do
                local x=origin+(i-1)*47+inset
                local snow,ice=false,false
                for _,t in ipairs(panel.textures) do
                    if t.shown and t.path and covers(t,x) then
                        if t.path:find("S02Full",1,true) then snow=true end
                        if t.path:find("I01Full",1,true) then ice=true end
                    end
                end
                assert(snow==exposed and ice==exposed,
                    ("%s: XP at x=%g, slot %d, visible=%s, snow=%s, ice=%s"):format(
                    label,x,i,tostring(b.visible),tostring(snow),tostring(ice)))
            end
        end
    end
    check(left,22)
    check(right,606)
end
local function change(buttons,i,on)
    buttons[i].visible,buttons[i].icon.visible=on,on
    C.event("ACTIONBAR_SLOT_CHANGED",i)
end
local function crowns(asset,first,second)
    local panel=assert(C.actionPanels().actionbar2)
    local found,falling={},false
    for _,t in ipairs(panel.textures) do
        if t.shown and t.path:find(asset,1,true) then
            assert(t.point=="BOTTOMLEFT")
            local slot
            if asset=="HeadR01" then
                local m=assert(t.masks[1])
                assert(t.w==51 and m.path=="ActionWetEnds" and m.w==45 and m.x==t.x+2)
                slot=(t.x+2)/47+1
            else
                local m=assert(t.masks[1])
                assert(t.w==45 and t.x==m.x and m.path=="ActionSnowEnds" and m.w==45)
                if asset=="GridS02Full" then
                    assert(math.abs(t.uv[2]-t.uv[1]-76/562)<.00001,"expected an entire painted crest")
                end
                slot=m.x/47+1
            end
            assert((slot==first or slot==second) and not found[slot])
            found[slot]=true
        elseif t.shown and t.path=="ActionBar/GridS01" then
            assert(#t.masks==0 and t.w==562)
            falling=true
        end
    end
    assert(found[first] and found[second],asset.." missing from an isolated button")
    if asset=="GridS02Full" then assert(falling,"airborne snow must span the row") end
end
local function xpWind(expected)
    local seen=false
    for _,t in ipairs(C.actionPanels().xp.textures) do
        if t.shown and (t.path:match("^Gusts/") or t.path:match("^IceWind/") or t.path:match("W01")) then
            assert(t.x==0 and t.w==596 and #t.masks==0,"wind must span the exposed XP half")
            seen=true
        end
    end
    assert(seen==expected,"only one wind lane above the XP rim")
end
expect("left slots 4 and 9, right grid shown")
xpWind(false)
crowns("GridS02Full",4,9)
crowns("GridI01Full",4,9)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
change(left,6,true)
change(left,9,false)
change(right,2,false)
C.advance(1/60)
expect("place and clear during paused combat")
crowns("GridS02Full",4,6)
for i=1,12 do change(left,i,true); change(right,i,true) end
C.advance(1/60)
expect("both rows occupied")
change(left,3,false)
C.advance(1/60)
expect("first gap reopened in combat")
C.combat=false
C.event("PLAYER_REGEN_ENABLED")
C.command("module actionbar off")
C.run(.5,60)
assert(not A.profileRenderer:isBound("actionbar2") and SkycoatDB.xp)
expect("XP still respects visible buttons with action weather disabled")
xpWind(true)
change(right,10,false)
C.advance(1/60)
expect("XP receives slot changes on its own")
for i=1,12 do change(left,i,false); change(right,i,false) end
C.advance(1/60)
expect("fully exposed XP rim")
-- A small six-button row leaves the far end of XP free. It cannot sample
-- another pattern in the sheet even at the minimum supported icon scale.
local bar=MultiBarBottomLeft
bar.numButtonsShowable,bar.w,bar.h=6,140,22.5
bar.x=art:GetRect()+22+bar.w/2
for i=1,6 do change(left,i,true) end
C.event("EDIT_MODE_LAYOUTS_UPDATED")
C.run(.6,60)
local snow
for _,t in ipairs(C.actionPanels().xp.textures) do
    if t.shown and t.path:find("XPLeftS02Full",1,true) then snow=t end
end
assert(snow and not covers(snow,34) and covers(snow,175) and covers(snow,595))
bar.numButtonsShowable,bar.w,bar.h=12,562,45
bar.x=art:GetRect()+22+bar.w/2
C.command("module actionbar on")
for i=1,12 do change(left,i,i==4 or i==9) end
C.event("EDIT_MODE_LAYOUTS_UPDATED")
C.command("simulation 100")
C.command("speed 100")
C.command("test night rain heavy")
C.run(30,30)
crowns("HeadR01",4,9)

local function contacts(asset,mask)
    for i,b in ipairs(left) do
        local hits=0
        for _,t in ipairs(C.actionPanels().xp.textures) do
            if t.shown and t.path:find("XPLeft"..asset,1,true) and covers(t,22+(i-1)*47+22.5) then
                assert(t.masks[1].path==mask)
                hits=hits+1
            end
        end
        assert(hits==(b.visible and 0 or 1),asset.." wrong XP coverage at "..i)
    end
end
for _,kind in ipairs({"rain","sandstorm"}) do
    if kind=="sandstorm" then
        C.command("simulation 100")
        C.command("speed 100")
        C.command("test night sandstorm heavy")
        C.run(100,30)
        -- Slots 4 and 9 must keep the original dune proportions under
        -- one uninterrupted gust, including the empty sockets in between.
        local banks,gusts=0,0
        for _,t in ipairs(C.actionPanels().actionbar2.textures) do
            if t.shown and t.path:find("GridD02",1,true) then
                assert((t.x==141 or t.x==376) and t.w==45)
                local scale=t.w/(562*(t.uv[2]-t.uv[1]))
                assert(math.abs(t.h-33.5*scale)<.00001 and math.abs(t.y+1.5*scale)<.00001)
                banks=banks+1
            elseif t.shown and t.path:find("GridD01",1,true) then
                assert(t.x==0 and t.w==562 and #t.masks==0)
                gusts=gusts+1
            end
        end
        assert(banks==2 and gusts==1)
    end
    C.command("simulation 0")
    C.command("speed 0")
    for _,pattern in ipairs({1365,2730,264}) do
        for i=1,12 do change(left,i,math.floor(pattern/2^(i-1))%2==1) end
        C.advance(1/60)
        if kind=="rain" then
            contacts("R01","ActionWetEnds")
            contacts("R03","ActionWetEnds")
            contacts("R04","ActionWetEnds")
        else
            contacts("D02","ActionSnowEnds")
        end
    end
end
print("Snow, ice, rain, water and sand fill the exact XP gaps beneath native rows.")
