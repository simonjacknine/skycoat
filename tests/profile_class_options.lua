local C=dofile("tests/client.lua")
local rates={material=5,gentle=3,fast=17,flash=29}
SkycoatDB={profileRates=rates}
local A=C.load()
local db=SkycoatDB
local ui=C.settings
local page=assert(ui.variables.SKYCOAT_class_rain,"rain class has no Settings switch").category
assert(page.parent and page.parent.name=="Skycoat")
Settings.OpenToCategory(page:GetID())
for _,class in ipairs(A.profileClasses) do
    local setting=assert(ui.variables["SKYCOAT_class_"..class.id],class.id)
    assert(setting.category==page and setting.widget=="checkbox" and setting.displayed==true,class.id)
end
ui.select("class_rain",false)
assert(not A.profileClassEnabled("rain") and A.profileClassEnabled("storm"))
A.setProfileClassEnabled("rain",true)
assert(ui.variables.SKYCOAT_class_rain.displayed)
local performance=ui.variables.SKYCOAT_hz_fast.category
assert(performance~=page and performance.parent==page.parent)
Settings.OpenToCategory(performance:GetID())
for id,expected in pairs(rates) do
    local key="hz_"..id
    local range=assert(ui.variables["SKYCOAT_"..key],key)
    assert(range.category==performance and range.widget=="slider" and range.displayed==expected
        and range.options.low==1 and range.options.high==60 and range.options.step==1)
end
ui.select("hz_gentle",12)
assert(rates.gentle==12 and rates.fast==17 and db.effectSpeed==100 and db.simulationSpeed==100)
A.setProfileCadenceHz("gentle",9)
assert(ui.variables.SKYCOAT_hz_gentle.displayed==9,"programmatic changes must refresh the visible rate")
Settings.OpenToCategory(page:GetID())
A.registerProfileClass({id="pollen",label="Pollen",category="gentle",sample=function() return 0,false end})
ui.select("class_pollen",false)
assert(not A.profileClassEnabled("pollen") and A.profileClassEnabled("rain"))
print("Native Settings exposes current and late weather classes plus independent category Hz sliders.")
