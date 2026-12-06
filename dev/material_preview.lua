-- Input to a private, simulated client. The TOC, slash command, frame driver
-- and renderer are the ones from the installable addon.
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
local simulation,cx,cy
local elapsed=0
local function smooth(v) return A.smooth(math.max(0,math.min(1,v))) end

function P.prepare(seed,brush)
    assert(not SkycoatDB.wischen)
    P.layout(0,"contour")
    C.command("seed "..seed)
    C.command("effekt stark")
    if brush then C.command("wischen an") end
    C.command("material")
    simulation=R.sim
    assert(R.mode=="material" and simulation~=R.real and simulation.seed==seed)
    assert(A.period.material==128 and SkycoatDB.wischen==brush)
    assert(not SkycoatDB.reduced)
end

-- A single recorded gesture crosses the actual lee deposit over the last
-- button. Its waypoints are fixed when the pointer first approaches the bar.
-- The film cannot call any of the material, brush or particle methods.
local function pointer(t)
    if t<51 then mouseX,mouseY=0,0; return end
    if not cx then
        local edge=R.edges.actionbar
        local d=assert(edge.pool.sandDrift[2])
        assert(d.shown and d.t.shown and d.ny==1 and simulation.windX>0)
        local anchor=edge.geom.anchor
        local x,y=anchor:GetCenter()
        local k=anchor:GetEffectiveScale()
        cx=(x+d.x)*k
        cy=P.height-(y+d.y-d.ny*d.h/6)*k
    end
    local contact=smooth((t-53.55)/1.85)
    local approach=smooth((t-51.2)/1.65)
    local lift=smooth((t-55.4)/.95)
    local leave=smooth((t-56.35)/1.35)
    mouseX=cx-35+52*contact+9*lift
    local y=cy-3*(1-contact)-26*(1-approach)-32*lift-42*leave
    mouseY=P.height-y
end
function P.step(dt)
    elapsed=elapsed+dt
    pointer(elapsed)
    C.advance(dt)
end
function P.pointer()
    if elapsed>=51 and elapsed<58 then return mouseX,P.height-mouseY end
end
function P.state(t)
    assert(R.mode=="material" and R.sim==simulation and math.abs(R.play-t)<.00001)
    local minute,kind,level,_,day,air,place=A.materialScene(t)
    assert(minute==720 and day)
    return place,kind,level or 0,air,simulation.surfaceC or air
end

-- Inspect the issued texture quads on one edge in screen coordinates. Their
-- face, normal, asset, route slot and flight serial belong to the real draw.
function P.observations(key,families)
    local rows={}
    local edge=R.edges[key]
    local anchor=edge.geom.anchor
    local x,y=anchor:GetCenter()
    local k=anchor:GetEffectiveScale()
    for family,bucket in pairs(edge.pool) do
        for slot,r in pairs(bucket) do
            if families[family] or families[r.asset] then
                if r.shown and r.t.shown and r.alpha>.012 then
                    assert(A.edgeClear(edge.geom,r.x,r.y,r.nx,r.ny,r.w/2,r.h/2))
                    rows[#rows+1]=("%s %s %d %d %d %d %.3f %.3f %.3f %.3f %.4f %.5f %.5f"):format(
                        family,r.asset,slot,r.flight or -1,r.routeID or -1,r.parcelSerial or -1,
                        (x+r.x)*k,P.height-(y+r.y)*k,
                        r.w*k,r.h*k,r.alpha,r.nx,-r.ny)
                end
            end
        end
    end
    return table.concat(rows,"\n")
end

-- Diagnostic control images omit the requested issued regions for exactly
-- one read. Animation always records the complete, untouched draw list.
local original=P.regions
local omitted,serial
function P.omit(families,parcelSerial) omitted,serial=families,parcelSerial end
function P.regions(key,layer)
    if not omitted or layer~=true then return original(key,layer) end
    local hidden={}
    for family,bucket in pairs(R.edges[key].pool) do
        for _,r in pairs(bucket) do
            if (omitted[family] or omitted[r.asset]) and (not serial or r.parcelSerial==serial)
                and r.shown and r.t.shown then
                hidden[#hidden+1]=r.t
                r.t.shown=false
            end
        end
    end
    local ok,rows=pcall(original,key,layer)
    for _,tex in ipairs(hidden) do tex.shown=true end
    assert(ok,rows)
    return rows
end
return P
