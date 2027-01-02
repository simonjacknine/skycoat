-- Exercise the offline solver without a FlareUI checkout.
local C=dofile("tests/client.lua")
local frame=dofile("dev/flareui/regions.lua")(C)
local function check(region,x,top,width,height)
    local l,b,w,h=region:GetRect()
    local function near(a,r) return math.abs(a-r)<.00001 end
    assert(near(l,x) and near(b+h,top) and near(w,width) and near(h,height),
        table.concat({l,b+h,w,h}," "))
end
for _,scale in ipairs({.75,1}) do
    UIParent.scale=scale
    local holder=frame(UIParent,260,350,120,40)
    local head=frame(holder)
    head:SetPoint("TOPLEFT",8,-3)
    head:SetPoint("TOPRIGHT",-8,-3)
    head:SetHeight(27)
    check(head,128,957,244,27)
    local list=frame(holder)
    list:SetPoint("TOPLEFT",holder,"TOPLEFT",0,-40)
    list:SetPoint("RIGHT",holder,"RIGHT",0,0)
    list:SetHeight(296)
    check(list,120,920,260,296)
    holder:SetWidth(500)
    check(head,128,957,484,27)
    local a,b=frame(head,14,14),frame(head,14,14)
    a:SetPoint("RIGHT")
    b:SetPoint("RIGHT",a,"LEFT",-4,0)
    check(b,580,950.5,14,14)
    local overlay=frame(holder,nil,nil,nil,nil,2)
    overlay:SetAllPoints()
    check(overlay,60,480,250,175)
    assert(overlay:GetEffectiveScale()==scale*2)
    holder:ClearAllPoints()
    holder:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",120,20)
    holder:SetHeight(190)
    check(head,128,207,484,27)
    holder:Hide()
    assert(not head:IsVisible() and head:IsShown())
end
