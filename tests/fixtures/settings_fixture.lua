-- The Settings framework owns the controls. Keep the displayed value separate
-- from the proxy getter so a missing update after a slash command is observable.
return function(C)
    local categories, variables = {}, {}
    local api = {VarType={Boolean="boolean", Number="number", String="string"}}
    Settings = api
    C.settings = {categories=categories, variables=variables, opened={}}
    SettingsPanel={}
    function SettingsPanel:IsShown() return C.settings.current~=nil end
    function SettingsPanel:Close()
        if C.settings.current then C.settings.current.frame:Hide() end
        C.settings.current,C.settings.visible=nil,nil
    end
    function SettingsPanel:GetCurrentCategory() return C.settings.current end
    function CreateSettingsListSectionHeaderInitializer(name)
        return {heading=name}
    end
    function CreateSettingsButtonInitializer(_, text, onClick)
        assert(type(text)=="string" and #text>0 and type(onClick)=="function")
        return {button=text, onClick=onClick}
    end

    SETTINGS_DEFAULTS,CANCEL,StaticPopupDialogs="Defaults","Cancel",{}
    SettingsListMixin={}
    function C.settings.setupList(frame)
        local defaults=CreateFrame("Button",nil,frame,"UIPanelButtonTemplate")
        defaults.Text=defaults:CreateFontString()
        frame.Header={Title=frame:CreateFontString(),DefaultsButton=defaults}
        function frame:Display(initializers)
            assert(C.settings.current.frame==self)
            -- The native ScrollBox snapshots the visible rows on display.
            self.initializers={}
            C.settings.visible={}
            for _,control in ipairs(initializers) do
                if not control.shown or control.shown() then
                    self.initializers[#self.initializers+1]=control
                    if control.button then
                        C.settings.visible[control]=true
                    elseif not control.heading then
                        local setting=control.setting
                        assert(setting.category.frame==self and not C.settings.visible[setting])
                        setting.control,setting.widget,setting.options=control,control.widget,control.options
                        C.settings.visible[setting]=true
                        setting:NotifyUpdate()
                    end
                end
            end
        end
        function frame:RepairDisplay(layout) self:Display(layout:GetInitializers()) end
    end
    function CreateVerticalLayout()
        local layout={initializers={}}
        function layout:GetInitializers() return self.initializers end
        function layout:AddInitializer(control)
            self.initializers[#self.initializers+1]=control
            return control
        end
        return layout
    end
    local function category(frame, name, parent)
        assert(type(name)=="string" and #name>0)
        local result = {name=name, parent=parent, id=#categories+1, frame=frame}
        function result:GetID() return self.id end
        categories[result.id] = result
        return result
    end
    function api.RegisterCanvasLayoutCategory(frame,name)
        return category(frame,name)
    end
    function api.RegisterCanvasLayoutSubcategory(parent,frame,name)
        assert(categories[parent.id]==parent)
        return category(frame,name,parent)
    end
    function api.RegisterAddOnCategory(root)
        assert(categories[root.id]==root and not root.parent and not root.registered)
        root.registered=true
    end
    function api.RegisterProxySetting(page, variable, kind, name, default, getter, setter)
        assert(categories[page.id]==page and not variables[variable])
        assert(type(name)=="string" and #name>0 and (default==nil or type(default)==kind))
        assert(type(getter)=="function" and type(setter)=="function")
        local setting = {category=page, variable=variable, kind=kind, name=name, default=default}
        function setting:GetValue() return getter() end
        function setting:NotifyUpdate()
            self.displayed = getter()
            assert(type(self.displayed)==kind)
        end
        function setting:SetValue(value)
            assert(type(value)==kind)
            if value~=getter() then setter(value); self:NotifyUpdate() end
        end
        function setting:SetValueToDefault()
            if self.default==nil then return false end
            self:SetValue(self.default)
            return true
        end
        variables[variable]=setting
        return setting
    end
    function api.CreateControlTextContainer()
        local container = {data={}}
        function container:Add(value, name, tooltip)
            assert(value~=nil and type(name)=="string" and #name>0)
            self.data[#self.data+1]={value=value, name=name, tooltip=tooltip}
        end
        function container:GetData() return self.data end
        return container
    end
    local function control(setting, widget, options)
        assert(not setting.control or setting.control.shown, "duplicate control without a visibility predicate")
        local initializer={setting=setting,widget=widget,options=options}
        function initializer:AddShownPredicate(predicate) self.shown=predicate end
        function initializer:SetParentInitializer(parent, predicate)
            assert(parent.setting.category==setting.category and type(predicate)=="function")
            setting.parentControl,setting.enabled=parent.setting,predicate
        end
        function initializer:AddEvaluateStateCVar(variable)
            setting.watch=assert(variables[variable])
        end
        if not setting.control then setting.control,setting.widget,setting.options=initializer,widget,options end
        setting:NotifyUpdate()
        return initializer
    end
    MinimalSliderWithSteppersMixin={Label={Right="right"}}
    function api.CreateSliderOptions(low, high, step)
        local options={low=low,high=high,step=step}
        function options:SetLabelFormatter(side,formatter) self[side]=formatter end
        return options
    end
    function api.CreateSliderInitializer(setting, options)
        assert(setting.kind==api.VarType.Number and options.high>options.low and options.step>0)
        return control(setting, "slider", options)
    end
    function api.CreateCheckboxInitializer(setting, options, tooltip)
        assert(setting.kind==api.VarType.Boolean and options==nil)
        return control(setting, "checkbox")
    end
    function api.CreateDropdownInitializer(setting, options, tooltip)
        assert(type(options)=="function")
        return control(setting, "dropdown", options)
    end
    function api.OpenToCategory(id)
        assert(not C.combat, "Blizzard Settings opened in combat")
        local page = assert(categories[id])
        assert((page.parent or page).registered)
        C.settings.opened[#C.settings.opened+1] = page
        if C.settings.current then C.settings.current.frame:Hide() end
        C.settings.current = page
        page.frame:Show()
    end
    function C.settings.select(key, value)
        local setting = assert(variables["SKYCOAT_"..key], key)
        assert(C.settings.visible[setting] and setting.category==C.settings.current, "control must be on the visible page")
        assert(not setting.enabled or setting.enabled(), "control is disabled")
        if setting.widget=="dropdown" then
            for _,option in ipairs(setting.options()) do
                if option.value==value then setting:SetValue(value); return end
            end
            error("missing dropdown choice for "..key..": "..tostring(value))
        end
        assert(setting.widget=="checkbox" or setting.widget=="slider")
        setting:SetValue(value)
    end
end
