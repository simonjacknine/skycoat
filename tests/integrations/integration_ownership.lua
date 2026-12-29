-- Resolve competing owners through the packaged driver, including native fallback.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(1729,false,true)
local api,driver=SkycoatWeatherProfiles,A.profileRenderer
C.command("test night snow heavy")
C.run(3)

local function surface()
    local host=C.native(UIParent,"Frame",500,600,120,40)
    return {parent=host,anchor=C.native(host,"Texture",500,600,120,40)}
end
local function preset(name)
    return {width=120,height=40,layers={{class="snow",point="TOP",relativePoint="TOP",
        x=0,y=0,width=120,height=8,phases={"Interface\\AddOns\\Skycoat\\Media\\"..name..".tga"}}}}
end
local function register(id,priority,player,target)
    local function slot(key,site)
        return {id=key,preset="cap",getFrame=function()
            if not site.missing then return site.parent,site.anchor end
        end}
    end
    return assert(api.RegisterIntegration(id,{
        apiVersion=1,priority=priority,
        palettes=function() return {cap=preset(id)} end,
        resolveSurfaces=function()
            local rows={slot("player",player)}
            if target then rows[2]=slot("target",target) end
            return rows
        end,
    }))
end

local function expect(key,site,texture)
    assert(driver:isBound(key),key.." lost its binding")
    for _,panel in ipairs(C.frames) do
        if panel.anchor==site.anchor and panel.parent==site.parent and panel:IsVisible() then
            for _,region in ipairs(panel.textures) do
                if region.shown and region.path==texture then return end
            end
        end
    end
    error(key.." did not render "..texture.." on the selected anchor")
end
local nativePlayer,nativeTarget=driver:boundLayout("player"),driver:boundLayout("target")
assert(nativePlayer and nativeTarget)
local first,second,other,manual=surface(),surface(),surface(),surface()
api.RegisterProfile("player","manual",preset("Manual"))

-- Each provider uses the same local preset name. An equal-priority tie must
-- pick Alpha regardless of registration order, without taking Zulu's target.
for _,reverse in ipairs({false,true}) do
    local removeAlpha,removeZulu
    if reverse then removeAlpha=register("Alpha",10,first) end
    removeZulu=register("Zulu",10,second,other)
    if not reverse then removeAlpha=register("Alpha",10,first) end
    C.run(.5)
    expect("player",first,"Alpha")
    expect("target",other,"Zulu")

    local high=surface()
    local removeHigh=register("Priority",20,high)
    C.run(.5)
    expect("player",high,"Priority")
    high.missing=true
    api.Invalidate("player")
    C.run(.5)
    expect("player",first,"Alpha")
    high.missing=false
    api.Invalidate("player")
    C.run(.5)
    expect("player",high,"Priority")

    -- A provider that explicitly declines its frame is still the override.
    -- Only unregistering it hands the surface back to ranked integrations.
    api.RegisterTarget("player",function() return "manual",manual.parent,manual.anchor,120,40 end)
    C.run(.5)
    expect("player",manual,"Manual")
    api.RegisterTarget("player",function() return nil end)
    C.run(.5)
    assert(not driver:isBound("player"),"an explicit empty target must stay empty")
    expect("target",other,"Zulu")
    api.RegisterTarget("player",nil)
    C.run(.5)
    expect("player",high,"Priority")
    removeHigh()
    removeAlpha()
    C.run(.5)
    expect("player",second,"Zulu")
    expect("target",other,"Zulu")
    second.missing=true
    api.Invalidate("player")
    C.run(.5)
    assert(driver:boundLayout("player")==nativePlayer,"all adapters declined the frame but native weather did not resume")
    expect("target",other,"Zulu")
    second.missing=false
    removeZulu()
    C.run(.5)
    assert(driver:boundLayout("player")==nativePlayer and driver:boundLayout("target")==nativeTarget,
        "unregister must restore the native HUD")
end
print("Integration priority, per-surface fallback and explicit overrides passed.")
