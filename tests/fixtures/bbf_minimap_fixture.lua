-- BBF Forever Classic minimap and its independently scaled zone title.
return function(C)
    local stats={reads=0}
    local function anchor(region,...)
        region.points={...}
        function region:GetNumPoints() return #self.points end
        function region:GetPoint(i)
            stats.reads=stats.reads+1
            return unpack(self.points[i or 1])
        end
        function region:SetShown(on) self.visible=on end
    end
    local container,zone=MinimapCluster.MinimapContainer,MinimapCluster.ZoneTextButton
    if not zone then
        zone=C.native(MinimapCluster,"Button",250,395,156,12)
        MinimapCluster.ZoneTextButton=zone
        zone.StateTexture=C.native(zone,"Texture",250,395,152,23)
        MinimapZoneText=C.native(zone,"FontString",250,395,140,12)
    end
    local compass,underlay=MinimapCompassTexture,MinimapCompassTextureUnderlay
    local function border(parent,w,h,l,r,t,b)
        local region=C.native(parent,"Texture",parent.x,parent.y,w,h)
        region.file,region.uv=136468,{l,t,l,b,r,t,r,b}
        function region:GetTextureFileID() return self.file end
        function region:SetTexture(file) self.file=file end
        function region:GetTexCoord() return unpack(self.uv) end
        function region:GetNumMaskTextures() return self.mask and 1 or 0 end
        function region:GetVertexOffset() return 0,0 end
        return region
    end
    local skin=C.native(Minimap,"Frame",250,250,192,192)
    skin.scale=Minimap:GetWidth()/140
    anchor(skin,{"CENTER",Minimap,"CENTER",0,0})
    local ring=border(skin,192,192,.25,1,.125,.875)
    ring.x,ring.y=skin.x-8,skin.y-24
    anchor(ring,{"TOPLEFT",skin,"TOPLEFT",-8,-24},{"BOTTOMRIGHT",skin,"BOTTOMRIGHT",-8,-24})
    local moving=C.native(skin,"Frame",250,250,192,192)
    moving.visible=false
    compass.parent,underlay.parent=moving,C.native(UIParent,"Frame",0,0,1,1)
    compass.atlas=nil
    local title=C.native(container,"Frame",250,395,176,28)
    title.scale=skin.scale*.8
    anchor(title,{"BOTTOM",container,"CENTER",0,90})
    local header=border(title,176,28,.3125,1,0,.109375)
    anchor(header,{"BOTTOM",title,"BOTTOM",0,0})
    zone.parent,zone.w,zone.h=title,156,12
    zone.StateTexture.parent=underlay.parent
    anchor(zone,{"CENTER",header,"CENTER",0,0})
    MinimapZoneText.w=140
    anchor(MinimapZoneText,{"CENTER",zone,"CENTER",0,1})
    BBF={classicMinimapTextures={ring},classicMinimapHeader=header}
    function BBF.ClassicMinimap() BBF.classicMinimapTextures={ring} end
    return skin,ring,title,header,moving,stats
end
