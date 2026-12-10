local C=dofile("tests/client.lua")
local units=dofile("tests/unit_fixture.lua")(C)
local bar=dofile("tests/action_fixture.lua")(C)
local A=C.load()
local R=A.runtime
local keys={"tracker","target","actionbar"}
local labels={minimap="minimap",player="spieler",tracker="tracker",target="ziel",actionbar="aktionsleiste"}

local function textures(edge)
    local rows={}
    for family,group in pairs(edge.pool) do
        for i,r in pairs(group) do
            if r.shown then
                rows[#rows+1]=("%s/%d/%s/%.6f/%.6f/%.6f/%.6f/%.6f/%.6f/%.6f"):format(
                    family,i,r.asset,r.x,r.y,r.w,r.h,r.nx,r.ny,r.alpha)
            end
        end
    end
    table.sort(rows)
    return table.concat(rows,"\n")
end
local function bankArea(edge)
    local sum=0
    for _,r in pairs(edge.pool.bank) do if r.shown then sum=sum+r.w*r.h end end
    return sum
end
local function visibility(key,except)
    for _,k in ipairs({"minimap","player"}) do
        assert(A.weatherTargets[k] and not R.edges[k].active and not A.profileRenderer:isBound(k),k)
    end
    assert(not R.surfaces.minimap.active)
    for _,k in ipairs(keys) do
        local expected=except and k~=key or not except and k==key
        assert(R.edges[k].frame:IsVisible()==expected,k)
    end
end

C.command("seed 1729")
C.command("test nacht schnee stark")
C.run(19)
local state=R.sim
local mass,shape,episode=state.snow,state.sites.snow[1].shape,state.episode
for _,k in ipairs(keys) do
    local e=R.edges[k]
    assert(e.active and e.frame.anchor==e.geom.anchor and e.frame:GetParent()==UIParent)
    assert(e.frame.mouse==false and e.frame.wheel==false and e.frame.strata=="BACKGROUND")
    C.command("effekt leicht"); local low=bankArea(e)
    C.command("effekt mittel"); local medium=bankArea(e)
    C.command("effekt stark"); local high=bankArea(e)
    assert(medium>low and high>medium and low>0,k)
    local before=textures(e)
    C.command("modul "..labels[k].." aus"); visibility(k,true)
    C.command("modul "..labels[k].." an")
    assert(e.active and textures(e)==before,k)
end
for _,k in ipairs({"minimap","player"}) do
    C.command("modul "..labels[k].." aus")
    assert(not SkycoatDB[k]); visibility(nil,true)
    C.command("modul "..labels[k].." an")
    assert(SkycoatDB[k]); visibility(nil,true)
end
local stable=textures(R.edges.target)
local horizontal=textures(R.edges.actionbar)
bar.layout{rows=2}
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
assert(horizontal~=textures(R.edges.actionbar) and stable==textures(R.edges.target))
bar.layout{horizontal=false,count=6,rows=1}
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
assert(R.edges.actionbar.geom.height>R.edges.actionbar.geom.width*3)
units.scale("target",1.3); units.move("target",640,775)
C.layout("UI_SCALE_CHANGED")
assert(R.edges.target.frame.scale==1.3 and textures(R.edges.target)==stable)
assert(R.sim==state and state.snow==mass and state.sites.snow[1].shape==shape and state.episode==episode)

C.unitTargetExists=false; C.event("PLAYER_TARGET_CHANGED"); visibility("target",true)
C.unitTargetExists=true; C.layout("PLAYER_TARGET_CHANGED"); assert(R.edges.target.active)
C.combat=true; C.event("PLAYER_REGEN_DISABLED"); visibility(nil,true)
C.combat=false; C.event("PLAYER_REGEN_ENABLED"); visibility(nil,true)
C.command("aus"); visibility(nil,false)
C.command("an"); visibility(nil,true)

C.command("loop")
local seam={}
for _,k in ipairs(keys) do seam[k]=textures(R.edges[k]); assert(#seam[k]>0) end
for cycle=1,2 do
    C.run(5,cycle*20)
    for _,k in ipairs(keys) do assert(textures(R.edges[k])==seam[k],k) end
end
C.command("lang"); assert(R.mode=="lang")
for _,sample in ipairs({{1,"rain"},{25,"clear"},{35,"snow"},{61,"clear"},{75,"fog"},{87,"sand"},{94,"rain"}}) do
    local m,k,n,g=A.longScene(sample[1])
    local m2,k2,n2,g2=A.longScene(sample[1]+96)
    assert(k==sample[2] and k2==k and m2==m and n2==n and g2==g)
end
C.command("live")
assert(R.mode=="live" and R.real and R.live.kind=="clear")
print("Modulsichtbarkeit, getrennte Effektstärken, Layoutwechsel, Zustandserhalt und GIF-Naht geprüft.")
