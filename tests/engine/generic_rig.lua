-- Real TOC loading and layout queue, including the shared provider arriving
-- after a generic adapter. Make an unfinished mask observable independently
-- of the two material buffers.
local C=dofile("tests/client.lua")
local materials={cold={}}
local groups=dofile("tests/fixtures/native_flight_fixture.lua")(nil,materials)
local pending,cold
C_Timer={After=function(_,callback) assert(not pending); pending=callback end}
local function poll()
    local callback=assert(pending)
    pending=nil
    callback()
    assert(not pending,"retired mask kept polling")
end
local create=CreateFrame
function CreateFrame(...)
    local frame=create(...)
    local mask=frame.CreateMaskTexture
    function frame:CreateMaskTexture()
        local region=mask(self)
        function region:IsObjectLoaded() return not cold end
        return region
    end
    return frame
end

SkycoatDB={effectSetupComplete=true,effekt=3,seed=3007,seedRandom=false,
    player=true,target=false,minimap=false,tracker=false,xp=false,chat=false,actionbar=false}
local A=C.load()
local driver,api=A.profileRenderer,SkycoatWeatherProfiles
local host=C.native(UIParent,"Frame",275,716,120,40)
local view
local newView=A.newProfilePlayback
A.newProfilePlayback=function(key)
    local result=newView(key)
    if key=="player" then view=result end
    return result
end
local rect="rect_3slice_pixelborder"
local function register(id,preset,extra)
    return api.RegisterIntegration(id,{
        apiVersion=1,kind="generic",
        resolveSurfaces=function()
            local surface=extra or {}
            surface.id,surface.preset="player",preset
            surface.getFrame=function() return host end
            return {surface}
        end,
    })
end
local function resize(w,h)
    host.w,host.h=w,h or 40
    for i=1,20 do api.Invalidate("player") end
    C.run(.5,60)
end
local remove=assert(register("Rect",rect))
C.command("test night snow heavy")
C.command("temperature cold")
C.run(1,60)
assert(not driver:isBound("player"),"a generic adapter needs the shared provider")
local palette=C.loadAddon("Skycoat_Palettes")
C.run(5,60)
assert(driver:boundIntegration("player")=="Rect")
local panel,clip=view.frame,view.clip.frame
assert(clip:GetParent()==panel and clip:GetClipsChildren() and clip.mouse==false and clip.wheel==false)
assert(not panel:GetClipsChildren(),"endcaps must stay outside the clip")
local function point(index,from,to,x,y)
    local a,b,c,d,e=clip:GetPoint(index)
    assert(a==from and b==panel and c==to and d==x and e==y)
