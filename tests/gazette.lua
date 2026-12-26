local C = dofile("tests/client.lua")
local locale, exists, enabled = "deDE", true, 2
function GetLocale() return locale end
C_AddOns = {
    DoesAddOnExist = function(name) return name == "AddonGazette" and exists end,
    GetAddOnEnableState = function(name) assert(name == "AddonGazette") return enabled end,
}

-- Gazette first, including API v1 receivers without feature flags.
local direct
AddonGazette = {
    apiVersion = 1,
    Register = function(name, provider)
        assert(name == "Skycoat" and not direct)
        direct = provider
        return true
    end,
}
C.load()
assert(direct and not AddonGazettePendingV1, "Skycoat must register from the TOC")
local file = assert(io.open("Skycoat/Skycoat.toc"))
local toc = file:read("*a")
file:close()
assert(toc:match("## X%-AddonGazette: 1%s"))
assert(not toc:match("Deps:[^\n]*AddonGazette") and not toc:match("Dependencies:[^\n]*AddonGazette"))
assert(direct.schemaVersion == 1 and direct.currentVersion == toc:match("## Version: (%S+)"))
local paletteFile = assert(io.open("Skycoat_Palettes/Skycoat_Palettes.toc"))
local paletteVersion = paletteFile:read("*a"):match("## Version: (%S+)")
paletteFile:close()
assert(paletteVersion == direct.currentVersion, "ship matching versions of both addons")
local profile = direct.profile
assert(profile.title == "Skycoat" and profile.category == "interface" and profile.logo == 136014)
assert(profile.locale == "deDE" and profile.refreshLocale and profile.author)

local history = direct.getReleases(nil)
assert(#history == 1, "only the installed release should be included")
assert(history[1].id == direct.currentReleaseId and history[1].version == direct.currentVersion)
assert(history[1].id > 6 and history[1].date, "keep the six pre-release IDs reserved")
assert(#direct.getReleases(6) == 1, "upgrading from the last preview should return the release")
local kinds = {}
for i, release in ipairs(history) do
    assert(#release.lines > 0)
    if release.changes then assert(#release.lines == #release.changes) end
    for j, change in ipairs(release.changes or {}) do
        assert(change.text == release.lines[j] and change.text ~= "")
        kinds[change.type] = true
    end
    local delta = direct.getReleases(release.id)
    assert(#delta == #history - i)
    for j, item in ipairs(delta) do assert(item.id == history[i+j].id and item.id > release.id) end
end
assert(next(kinds), "the release should have categorized changes")
if direct.currentVersion == "1.0.0" then
    assert(direct.currentReleaseId == 7 and kinds.new and kinds.important)
end

-- Skycoat first. Leave other addons' pending registrations intact.
local loadProvider = assert(loadfile("Skycoat/GazetteProvider.lua"))
AddonGazette = nil
local other = {"Other", {}}
AddonGazettePendingV1 = {other}
locale = "frFR"
loadProvider("Skycoat")
assert(AddonGazettePendingV1[1] == other and AddonGazettePendingV1[2][1] == "Skycoat")
local queued = AddonGazettePendingV1[2][2]
assert(queued.profile.locale == "enUS" and queued.profile.description ~= profile.description)
local english = queued.getReleases(nil)
assert(#english == #history and queued.currentReleaseId == direct.currentReleaseId)
for i, entry in ipairs(english) do
    assert(entry.id == history[i].id and entry.version == history[i].version and entry.date == history[i].date)
    assert(entry.lines[1] ~= history[i].lines[1])
end

AddonGazettePendingV1 = nil
exists = false
loadProvider("Skycoat")
assert(not AddonGazettePendingV1)
exists, enabled = true, 0
loadProvider("Skycoat")
assert(not AddonGazettePendingV1)
enabled = 2
local calls = 0
AddonGazette = {apiVersion = 2, Register = function() calls = calls + 1 error("registration failed") end}
loadProvider("Skycoat")
assert(calls == 0 and not AddonGazettePendingV1)
AddonGazette.apiVersion = 1
loadProvider("Skycoat")
assert(calls == 1 and not AddonGazettePendingV1)
AddonGazette = nil
AddonGazettePendingV1 = false
loadProvider("Skycoat")
assert(AddonGazettePendingV1 == false)
AddonGazettePendingV1 = {}
for i = 1, 256 do AddonGazettePendingV1[i] = other end
loadProvider("Skycoat")
assert(#AddonGazettePendingV1 == 256 and AddonGazettePendingV1[256] == other)
AddonGazettePendingV1[8] = nil
loadProvider("Skycoat")
assert(AddonGazettePendingV1[8][1] == "Skycoat" and AddonGazettePendingV1[9] == other)

-- Optional integration with the actual Gazette archive from its repository.
local root = os.getenv("SKYCOAT_GAZETTE_DIR")
if not root then return end
local NS, db = {}, {}
for _, module in ipairs({"Localization", "Database", "Provider", "Archive", "Search"}) do
    assert(loadfile(root.."/AddonGazette/Core/"..module..".lua"))("AddonGazette", NS)
end
local function login(language, skycoatFirst, action)
    locale, AddonGazette, AddonGazettePendingV1 = language, nil, nil
    if skycoatFirst then loadProvider("Skycoat") end
    NS.StartArchive(db)
    if not skycoatFirst then loadProvider("Skycoat") end
    local queue = AddonGazette.GetQueueStatus()
    assert(queue.registered == (skycoatFirst and 1 or 0) and queue.failed == 0)
    local status = AddonGazette.GetStatus("Skycoat")
    assert(status.state == "ready" and status.lastAction == action and not status.warning)
    assert(#NS.Releases("Skycoat") == #history)
    return status
end
local germanChange, englishChange = history[1].changes[1], english[1].changes[1]
local first = login("deDE", true, "imported")
assert(first.importedCount == #history and first.archivedLocale == "deDE")
assert(#NS.Search(germanChange.text, {kind = germanChange.type}) == 1)
assert(not NS.IsSubscribed("Skycoat") and NS.NewsCount() == 0)
NS.SetSubscribed("Skycoat", true)
assert(NS.NewsCount() == 1 and NS.IsUnread("Skycoat", first.current))
NS.SetUnread("Skycoat", first.current, false)
assert(login("deDE", false, "cached").importedCount == 0)
local refreshed = login("enUS", false, "refreshed")
assert(refreshed.refreshedCount == #history and refreshed.archivedLocale == "enUS")
assert(#NS.Search(germanChange.text) == 0 and #NS.Search(englishChange.text, {kind = englishChange.type}) == 1)
assert(login("frFR", true, "cached").archivedLocale == "enUS")
assert(NS.IsSubscribed("Skycoat") and NS.NewsCount() == 0)
