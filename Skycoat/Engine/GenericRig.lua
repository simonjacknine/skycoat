local _,A=...
local textures=A.profileTextures

-- Only the safe layout pass selects a template. Never stretch a circular
-- contact into an ellipse. Ignore sub-pixel rounding from scaled GetRect.
local tolerance=.125
function A.selectGenericProfile(buckets,width,height)
    local best,distance
    for _,profile in ipairs(buckets) do
        if profile.uniform then
            if math.abs(width-height)>=.01 then return end
            local delta=math.abs(width-profile.width)
            if delta<=profile.width*tolerance and (not distance or delta<distance) then
                best,distance=profile,delta
            end
        elseif width>=profile.minWidth and width<=profile.maxWidth and height>=profile.minHeight
            and (not profile.maxHeight or height<=profile.maxHeight) then
            return profile
        end
    end
    return best
end

-- A cold mask must never expose an unmasked square over a circular icon.
local loaded={}
function loaded.failedPath(rig)
    if not rig.mask:IsObjectLoaded() then return rig.path end
    for i=1,rig.endCount do
        if not rig.ends[i]:IsObjectLoaded() then return rig.endPath end
    end
end
function loaded.ready(rig) return not loaded.failedPath(rig) end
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
        rig={frame=frame,regions={},masks={},ends={}}
        view.clip=rig
    end
    view.activeClip=rig
    local frame=rig.frame
    frame:ClearAllPoints()
    if spec.left then
        frame:SetPoint("TOPLEFT",view.frame,"TOPLEFT",spec.left,spec.top)
        frame:SetPoint("BOTTOMRIGHT",view.frame,spec.vertical and "BOTTOMRIGHT" or "TOPRIGHT",-spec.right,spec.bottom)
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
        rig.endCount,rig.endPath=0,spec.shoulderMask
        if spec.shoulders then
            -- Sample rows 2..29 of the first 32-texel lane. MaskTexture
            -- uses anchors instead of custom UVs on the Forever client.
            for i,layer in ipairs(spec.shoulders) do
                local cap=rig.ends[i] or view.frame:CreateMaskTexture()
                rig.ends[i],rig.endCount=cap,i
                cap:ClearAllPoints()
                cap:SetPoint(layer.relativePoint,view.frame,layer.relativePoint,
                    layer.x,layer.y+layer.height*30/28)
                cap:SetSize(47,layer.height*512/28)
                assert(textures.assign(cap,rig.endPath,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE"),
                    "failed to assign generic shoulder mask")
            end
        end
        if textures.supported(mask) and textures.wait(rig,loaded) then rig.waiting={} end
    end
    frame:Show()
end

-- A pooled material can swap its front and back while it is visible.
-- Remember the regions themselves so release is independent of swap order.
function A.maskGenericRow(rig,row,layer)
    if rig.waiting then
        rig.waiting[#rig.waiting+1]=row
        row.slotHidden=true
    end
    if layer.waitForShoulders then return end
    local mask=layer.shoulder and rig.ends[layer.shoulder] or rig.mask
    local function attach(plane)
        assert(plane.texture.RemoveMaskTexture,"generic mask removal unavailable")
        plane.texture:AddMaskTexture(mask)
        local i=#rig.regions+1
        rig.regions[i],rig.masks[i]=plane.texture,mask
    end
    attach(row)
    if row.mix then attach(row.mix) end
    -- Synchronous clients have a wet overlay without a second sand buffer.
    if layer.class=="sand" and row.wash then attach(row.wash) end
    if row.dune then attach(row.dune); attach(row.dune.wash) end
    if row.canFall then attach(row.flight) end
end

function A.releaseGenericClip(view)
    local rig=view.activeClip
    if rig.masked then
        textures.cancel(rig)
        rig.waiting,rig.slot,rig.repaint=nil,nil,nil
        for i=#rig.regions,1,-1 do
            rig.regions[i]:RemoveMaskTexture(rig.masks[i])
            rig.regions[i],rig.masks[i]=nil,nil
        end
        rig.masked,rig.path,rig.endCount,rig.endPath=nil,nil,nil,nil
    end
    rig.frame:Hide()
    view.activeClip=nil
end
