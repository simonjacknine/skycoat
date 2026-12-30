-- A third-party class can be shared by multiple adapters. Never let a bad
-- callback interrupt another class or permanently change saved preferences.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(1729,false,true)
local api,driver=SkycoatWeatherProfiles,A.profileRenderer
C.command("test night snow heavy")
C.run(3)
local host=C.native(UIParent,"Frame",500,600,120,40)
local function exercise(stage,bad)
    local id="external_"..stage..(bad and "_result" or "_error")
    local hits=0
    local def={id=id,label=id,category="material",sample=function() return .8,false end}
    def[stage]=function(state)
        hits=hits+1
        if bad then
            if stage=="pulse" then return true,0,0 end
            if stage=="sample" then return .8,false,{} end
            return {}
        end
        state.snow={} -- an external failure must never poison the next native sample
        error("fixture failure")
    end
    api.RegisterClass(def)
    local profile={width=120,height=40,layers={{class=id,point="TOP",relativePoint="TOP",
        x=0,y=0,width=120,height=8,phases={[[Interface\AddOns\Skycoat\Media\Skycoat.tga]]}}}}
    local remove=assert(api.RegisterIntegration(id,{
        apiVersion=1,palettes=function() return {cap=profile} end,
        resolveSurfaces=function()
            return {{id="extra",preset="cap",getFrame=function() return host end}}
        end,
    }))
    C.run(1,60)
    api.Invalidate("extra")
    C.run(1,60)
    assert(hits==1 and not A.profileClassEnabled(id),id.." was not quarantined")
    assert(not SkycoatDB.profileClasses or SkycoatDB.profileClasses[id]==nil)
    assert(driver:visibleRegionCount("extra")==0 and driver:visibleRegionCount("player")>0)
    C.messages={}
    C.command("status")
    assert(table.concat(C.messages," "):find(id.." disabled · "..stage,1,true))
    remove()
end
for _,stage in ipairs({"sample","advance","pulse","steady"}) do
    exercise(stage,false)
    exercise(stage,true)
end

-- A retained view must not expose another model, even inside its callback.
local first
api.RegisterClass({id="ViewIsolation",label="View isolation",category="material",sample=function(view)
    first=first or view
    if first~=view and first.snow~=nil then return -1 end
    view.count=(view.count or 0)+1
    return view.snow*view.count
end})
local sample=A.profileClasses[#A.profileClasses].sample
local model={snow=.4}
assert(sample(model)==.4 and sample({snow=.2})==.2 and sample(model)==.8)
assert(not model.count and first.snow==nil)
