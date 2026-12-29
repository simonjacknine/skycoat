-- Only called by the safe layout pass. The first matching bucket already
-- contains fixed-size art. The client crops the center between two anchors.
local _,A=...
local textures=A.profileTextures
function A.selectGenericProfile(buckets,width,height)
    for _,profile in ipairs(buckets) do
        if profile.exact then
            -- A scaled GetRect can differ from its authored size by a few ULPs.
            if math.abs(width-profile.width)<.01 and math.abs(height-profile.height)<.01 then
                return profile
            end
        elseif width>=profile.minWidth and width<=profile.maxWidth and height>=profile.minHeight then
            return profile
        end
    end
end

-- A cold mask must never expose an unmasked square over a circular icon.
local loaded={}
function loaded.ready(rig) return rig.mask:IsObjectLoaded() end
function loaded.publish(rig)
    for _,row in ipairs(rig.waiting) do row.slotHidden=nil end
    local slot=rig.slot
    if slot and not slot.suspended and slot.player.activeClip==rig then
        rig.repaint(slot,slot.player.classes)
    end
    rig.waiting,rig.slot,rig.repaint=nil,nil,nil
end
function loaded.expired(rig)
    -- Remain gated until the next binding. No invisible clocks keep running.
    rig.waiting,rig.slot,rig.repaint=nil,nil,nil
end

function A.bindGenericClip(view,spec)
    local rig=view.clip
    if not rig then
        local frame=CreateFrame("Frame",nil,view.frame)
        frame:EnableMouse(false)
        frame:EnableMouseWheel(false)
        frame:SetClipsChildren(true)
        if A.ownedFrames then A.ownedFrames[frame]=true end
        rig={frame=frame,regions={}}
        view.clip=rig
    end
    view.activeClip=rig
    local frame=rig.frame
    frame:ClearAllPoints()
    if spec.left then
        frame:SetPoint("TOPLEFT",view.frame,"TOPLEFT",spec.left,spec.top)
        frame:SetPoint("BOTTOMRIGHT",view.frame,"TOPRIGHT",-spec.right,spec.bottom)
    else
        frame:SetAllPoints(view.frame)
    end
    if spec.mask then
        local mask=rig.mask or frame:CreateMaskTexture()
        rig.mask=mask
        mask:ClearAllPoints()
        if spec.maskTop then
            mask:SetPoint("TOPLEFT",frame,"TOPLEFT",0,spec.maskTop)
            mask:SetPoint("BOTTOMRIGHT",frame,"TOPRIGHT",0,spec.maskBottom)
        else
            mask:SetAllPoints(frame)
        end
        rig.masked=true
        rig.path=spec.mask
        assert(textures.assign(mask,spec.mask,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE"),
            "failed to assign generic mask")
        if textures.supported(mask) and textures.wait(rig,loaded) then rig.waiting={} end
    end
    frame:Show()
end

-- A pooled material can swap its front and back while it is visible.
-- Remember the regions themselves so release is independent of swap order.
function A.maskGenericRow(rig,row,class)
    local function attach(plane)
        assert(plane.texture.RemoveMaskTexture,"generic mask removal unavailable")
        plane.texture:AddMaskTexture(rig.mask)
        rig.regions[#rig.regions+1]=plane.texture
    end
    if rig.waiting then
        rig.waiting[#rig.waiting+1]=row
        row.slotHidden=true
    end
    attach(row)
    if row.mix then attach(row.mix) end
    -- Synchronous clients have a wet overlay without a second sand buffer.
    if class=="sand" and row.wash then attach(row.wash) end
    if row.dune then attach(row.dune); attach(row.dune.wash) end
    if row.canFall then attach(row.flight) end
end

function A.releaseGenericClip(view)
    local rig=view.activeClip
    if rig.masked then
        textures.cancel(rig)
        rig.waiting,rig.slot,rig.repaint=nil,nil,nil
        for i=#rig.regions,1,-1 do
            rig.regions[i]:RemoveMaskTexture(rig.mask)
            rig.regions[i]=nil
        end
        rig.masked,rig.path=nil,nil
    end
    rig.frame:Hide()
    view.activeClip=nil
end
