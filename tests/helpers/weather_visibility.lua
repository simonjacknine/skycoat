-- Independently specify the effects expected on each surface. Inspect
-- live playback textures, including opacity and animation state, rather
-- than accepting a definition, a binding or any visible region as proof.
local matrix={}
local sets={
    full="snow ice rain sand sandstorm wind fog",
    rim="snow ice rain sand sandstorm fog",
    utility="snow rain fog",
}
local scenes={
    {"night snow","snow","ice","icicle","icefringe","snowfall"},
    {"day rain","rain"},
    {"day sandstorm","sand","sandstorm"},
    {"day wind","wind"},
    {"day fog","fog"},
}

-- The simulated client's SetTexture accepts any path. Only count files that
-- actually exist in this installation, including when testing a clean ZIP.
local verified={}
local function checkMedia(source)
    if verified[source] then return end
    local path=source:gsub("\\","/"):match("^Interface/AddOns/(Skycoat[^/]*/Media/.+)$")
    if not path then return end
    local file=assert(io.open(path,"rb"),"missing weather texture: "..path)
    local size=file:seek("end")
    file:close()
    assert(size and size>0,"empty weather texture: "..path)
    verified[source]=true
end

local function visible(row,id)
    local t=row.texture
    -- A falling grain alone cannot stand in for the airborne storm.
    if id=="sandstorm" and row.loop and row.loop.support then return false end
    -- WoW advances native loops without OnUpdate. Deliver the loop
    -- boundary for a seeded rest and require a visible texture after it.
    local group=row.repeatGroup
    if row.shown and row.motion and row.motion.rest and group and group.playing then
        group.scripts.OnLoop(group)
    end
    local active=row.shown and t.shown and t.sourcePath and t.alpha>0 and t.owner:IsVisible()
        and t.owner:GetEffectiveAlpha()>0 and (not row.loop or row.repeatGroup.playing)
    if active then checkMedia(t.sourcePath) end
    return active
end
function matrix.visible(a,key,id)
    local view=a.profileRenderer:boundPlayback(key)
    if view then
        for _,row in ipairs(view.classes[id] or {}) do
            if visible(row,id) then return true end
        end
    end
    return false
end

function matrix.check(c,a,expected)
    local driver=a.profileRenderer
    local missing,checks={},{}
    for key,spec in pairs(expected) do
        local wanted={}
        for id in (sets[spec] or spec):gmatch("%S+") do wanted[id]=true end
        assert(next(wanted),"empty weather expectation for "..key)
        checks[key]=wanted
    end
    for _,scene in ipairs(scenes) do
        c.command("test "..scene[1].." heavy")
        if scene[2]=="snow" then c.command("temperature cold") end
        c.run(10,20)
        for key,wanted in pairs(checks) do
            for i=2,#scene do
                local id=scene[i]
                if wanted[id] and not matrix.visible(a,key,id) then
                    missing[#missing+1]=key.."/"..id.." ("..(driver:boundLayout(key) or "unbound")..")"
                end
                wanted[id]=nil
            end
        end
    end
    for key,wanted in pairs(checks) do
        assert(not next(wanted),key.." unknown class "..tostring(next(wanted)))
    end
    table.sort(missing)
    assert(#missing==0,"missing visible weather: "..table.concat(missing,", "))
end
return matrix
