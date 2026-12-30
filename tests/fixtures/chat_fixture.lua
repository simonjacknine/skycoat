-- Native chat regions only. Content reads and UI enumeration are forbidden.
return function(C)
    local reads={content=0,geometry=0}
    local function noContent()
        reads.content=reads.content+1
        error("accessed chat content or enumerated UI")
    end
    local function region(parent,kind)
        local r=C.native(parent,kind,0,0,1,1)
        local rect=r.GetRect
        function r:GetRect() reads.geometry=reads.geometry+1; return rect(self) end
        r.GetChildren,r.GetRegions,r.GetText,r.GetMessageInfo=noContent,noContent,noContent,noContent
        r.hooks={}
        function r:HookScript(event,fn)
            assert(not self.hooks[event],"duplicate "..event)
            self.hooks[event]=fn
        end
        function r:fire(event) if self.hooks[event] then self.hooks[event](self) end end
        function r:HasScript(event)
            return self.objectType~="Texture" and (event=="OnShow" or event=="OnHide" or event=="OnSizeChanged"
                or self.objectType=="EditBox" and (event=="OnEditFocusGained" or event=="OnEditFocusLost"))
        end
        function r:SetAlpha(a) self.alpha=a end
        return r
    end
    function hooksecurefunc(object,method,listener)
        if type(object)=="string" then return end
        local original=object[method]
        object[method]=function(...) original(...); listener(...) end
    end
    local function bounds(r,x,y,w,h) r.x,r.y,r.w,r.h=x+w/2,y+h/2,w,h end
    GENERAL_CHAT_DOCK=region(UIParent,"Frame")
    GeneralDockManager=GENERAL_CHAT_DOCK
    GENERAL_CHAT_DOCK.overflowButton=region(GENERAL_CHAT_DOCK,"Button")
    GENERAL_CHAT_DOCK.overflowButton.list=region(GENERAL_CHAT_DOCK.overflowButton,"Frame")
    GENERAL_CHAT_DOCK.overflowButton.list.visible=false
    function FCFDock_GetSelectedWindow(dock) return dock.selected end
    local function fixture(id,docked)
        local name="ChatFrame"..id
        local f=region(UIParent,"ScrollingMessageFrame")
        f.GetID=function() return id end
        f.GetName=function() return name end
        if docked then f.isDocked,f.dock=1,GENERAL_CHAT_DOCK end
        _G[name]=f
        f.Background=region(f,"Texture")
        local topCorner,bottomCorner=region(f,"Texture"),region(f,"Texture")
        _G[name.."TopRightTexture"],_G[name.."BottomRightTexture"]=topCorner,bottomCorner
        f.Background.points={{"TOPLEFT",f,"TOPLEFT",-2,3},{"TOPRIGHT",f,"TOPRIGHT",15,3},
            {"BOTTOMLEFT",f,"BOTTOMLEFT",-2,-6},{"BOTTOMRIGHT",f,"BOTTOMRIGHT",15,-6}}
        topCorner.points={{"TOPRIGHT",f.Background,"TOPRIGHT",4,4}}
        bottomCorner.points={{"BOTTOMRIGHT",f.Background,"BOTTOMRIGHT",4,-4}}
        local rail=region(f,"Texture")
        rail.points={{"TOPRIGHT",topCorner,"BOTTOMRIGHT",0,0},{"BOTTOMRIGHT",bottomCorner,"TOPRIGHT",0,0}}
        for _,r in ipairs({f.Background,rail,topCorner,bottomCorner}) do
            function r:GetNumPoints() return #self.points end
            function r:GetPoint(i) return unpack(self.points[i]) end
        end
        _G[name.."Background"],_G[name.."RightTexture"]=f.Background,rail
        f.Background.path="Interface\\ChatFrame\\ChatFrameBackground"
        rail.path="Interface\\ChatFrame\\UI-ChatFrame-BorderLeft"
        topCorner.path="Interface\\ChatFrame\\UI-ChatFrame-BorderCorner"
        bottomCorner.path=topCorner.path
        function rail:GetTexCoord() return 1,0,1,1,0,0,0,1 end
        function rail:GetVertTile() return true end
        function rail:GetRotation() return 0 end
        function rail:GetNumMaskTextures() return 0 end
        for _,art in ipairs({rail,f.Background,topCorner,bottomCorner}) do
            function art:GetTextureFilePath() return self.path end
            function art:SetTexture(value) self.path=value end
            function art:GetVertexColor() return 1,1,1,self.vertexAlpha or 1 end
        end
        f.ResizeButton,f.ScrollBar,f.ScrollToBottomButton=region(f,"Button"),region(f,"EventFrame"),region(f,"Button")
        f.buttonFrame=region(f,"Frame")
        f.editBox=region(UIParent,"EditBox")
        f.editBox.chatFrame,f.editBox.visible=f,false
        function f.editBox:HasFocus() return self.focus or false end
        _G[name.."EditBox"]=f.editBox
        local tab=region(docked and GENERAL_CHAT_DOCK or UIParent,"Button")
        _G[name.."Tab"]=tab
        function f:layout(x,y,w,h)
            bounds(self,x,y,w,h)
            bounds(self.Background,x-2,y-6,w+17,h+9)
            bounds(rail,x+w+3,y-2,16,h+1)
            bounds(self.ScrollBar,x+w,y+26,8,h-26)
            bounds(self.ScrollToBottomButton,x+w-4,y+9,17,15)
            bounds(self.ResizeButton,x+w-1,y-6,16,16)
            bounds(self.buttonFrame,x-34,y,29,h)
            bounds(self.editBox,x-5,y-34,w+21,32)
            bounds(tab,x,y+h+3,75,32)
            if self.isDocked then bounds(GENERAL_CHAT_DOCK,x-2,y+h+3,w+17,30) end
        end
        function f:SetPoint(point,parent,relative,x,y)
            assert(point=="BOTTOMLEFT" and parent==UIParent and relative=="BOTTOMLEFT")
            self:layout(x,y,self.w,self.h)
        end
        function tab:SetPoint(point,parent,relative,x,y)
            assert(point=="BOTTOMLEFT" and parent==UIParent and relative=="BOTTOMLEFT")
            bounds(self,x,y,self.w,self.h)
        end
        f:layout(100,100,430,120)
        return f,rail
    end
    return fixture,region,bounds,reads
end
