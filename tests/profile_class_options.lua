local C=dofile("tests/client.lua")
SkycoatDB={profileRates={material=5,gentle=3,fast=17,flash=29}}
local A=C.load()
assert(SkycoatDB.profileRates==nil,"obsolete performance settings survived login")
local intervals=A.profileRenderer.intervals
assert(intervals.material==1/10 and intervals.gentle==1/5 and intervals.fast==1/15 and intervals.flash==1/33)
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
A.registerProfileClass({id="pollen",label="Pollen",category="gentle",sample=function() return 0,false end})
ui.select("class_pollen",false)
assert(not A.profileClassEnabled("pollen") and A.profileClassEnabled("rain"))
print("Native Settings exposes current and late weather classes without cadence sliders.")
