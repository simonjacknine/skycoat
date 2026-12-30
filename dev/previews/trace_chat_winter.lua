-- Accelerated weather input, real chat adapter and profile playback. Only
-- native FlipBook cell selection is emulated for offline presentation.
local fps,seed=...
local C,A,groups=dofile("tests/fixtures/chat_winter_fixture.lua")(seed)
C.command("test night snow heavy")
C.run(.5,60)
local panel=C.chatPanel(ChatFrame1)
local function rise(t,start,finish)
    return math.min(1,math.max(0,(t-start)/(finish-start)))
end
local s=A.newWeatherState(seed)
local frames={}
for n=0,fps*20-1 do
    local t=n/fps
    if n==8*fps or n==10*fps then
        C.focus(ChatFrame1,n==8*fps)
        local id=n==8*fps and "Blizzard-Chat-Docked-Typing" or "Blizzard-Chat-Docked"
        assert(A.profileRenderer:boundLayout("chat")==id)
    end
    local thaw=rise(t,16,19.65)
    s.kind=t<2 and "frost" or t<10 and "snow" or t<14 and "wind" or "clear"
    s.surfaceC=t<16 and -9 or 14
    s.frost=rise(t,0,1.8)*(1-thaw)
    s.fall=rise(t,2,3)*(1-rise(t,9.5,10))
    s.snow=rise(t,2.25,7.3)*(1-thaw)
    s.wind=t<10 and s.fall*.6 or 1-rise(t,13.55,14)
    s.melt=rise(t,16,16.3)*(1-rise(t,19.25,19.65))
    A.profileRenderer:update(s,5+t,t,true,1)
    local poses={}
    for _,tex in ipairs(panel.textures) do
        if tex.shown then
            local cell,cols,rows=0,1,1
            for _,g in ipairs(groups) do
                if g.texture==tex and g.playing then
                    assert(t<8 or t>=10)
                    if g.last~=g.plays then g.last,g.started=g.plays,t end
                    local b=g.FlipBook
                    cell=math.floor((t-g.started)*b.frames/b.duration)%b.frames
                    cols,rows=b.columns,b.rows
                end
            end
            poses[#poses+1]=table.concat({tex.path,tex.x,-tex.y,tex.w,tex.h,tex.alpha,cell,cols,rows,tex.r,tex.g,tex.b},",")
        end
    end
    frames[#frames+1]=table.concat(poses,";")
end
return table.concat(frames,"\n")
