-- On Forever, addon initializers in the shared list can taint the Discord
-- rows when Blizzard builds Social or search results. Exercise the public
-- Settings entry points without simulating the client's taint engine.
local C=dofile("tests/client.lua")
local function shared() error("Skycoat used the shared Blizzard settings list") end
Settings.RegisterVerticalLayoutCategory,Settings.RegisterVerticalLayoutSubcategory=shared,shared
Settings.CreateCheckbox,Settings.CreateSlider,Settings.CreateDropdown=shared,shared,shared
SettingsPanel.DisplayCategory=shared
SkycoatDB={effectSetupComplete=true}
local A=C.load()
C.command("options")
local ui=C.settings
local root=assert(ui.current)
local frames=ui.variables.SKYCOAT_tracker.category
local demos=ui.variables.SKYCOAT_mode.category
local effects=ui.variables.SKYCOAT_class_rain.category
local performance=ui.variables.SKYCOAT_hz_fast.category
local seen={}
for _,page in ipairs({root,frames,performance,demos,effects}) do
    Settings.OpenToCategory(page:GetID())
    local panel=page.frame
    assert(panel.template=="SettingsListTemplate" and not seen[panel])
    assert(panel.Header.Title.text==page.name and panel.Header.DefaultsButton.Text.text==SETTINGS_DEFAULTS)
    seen[panel]=true
    for _,setting in pairs(ui.variables) do
        assert((setting.category==page)==(ui.visible[setting]==true))
    end
end
-- Late changes repaint only the private visible list.
A.registerProfileClass({id="early",label="Early",category="gentle",sample=function() return 0,false end})
ui.select("class_early",false)
-- While the player is on Social, a class registration must leave the
-- shared list and the current category alone.
effects.frame:Hide()
local social={name="Social",frame=CreateFrame("Frame")}
local discord={}
ui.current,ui.visible=social,{[discord]=true}
A.registerProfileClass({id="late",label="Late",category="gentle",sample=function() return 0,false end})
C.command("effect immersive")
assert(ui.current==social and ui.visible[discord] and not ui.visible[ui.variables.SKYCOAT_class_late])
Settings.OpenToCategory(demos:GetID())
local time=ui.variables.SKYCOAT_testTime
assert(time.control:IsParentInitializerInLayout() and not time.enabled())
ui.select("mode","test")
ui.select("testTime",390)
ui.select("seedRandom",true)

-- A private default action needs confirmation, is scoped to the requested
-- page and skips test values without defaults. Never reset during combat.
local confirm
function StaticPopup_Show(dialog,_,_,data)
    local popup=assert(StaticPopupDialogs[dialog])
    confirm=function() popup.OnAccept({},data) end
end
local function defaults(page)
    confirm=nil
    page.frame.Header.DefaultsButton.scripts.OnClick()
end
defaults(demos)
assert(confirm and SkycoatDB.seedRandom and A.runtime.mode=="test")
C.combat=true
confirm()
assert(SkycoatDB.seedRandom and A.runtime.mode=="test")
defaults(demos)
assert(not confirm)
C.combat=false
defaults(demos)
confirm()
assert(not SkycoatDB.seedRandom and A.runtime.mode=="live")
assert(not A.profileClassEnabled("early"))
Settings.OpenToCategory(performance:GetID())
local fast=ui.variables.SKYCOAT_hz_fast
ui.select("hz_fast",fast.default==8 and 9 or 8)
assert(A.profileCadenceHz("fast")~=fast.default)
defaults(performance)
confirm()
assert(A.profileCadenceHz("fast")==fast.default and not A.profileClassEnabled("early"))
Settings.OpenToCategory(effects:GetID())
ui.select("class_late",false)
defaults(effects)
confirm()
assert(A.profileClassEnabled("early") and A.profileClassEnabled("late"))
assert(#ui.categories==5 and A.registerOptions() and #ui.categories==5)
print("Skycoat owns five private Settings lists with isolated controls and page defaults.")