end
local function check(w,path,width,height)
    resize(w)
    assert(driver:boundLayout("player")==rect and view.used==13 and view.clip.frame==clip)
    assert(clip:GetNumPoints()==2)
    point(1,"TOPLEFT","TOPLEFT",21,44)
    point(2,"BOTTOMRIGHT","TOPRIGHT",-21,-1)
    local left,right,bank,lane=unpack(view.pool)
    for _,row in ipairs({left,right}) do
        assert(row.texture.owner==panel and #row.texture.masks==0)
        local base=row.mix.original
        assert(base.w==30.6 and base.h==8.4)
    end
    assert(left.mix.original.relative=="TOPLEFT" and right.mix.original.relative=="TOPRIGHT")
    assert(left.texture.uv[1]==1 and left.texture.uv[2]==0 and left.mix.texture.uv[1]==1)
    assert(not right.texture.uv or right.texture.uv[1]==0)
    local mask=assert(view.clip.mask)
    assert(mask.sourcePath==A.wetEndMaskPath)
    for _,t in ipairs({bank.texture,bank.mix.texture,lane.texture}) do
        assert(t.owner==clip and #t.masks==1 and t.masks[1]==mask)
    end
    local dune=assert(view.classes.sand[1])
    for _,plane in ipairs({dune,dune.wash,dune.dune,dune.dune.wash}) do
        assert(plane.texture.masks[1]==mask and #plane.texture.masks==1)
    end
    assert(bank.mix.original.w>=w-42 and lane.texture.w==width and lane.texture.h==height)
    assert(lane.texture.path==path and lane.repeatGroup.playing and lane.book.frames==32)
end
local function idle()
    assert(not driver:isBound("player") and not view.activeClip and not clip:IsShown())
    for _,t in ipairs(clip.textures) do assert(not t.shown and #t.masks==0) end
end
local frames,regions,animations=#C.frames,#clip.textures,#groups
check(120,"Harmony/HeaderS01",152,12)
check(240,"Tracker/RailS01",269,26)
check(420,"Harmony/SillS01",419,24)
check(560,"ActionBar/GridS01",562,44)
check(900,"Harmony/XPS01",1020,38)
check(120,"Harmony/HeaderS01",152,12)
assert(#C.frames==frames and #clip.textures==regions and #groups==animations,"resize grew the pool")

-- Suppress unsupported art. A later safe size must restore the same view.
resize(79); idle()
resize(120,11); idle()
resize(1061); idle()
cold=true
resize(240)
assert(pending and not view.pool[4].repeatGroup.playing and view.pool[4].slotHidden)
cold=false
poll()
C.run(.5,60)
assert(view.pool[4].repeatGroup.playing and not view.pool[4].slotHidden)
cold=true
resize(120)
for i=1,80 do
    if not pending then break end
    local callback=pending
    pending=nil
    callback()
end
C.run(1,60)
assert(not pending and not view.pool[4].repeatGroup.playing and view.pool[4].slotHidden)
cold=true
resize(420)
remove()
C.run(.5,60)
poll()
cold=false
idle()

-- A visibility callback gets a private copy. Mutating a layer, a phase or
-- its motion policy cannot affect other owners or the shared templates.
local source=palette.genericPreset(rect)[1]
local previous=source.layers[1].motion.blendSeconds
local function change(_,_,_,profile)
    profile.layers[1].motion.blendSeconds=90
    profile.layers[3].phases[1]="changed"
    return true
end
local first=assert(register("First",rect,{visible=change}))
host.w=120
local altered=select(3,A.resolveWeatherProfile("player"))
assert(altered.layers[3].phases[1]=="changed")
first()
local second=assert(register("Second",rect,{anchors={left=5,right=5}}))
resize(200)
assert(view.profile~=altered and view.profile.layers[3].phases[1]==source.layers[3].phases[1])
assert(view.profile.layers[1].motion.blendSeconds==previous and source.layers[1].motion.blendSeconds==previous)
assert(view.width==190 and view.pool[4].texture.path=="Harmony/HeaderS01")
second()
C.run(.5,60)

-- A clipped row can occupy the same index as a normal row in another rig.
-- The old mask and all of its native animation targets must stay behind.
local ring=assert(register("Ring","circle_ring_standard"))
resize(48,47); idle()
resize(48.00001,47.99999)
assert(driver:boundIntegration("player")=="Ring" and view.used==14)
local circle=view.pool[3].texture
assert(circle.owner==clip and circle.w==48 and circle.h==48)
assert(circle.masks[1].sourcePath=="Interface\\CharacterFrame\\TempPortraitAlphaMask")
assert(circle.masks[1].all==clip)
ring()
C.run(.5,60)
idle()
local square=assert(register("Square","grid_slot_square"))
resize(40,40)
assert(driver:boundIntegration("player")=="Square")
local tile=view.pool[3].texture
assert(tile~=circle and tile.owner==panel and not view.activeClip and not clip:IsShown())
assert(tile.w==40 and tile.h==40 and #tile.masks==0 and #circle.masks==0)
square()
C.run(.5,60)
idle()
assert(not register("Unknown","not_a_preset"))

-- A host resized through anchors emits OnSizeChanged without SetSize.
-- Release the listener on retirement even if its native hook persists.
local hooks,signals={},0
function host:HookScript(event,callback) hooks[event]=callback end
local unwatch=assert(api.RegisterIntegration("LayoutEvents",{
    apiVersion=1,kind="generic",
    resolveSurfaces=function()
        return {{id="player",preset=rect,getFrame=function() return host end}}
    end,
    bindInvalidation=function(invalidate,watch)
        watch(host,"layout",function()
            signals=signals+1
            invalidate("player")
        end)
    end,
}))
resize(120)
host.w=420
for i=1,20 do hooks.OnSizeChanged(host) end
assert(view.width==120,"layout hook resolved synchronously")
local calls=C.observeProfiles(A)
C.run(.5,60)
calls.stop()
assert(calls.resolutions==1 and view.width==420)
unwatch()
C.run(.5,60)
local before=signals
hooks.OnSizeChanged(host)
assert(signals==before,"retired layout listener still active")
idle()

-- Failing to attach a mask halfway through preparation must leave no
-- callbacks or regions behind. Strict removals expose unpaired operations.
local fail=view.pool[3].texture
function fail:AddMaskTexture() error("injected mask rejection") end
function fail:RemoveMaskTexture() error("removed an unattached mask") end
local faulty=assert(register("Faulty",rect))
resize(120)
idle()
C.command("status")
assert(table.concat(C.messages,"\n"):find("Faulty disabled · bind",1,true))
faulty()
print("Generic layout, scale tolerance, pool reuse, mask residency and adapter isolation passed.")
