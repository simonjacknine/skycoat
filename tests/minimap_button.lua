local C = dofile("tests/client.lua")
local map = Minimap
local sizeHook, hookCount = nil, 0
function map:HookScript(event, hook)
    assert(event == "OnSizeChanged")
    sizeHook, hookCount = hook, hookCount + 1
end
Minimap = nil
SkycoatDB = {effekt = 2}
local A = C.load()
local db = SkycoatDB
assert(db.minimapIcon and not C.minimapButton)
Minimap = map
C.event("ADDON_LOADED", "Blizzard_Minimap")
local button = assert(C.minimapButton)
local function fire(script, ...)
    button.scripts[script](button, ...)
end
local function close(a,b) return math.abs(a-b) < .00001 end
assert(button == SkycoatMinimapButton and button:IsVisible() and button:GetParent() == map)
assert(button:GetFrameLevel() > map:GetFrameLevel() and not button.scripts.OnUpdate)
assert(#button.clicks == 1 and button.clicks[1] == "LeftButtonUp")
assert(#button.dragButtons == 1 and button.dragButtons[1] == "LeftButton")
assert(button.passThrough[1] == "RightButton" and button.passThrough[2] == "MiddleButton")
assert(button.textures[1].masks[1] == button.masks[1] and button.textures[2].atlas)
local iconPath = assert(button.icon.path)
assert(iconPath:match("^Interface\\AddOns\\Skycoat\\Media\\") and not button.icon.uv)
for _, addon in ipairs({"Skycoat", "Skycoat_Palettes"}) do
    local toc = assert(io.open(addon .. "/" .. addon .. ".toc"))
    local metadata = toc:read("*a")
    toc:close()
    assert(metadata:match("\n## IconTexture: ([^\r\n]+)") == iconPath, addon)
end
for _, zoom in ipairs({map.ZoomIn, map.ZoomOut}) do
    local x, y = button:GetCenter()
    local zx, zy = zoom:GetCenter()
    assert(math.abs(x-zx) > (button.w+zoom.w)/2 or math.abs(y-zy) > (button.h+zoom.h)/2)
end
fire("OnEnter")
assert(GameTooltip:IsOwned(button) and GameTooltip.shown and GameTooltip.lines[1] == "Skycoat")
-- Another owner can claim the shared tooltip before OnLeave.
GameTooltip:SetOwner(map, "ANCHOR_LEFT")
fire("OnLeave")
assert(GameTooltip:IsOwned(map) and GameTooltip.shown)
fire("OnEnter")
fire("OnLeave")
assert(not GameTooltip.shown)

fire("OnClick", "RightButton")
assert(#C.settings.opened == 0)
fire("OnClick", "LeftButton")
assert(C.settings.current.registered and C.settings.current.name == "Skycoat")

local cursorX, cursorY
function GetCursorPosition() return cursorX, cursorY end
local function cursor(dx, dy)
    local cx, cy = map:GetCenter()
    local scale = map:GetEffectiveScale()
    cursorX, cursorY = (cx+dx)*scale, (cy+dy)*scale
end
map.scale = .75
cursor(-90, 90)
fire("OnMouseDown", "LeftButton"); fire("OnDragStart")
assert(close(db.minimapIconAngle, 135) and button.scripts.OnUpdate)
cursor(-90, -90); fire("OnUpdate")
assert(close(db.minimapIconAngle, 225))
cursor(0, 0); fire("OnDragStop")
assert(close(db.minimapIconAngle, 225) and not button.scripts.OnUpdate)
fire("OnClick", "LeftButton")
assert(#C.settings.opened == 1, "releasing a drag must not open settings")
fire("OnMouseDown", "LeftButton"); fire("OnClick", "LeftButton")
assert(#C.settings.opened == 2)

local rx, ry = map.w/2+3, map.h/2+3
local function shape(name)
    GetMinimapShape = function() return name end
    C.layout("EDIT_MODE_LAYOUTS_UPDATED")
    return button.x, button.y
end
local x, y = shape("SQUARE")
assert(close(x,-rx) and close(y,-ry))
x, y = shape("SIDE-LEFT")
assert(close(x,-rx/math.sqrt(2)) and close(y,-ry/math.sqrt(2)))
x, y = shape("SIDE-RIGHT")
assert(close(x,-rx) and close(y,-ry))
x, y = shape("UNKNOWN")
assert(close(x,-rx/math.sqrt(2)) and close(y,-ry/math.sqrt(2)))
map.w, map.h = 240, 180
rx, ry = map.w/2+3, map.h/2+3
A.syncMinimapButtonSize()
assert(close(button.x,-rx/math.sqrt(2)) and close(button.y,-ry/math.sqrt(2)))
cursor(rx, ry)
fire("OnDragStart"); fire("OnDragStop")
assert(close(db.minimapIconAngle,45) and close(button.x,rx/math.sqrt(2)) and close(button.y,ry/math.sqrt(2)))

fire("OnDragStart")
C.settings.select("minimapIcon", false)
assert(not db.minimapIcon and not button:IsShown() and not button.scripts.OnUpdate)
C.command("modul minimap aus")
C.command("symbol an")
assert(db.minimapIcon and not db.minimap and C.minimapButton == button and button:IsVisible())
local savedX, savedY = button.x, button.y
C.event("PLAYER_LOGIN"); C.event("PLAYER_ENTERING_WORLD"); C.layout("UI_SCALE_CHANGED")
assert(C.minimapButton == button and close(button.x,savedX) and close(button.y,savedY))
assert(hookCount == 0, "Skycoat must not hook native minimap layout scripts")

-- A drawer can reparent, re-anchor, lift, hide, or replace a button's scripts.
-- Repeated login, layout and combat events must respect its ownership.
local drawer = C.native(UIParent, "Frame", 400, 400, 80, 80)
button:SetParent(drawer)
button:SetPoint("CENTER", drawer, "CENTER", -12, 4)
button:SetFrameLevel(40)
button:Hide()
C.event("PLAYER_REGEN_ENABLED"); C.layout("EDIT_MODE_LAYOUTS_UPDATED")
A.syncMinimapButtonSize()
assert(button:GetParent() == drawer and button.anchor == drawer and button.x == -12 and button.y == 4)
assert(button:GetFrameLevel() == 40 and not button:IsShown())
button:Show()
fire("OnEnter"); assert(#GameTooltip.lines == 2)
local drawerTick = function() end
button:SetScript("OnUpdate", drawerTick)
fire("OnDragStart"); fire("OnDragStop"); fire("OnClick","LeftButton")
assert(button.x == -12 and button.scripts.OnUpdate == drawerTick and #C.settings.opened == 3)
C.command("symbol aus")
assert(not button:IsShown() and button.scripts.OnUpdate == drawerTick)
C.command("symbol an")
assert(button:IsShown() and button:GetParent() == drawer and button:GetFrameLevel() == 40)
button:SetScript("OnUpdate", nil)
button:SetParent(map)
C.layout("UI_SCALE_CHANGED")
assert(button.anchor == map and close(button.x,savedX) and close(button.y,savedY))
-- A replaced minimap, unlike a collector, really should acquire the button.
Minimap = C.native(map:GetParent(), "Minimap", 300, 300, 180, 180)
A.updateMinimapButton(db, function() end)
assert(button:GetParent() == Minimap and button.anchor == Minimap and close(button.x,93/math.sqrt(2)))
A.syncMinimapButtonSize()
assert(close(button.x,93/math.sqrt(2)))

-- Reconstruct the client while keeping the saved account settings.
C = dofile("tests/client.lua")
A = C.load()
button = assert(C.minimapButton)
assert(button:IsVisible() and close(db.minimapIconAngle,45))
assert(close(button.x,(Minimap.w/2+3)/math.sqrt(2)) and not button.scripts.OnUpdate)
db.minimapIconAngle = "corrupt"
C.layout("UI_SCALE_CHANGED")
assert(button.x > 0 and button.y < 0 and button:IsVisible())
print("Minimap-Symbol, Optionen, Tooltip, Eingaben, Kartenformen, Skalierung und gespeicherter Winkel geprüft.")
