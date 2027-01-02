"""Audit shipped profiles and onboarding using Lua 5.1.

Run from the repository root with Python and lupa.lua51. Missing or unregistered
media fail the check. The audit never deletes files.
"""
import argparse
import csv
from collections import defaultdict
from hashlib import sha256
from pathlib import Path

from lupa.lua51 import LuaRuntime

ADDONS = ("Skycoat", "Skycoat_Palettes", "Skycoat_Preview", "Skycoat_BetterBlizzFrames", "Skycoat_FlareUI")

# Load the actual TOCs. Final registrations matter because layering a newer
# palette can replace paths that were constructed earlier in the load order.
INVENTORY = r"""
local C=dofile("tests/client.lua")
local A=C.load()
local found,seen={},{}
local function collect(value)
    if type(value)=="string" then
        local file=value:match("^Interface\\AddOns\\(Skycoat[%w_]*\\Media\\.+)")
        if file then found[file:gsub("\\","/")]=true end
    elseif type(value)=="table" and not seen[value] then
        seen[value]=true
        for _,child in pairs(value) do collect(child) end
    end
end

collect(C.minimapButton.icon.path)
collect(A.slotMaskPath)
collect(A.verticalSlotMaskPath)
collect(A.xpSlotMaskPath)
collect(A.snowEndMaskPath)
collect(A.wetEndMaskPath)

-- Visit both onboarding pages, including every preview speed and tier.
local ui=assert(A.onboarding)
local function click(b) b:GetScript("OnClick")(b,"LeftButton") end
collect(ui.brand.path)
for _,skin in ipairs(ui.skins) do collect(skin.texture.path) end
for _,card in ipairs(ui.cards) do
    collect(card.image.path)
    click(card)
    click(ui.next)
    for _,speed in ipairs(ui.cards) do collect(speed.image.path) end
    click(ui.back)
end
click(ui.close)

-- Capture compiled bar strips and the optional banks used for fitted buttons.
local api=SkycoatWeatherProfiles
local register,bars=api.RegisterProfile,api.RegisterActionBarPalette
local final,bank={}
local function record(key,layout,profile)
    register(key,layout,profile)
    final[key]=final[key] or {}
    final[key][layout]=profile and {profile,bank} or nil
end
api.RegisterProfile,A.registerWeatherProfile=record,record
function api.RegisterActionBarPalette(layout,strips,key,fit,buttons)
    bank=buttons
    local ok=bars(layout,strips,key,fit,buttons)
    bank=nil
    return assert(ok,layout)
end
local provider=C.loadAddon("Skycoat_Palettes")
for _,name in ipairs({"rect_3slice_pixelborder","rect_3slice_rounded","grid_slot_square","circle_ring_standard","rail_vertical"}) do
    collect(assert(provider.genericPreset(name)))
end
assert(not C.addons.Skycoat_BetterBlizzFrames,"unexpected eager adapter")
assert(not C.addons.Skycoat_FlareUI,"unexpected eager FlareUI adapter")
C.event("ADDON_LOADED","BetterBlizzFrames")
assert(not C.addons.Skycoat_Preview, "onboarding and layout registration must not load preview scenarios")
local adapter=assert(C.addons.Skycoat_BetterBlizzFrames)
assert(adapter.unregister and adapter.unitShapes and adapter.unitShapes.addRain,adapter.failure or "inactive adapter")
collect(adapter.unitShapes)
collect(adapter.profiles)
for key,layouts in pairs(final) do
    for layout,rows in pairs(layouts) do
        assert(A.weatherTargets[key] and A.hasWeatherProfile(key,layout),key.."/"..layout)
        collect(rows)
        -- BBF attaches the rain books when fitting a visible skin. The
        -- function's private tables are absent from the static registry.
        local unit=rows[1]
        if (key=="player" or key=="target") and unit.unitFace then
            collect(assert(adapter.bbf.fit(key,unit,{style="classic"})))
            for _,shape in ipairs({"winged","silver"}) do
                local wing=shape=="winged"
                local x=key=="player" and (wing and -30 or -17) or (wing and 115 or 114)
                collect(assert(adapter.bbf.fit(key,unit,{style=wing and "forever" or "big",dragon=shape,
                    dragonX=x/198,dragonY=(wing and -9 or -14)/71,
                    dragonW=(wing and 110 or 100)/198,dragonH=(wing and 90 or 100)/71})))
            end
        end
    end
end
return found
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, help="write the unregistered media inventory")
    args = parser.parse_args()
    refs = set(LuaRuntime().execute(INVENTORY).keys())
    files, problems = set(), []
    for addon in ADDONS:
        folder = Path(addon)
        toc = (folder / f"{addon}.toc").read_text(encoding="utf-8-sig")
        listed = {folder / s.strip().replace("\\", "/") for s in toc.splitlines()
                  if s.strip().endswith(".lua") and not s.lstrip().startswith("#")}
        sources = set(folder.rglob("*.lua"))
        problems.extend(f"Missing Lua file: {p}" for p in sorted(listed - sources))
        problems.extend(f"Not in TOC: {p}" for p in sorted(sources - listed))
        media = {p.as_posix() for p in (folder / "Media").rglob("*") if p.is_file()}
        files.update(media)
        print(f"{addon}: {len(sources & listed)}/{len(sources)} Lua files in TOC, "
              f"{len(media & refs)}/{len(media)} media paths referenced")
    problems.extend(f"Missing media: {path}" for path in sorted(refs - files))
    unused = sorted(files - refs)
    rows = [(p, Path(p).stat().st_size) for p in unused]
    print(f"Unregistered: {len(rows)} files, {sum(size for _, size in rows):,} bytes")
    if unused:
        problems.extend(f"Unregistered media: {path}" for path in unused)
    if args.csv:
        with args.csv.open("w", newline="", encoding="utf-8-sig") as out:
            writer = csv.writer(out, delimiter=";")
            writer.writerow(("Path", "Bytes"))
            writer.writerows(rows)

    groups = defaultdict(list)
    for path in sorted(files & refs):
        groups[sha256(Path(path).read_bytes()).digest()].append(path)
    duplicates = [group for group in groups.values() if len(group) > 1]
    print(f"Identical referenced media in {len(duplicates)} groups")
    for group in duplicates:
        print(" = ".join(group))
    if problems:
        raise SystemExit("\n".join(problems))


if __name__ == "__main__":
    main()
