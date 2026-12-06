-- The capture supplies a mouse position in physical, bottom-origin pixels.
-- The actual addon's OnUpdate polls it and owns every change to material.
local mouseX,mouseY=0,0
function GetCursorPosition() return mouseX,mouseY end
function IsMouseButtonDown() return false end
function IsMouselooking() return false end
function GetCursorInfo() end
function GetMouseFoci()
    for _,button in ipairs(MainActionBar and MainActionBar.actionButtons or {}) do
        local x,y,w,h=button:GetRect()
        local k=button:GetEffectiveScale()
        if button:IsVisible() and x*k<=mouseX and mouseX<=(x+w)*k
            and y*k<=mouseY and mouseY<=(y+h)*k then return {button} end
    end
    return {UIParent}
end

local P=dofile("dev/preview_scene.lua")
local C,A=P.C,P.A
local R=A.runtime
local scenes={
    snow={weather="schnee",climate="temperatur kalt",seconds=24,rest=5,field="bank",family="cornice",direction=1},
    water={weather="regen",climate="temperatur mild",seconds=20,rest=3,field="pool",family="basin",direction=-1},
    sand={weather="sandsturm",climate="klima Tanaris",seconds=28,rest=5,field="drift",family="sandDrift",direction=1},
}
local current,centerX,centerY,normalY,clock
local function smooth(x)
    x=math.max(0,math.min(1,x))
    return x*x*(3-2*x)
end
local function cursorAt(t)
    local q=smooth((t-1.6)/3)
    local x=centerX+current.direction*(80*q-40)
    -- Enter along the edge, touch the deposit near its base, then lift away
    -- into the exterior of the frame. The first and last positions are held.
    local lift=2.2*(1-smooth(q/.35))+10*smooth((q-.50)/.50)
    local y=centerY+normalY*lift
    mouseX,mouseY=x,P.height-y
end
function P.prepare(name,enabled)
    current=assert(scenes[name])
    assert(not SkycoatDB.wischen,"the independent comparison starts with the shipped defaults")
    P.layout(0,"contour")
    C.command("seed 1729")
    C.command("effekt stark")
    C.command("test 09:00 "..current.weather.." stark")
    C.command(current.climate)
    C.run(current.seconds,20)
    C.command("wetter klar")
    C.run(current.rest,20)
    local edge=R.edges.actionbar
    local sprite=assert(edge.pool[current.family][1])
    assert(R.mode=="test" and R.manual.kind=="clear" and sprite.shown and sprite.t.shown)
    local anchor=edge.geom.anchor
    local ax,ay=anchor:GetCenter()
    local k=anchor:GetEffectiveScale()
    centerX=(ax+sprite.x)*k
    -- This is the inner third of the actual rendered deposit, in screen
    -- coordinates. The camera and the gesture are pinned to this first frame.
    centerY=P.height-(ay+sprite.y-sprite.ny*sprite.h/6)*k
    normalY=-sprite.ny
    assert(math.abs(normalY)==1 and R.sim.runoff.actionbar[1][current.field]>.2)
    clock=0
    cursorAt(0)
    C.command(enabled and "wischen an" or "wischen aus")
    assert(SkycoatDB.wischen==enabled)
    return centerX,centerY,normalY
end
function P.step(dt)
    clock=clock+dt
    cursorAt(clock)
    C.advance(dt)
end
function P.readout()
    local x,y=GetCursorPosition()
    local edge=R.edges.actionbar
    local emitted={}
    for _,sprite in pairs(edge.pool.brushSpray or {}) do
        if sprite.shown and sprite.t.shown and sprite.alpha>.015 then
            assert(A.edgeClear(edge.geom,sprite.x,sprite.y,sprite.nx,sprite.ny,sprite.w/2,sprite.h/2))
            emitted[#emitted+1]=sprite.asset
        end
    end
    return x,P.height-y,R.sim.runoff.actionbar[1][current.field],table.concat(emitted," ")
end

-- Re-read one issued draw list for pixel verification. The film always uses
-- the complete list. Only the diagnostic read hides these exact mock regions.
local capturedRegions=P.regions
function P.withoutSpray(key,layer)
    if key~="actionbar" or layer~=true then return capturedRegions(key,layer) end
    local masked={}
    for _,sprite in pairs(R.edges.actionbar.pool.brushSpray or {}) do
        if sprite.t.shown then
            masked[#masked+1]=sprite.t
            sprite.t.shown=false
        end
    end
    local ok,rows=pcall(capturedRegions,key,layer)
    for _,texture in ipairs(masked) do texture.shown=true end
    assert(ok,rows)
    return rows
end
return P
