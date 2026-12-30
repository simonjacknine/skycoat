-- Keep D01 wind and its density fixed across the mass threshold. A change
-- in the support alone must wake the sleeping native flank books.
local C,A,groups=dofile("tests/fixtures/action_winter_fixture.lua")(6257)
C.verticalBars(true)
C.command("test day sandstorm heavy")
C.run(.5,60)
local driver,panels=A.profileRenderer,C.actionPanels()
local state=A.newWeatherState(6257)
state.kind,state.blow="sand",.6
local now=GetTime()+10
local function draw(sand,snow,sample,masked)
    now=now+.25
    driver:update(state,now,now,sample~=false,1)
    for _,key in ipairs({"actionbar2","actionbar3","actionbar4","actionbar5"}) do
        local panel=assert(panels[key],key)
        local wind,grains,slides=0,0,0
        for _,g in ipairs(groups) do
            local t=g.texture
            if t.owner==panel and g.playing then
                assert(t.shown,"a hidden lane kept running")
                if t.path:find("FlankD01",1,true) then grains=grains+1
                elseif t.path:find("Sand/",1,true) then wind=wind+1
                elseif t.path:find("Slide",1,true) then slides=slides+1 end
            end
        end
        assert(wind==(state.blow>0 and 1 or 0),key.." lost its airborne gust")
        assert(grains==(sand and key~=masked and 2 or 0),key.." falling sand lanes: "..grains)
        assert(slides==(snow and key~=masked and 2 or 0),key.." snow slides: "..slides)
    end
end
draw(false,false)
state.dust=1/8
draw(false,false)
state.dust=1/8+.0001
draw(true,false)
state.dust=0
draw(false,false)
state.drift=.4
draw(true,false)
state.dust,state.drift=.4,nil
draw(true,false)

local observed=C.observeProfiles(A)
for _=1,1200 do
    now=now+.25
    driver:update(state,now,now,true,1)
end
observed.stop()
assert(observed.updates==0 and observed.assignments==0 and driver.nextDue==math.huge,"stable support scheduled extra Lua work")

-- No model sample follows a class switch while simulation is paused.
A.setProfileClassEnabled("sand",false)
draw(false,false,false)
A.setProfileClassEnabled("sand",true)
draw(true,false,false)
local _,_,profile=A.resolveWeatherProfile("actionbar2")
driver:setClassMask("actionbar2",profile,{sand="hide"})
draw(true,false,false,"actionbar2")
driver:setClassMask("actionbar2",profile,nil)
draw(true,false,false)

-- Residual sand wind and cold wind can overlap during a weather change.
-- Only the visible topmost deposit can shed loose material.
state.kind,state.wind,state.surfaceC,state.snow="wind",1,-10,1
draw(false,true)
driver:setClassMask("actionbar2",profile,{sand="still"})
draw(false,true,false)
driver:setClassMask("actionbar2",profile,nil)
draw(false,true,false)
driver:setClassMask("actionbar2",profile,{snow="hide"})
draw(false,true,false,"actionbar2")
driver:setClassMask("actionbar2",profile,nil)
draw(false,true,false)
A.setProfileClassEnabled("snow",false)
draw(true,false,false)
A.setProfileClassEnabled("snow",true)
draw(false,true,false)
state.sandOnTop=true
draw(true,false)
A.setProfileClassEnabled("sand",false)
draw(false,true,false)
A.setProfileClassEnabled("sand",true)
draw(true,false,false)
state.dust=0
draw(false,true)
state.wind,state.blow=0,0
draw(false,false)
print("Flank motion requires exposed material across steady gusts, class switches and stacked deposits.")
