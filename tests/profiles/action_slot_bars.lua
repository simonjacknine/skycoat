local C,A,groups,fixture=dofile("tests/fixtures/action_winter_fixture.lua")(1729,false,false,function()
    SkycoatDB.effekt=3
    MainStatusTrackingBarContainer.visible=false
end)
fixture.bar.hideBarArt,fixture.bar.BorderArt.visible=true,false
local reads=0
local function readonly() error("modified a native button") end
local function observe(button)
    local f=button.IsVisible
    function button:IsVisible() reads=reads+1; return f(self) end
    button.Hide,button.Show,button.SetShown,button.SetAlpha=readonly,readonly,readonly,readonly
    button.SetPoint,button.ClearAllPoints,button.SetAttribute=readonly,readonly,readonly
end
local bars={}
for i=1,8 do
    local key=i==1 and "actionbar" or "actionbar"..i
    local b=_G[A.actionBarNames[key]]
    if i>1 then
        b.actionButtons={}
        for j=1,12 do
            local t=C.native(b,"Button",0,0,45,45)
            t.objectType="CheckButton"
            b.actionButtons[j]=t
        end
        C.setActionBar(i,true)
    end
    for _,button in ipairs(b.actionButtons) do observe(button) end
    bars[i]=b
end
C.event("EDIT_MODE_LAYOUTS_UPDATED")
C.command("test night snow heavy")
C.run(90,20)
local faces={}
for i,b in ipairs(bars) do
    for _,f in ipairs(C.frames) do
        if f.anchor==b and f.parent==UIParent then
            for _,t in ipairs(f.textures) do
                if t.shown and t.path:find("Buttons/RowFull",1,true) then faces[i]=t end
            end
        end
    end
    assert(faces[i] and #faces[i].masks==0,"missing native bar "..i)
end
local before=reads
C.run(5,60)
assert(before==reads)
C.combat=true
C.event("PLAYER_REGEN_DISABLED")
local frameCount=#C.frames
for pass=0,11 do
    before=reads
    for i,b in ipairs(bars) do
        for j,button in ipairs(b.actionButtons) do
            button.visible=j~=(i+pass-1)%12+1
            C.event("ACTIONBAR_SLOT_CHANGED",j)
        end
    end
    C.advance(1/60)
    assert(reads-before==96,"expected exactly one read per slot per batch, got "..(reads-before))
    for i,t in ipairs(faces) do
        assert(t.shown and #t.masks==1 and t.masks[1].owner==t.owner)
        local m=t.masks[1]
        assert(not m.uv)
        local bits=math.floor((22.5-m.x)/m.w*16)+16*math.floor((m.y+22.5)/m.h*256)
        assert(bits==4095-2^((i+pass-1)%12),"cross-bar mask contamination")
    end
    assert(frameCount==#C.frames)
end
print("Eight simultaneous native bars update independently with no idle slot reads or protected writes.")
