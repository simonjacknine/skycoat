"""Run Next!'s own input tests with the Skycoat picker adapter installed.

Usage from the Skycoat repo: python tests/next_integration.py /path/to/next
Requires a local source checkout of Next! and lupa.lua51. The addon's TOC
supplies the actual version, including when testing the development branch.
The Next! mock supplies the secure controls. Skycoat playback is exercised
separately by next_picker.lua. Neither test runs the WoW client.
"""
import argparse
from pathlib import Path
import sys
import unittest

ADAPTER = r"""
-- Fill in missing client methods on Next's own frame mock.
local m=getmetatable(UIParent).__index
function m:GetParent() return self.parent end
function m:IsProtected() return self.protected==true end
function m:GetSize() return self:GetWidth(),self:GetHeight() end
function m:GetNumPoints() return self.point and 1 or 0 end
local getPoint=m.GetPoint
function m:GetPoint(...)
    if self.point and #self.point==1 then return self.point[1],self.parent,self.point[1],0,0 end
    return getPoint(self,...)
end
local rect=m.GetRect
function m:GetRect()
    if QuestTargetsTargetPicker and self.parent==QuestTargetsTargetPicker and self.point and self.point[1]=="TOPLEFT" then
        return self.parent:GetLeft(),self.parent:GetTop()-self:GetHeight(),self:GetWidth(),self:GetHeight()
    end
    return rect(self)
end
local hook=hooksecurefunc
function hooksecurefunc(obj,k,f)
    if type(obj)=="string" then return hook(_G,obj,k) end
    return hook(obj,k,f)
end
local A,version={},...
local savedLoaded,savedMetadata=IsAddOnLoaded,GetAddOnMetadata
function IsAddOnLoaded(n) return n=="QuestTargets" end
function GetAddOnMetadata(n,k)
    if n=="QuestTargets" and k=="Version" then return version end
    if savedMetadata then return savedMetadata(n,k) end
end
for _,file in ipairs({"Live","Model","ProfileGeometry","AddonModules","ProfileBindings","ProfileArtwork","ProfileDriver","ProfileNext"}) do
   assert(loadfile("Skycoat/"..file..".lua"))("Skycoat",A)
end
IsAddOnLoaded=savedLoaded
-- Substitute the Skycoat driver queue. Exercise adapter notifications on the original Next picker.
function A.weatherProfileChanged(key)
    if not InCombatLockdown() and QuestTargetsTargetPicker and QuestTargetsTargetPicker.title then
        A.resolveWeatherProfile(key,true)
    end
end
A.registerWeatherProfile("nextpicker","QuestTargets-Picker-Header-268x31",{width=268,height=31,detached=true})
local startup=boot
function boot(...)
    local out={startup(...)}
    local panel=QuestTargetsTargetPicker
    if panel and not InCombatLockdown() then
        local parent,header,_,w,h=A.resolveWeatherProfile("nextpicker",true)
        assert(parent==panel and header==panel.title.parent and w==268 and h==31,
            "Next! "..version.." did not resolve the prepared picker header")
    end
    return unpack(out)
end
return A.resolveWeatherProfile
"""

OPEN_PICKER = r"""
local resolve=...
boot()
local app,picker=NS.app,NS.TargetPicker
local panel=assert(QuestTargetsTargetPicker,"missing Next! picker")
local function check(direction,point)
    app.db.masterOrientation=direction=="down" and "horizontal" or "vertical"
    app.db.pickerOpenDown=direction=="down"
    app.db.pickerOpenLeft=direction=="left"
    app.db.pickerOpenRight=direction=="right"
    picker.Toggle(app)
    assert(panel:IsVisible() and panel:GetPoint()==point,"unexpected opening for "..direction)
    local parent,header,_,w,h=resolve("nextpicker")
    assert(parent==panel and header==panel.title:GetParent() and w==268 and h==31,
        "weather lost the open picker header for "..direction)
    picker.Toggle(app)
    assert(not resolve("nextpicker"),"weather remained visible after closing the picker")
end
check("up","BOTTOMLEFT")
if picker.SyncDirection then
    check("down","TOPLEFT")
    check("left","TOPRIGHT")
    check("right","TOPLEFT")
end
"""

SUITES = (
    "test_target_picker_ui", "test_picker_selection", "test_picker_dismiss",
    "test_gamepad_picker", "test_quest_targets_tracker_controls",
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkout", type=Path)
    root = parser.parse_args().checkout.resolve()
    toc = (root / "QuestTargets/QuestTargets.toc").read_text(encoding="utf-8-sig")
    version = next(line.split(":", 1)[1].strip() for line in toc.splitlines()
                   if line.startswith("## Version:"))
    print(f"Testing Skycoat with Next! {version}", flush=True)
    sys.path.insert(0, str(root / "tests"))
    import test_quest_targets

    # Several suites capture the setup method when imported.
    base = test_quest_targets.QuestTargetsTests
    setup = base.setUp

    def with_adapter(case):
        setup(case)
        case.resolve_weather = case.lua.execute(ADAPTER, version)

    class PickerWeatherTests(unittest.TestCase):
        setUp = with_adapter

        def test_weather_follows_open_picker_and_clears_on_close(self):
            self.lua.execute(OPEN_PICKER, self.resolve_weather)

    base.setUp = with_adapter
    try:
        suite = unittest.defaultTestLoader.loadTestsFromNames(SUITES)
        suite.addTests(unittest.defaultTestLoader.loadTestsFromTestCase(PickerWeatherTests))
        return not unittest.TextTestRunner().run(suite).wasSuccessful()
    finally:
        base.setUp = setup


if __name__ == "__main__":
    sys.exit(main())
