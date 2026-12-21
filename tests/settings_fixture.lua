-- The Settings framework owns the controls. Keep the displayed value separate
-- from the proxy getter so a missing update after a slash command is observable.
return function(C)
    local categories, variables = {}, {}
    local api = {VarType={Boolean="boolean", Number="number", String="string"}}
    Settings = api
    C.settings = {categories=categories, variables=variables, opened={}}
    SettingsPanel={}
    function SettingsPanel:IsShown() return C.settings.current~=nil end
    function SettingsPanel:Close() C.settings.current,C.settings.visible=nil,nil end
    function SettingsPanel:GetCurrentCategory() return C.settings.current end
    function CreateSettingsListSectionHeaderInitializer(name)
        return {heading=name}
    end
    function CreateSettingsButtonInitializer(_, text, onClick)
        assert(type(text)=="string" and #text>0 and type(onClick)=="function")
        return {button=text, onClick=onClick}
    end

    local function category(name, parent)
        assert(type(name)=="string" and #name>0)
        local layout = {rows={}}
        function layout:GetInitializers() return self.rows end
        function layout:AddInitializer(row)
            self.rows[#self.rows+1]=row
            return row
        end
        local result = {name=name, parent=parent, id=#categories+1, controls={}, layout=layout}
        function result:GetID() return self.id end
        categories[result.id] = result
        return result, layout
    end
    function api.RegisterVerticalLayoutCategory(name)
        return category(name)
    end
    function api.RegisterVerticalLayoutSubcategory(parent, name)
        assert(categories[parent.id]==parent)
        return category(name, parent)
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
    local function control(page, setting, widget, options)
        assert(setting.category==page and not setting.widget)
        setting.widget, setting.options = widget, options
        function setting:SetParentInitializer(parent, predicate)
            assert(parent.category==page and type(predicate)=="function")
            self.parentControl,self.enabled=parent,predicate
        end
        function setting:AddEvaluateStateCVar(variable)
            self.watch=assert(variables[variable])
        end
        page.controls[#page.controls+1] = setting
        page.layout:AddInitializer(setting)
        setting:NotifyUpdate()
        return setting
    end
    MinimalSliderWithSteppersMixin={Label={Right="right"}}
    function api.CreateSliderOptions(low, high, step)
        local options={low=low,high=high,step=step}
        function options:SetLabelFormatter(side,formatter) self[side]=formatter end
        return options
    end
    function api.CreateSlider(page, setting, options) return control(page, setting, "slider", options) end
    function api.CreateCheckbox(page, setting, tooltip)
        assert(setting.kind==api.VarType.Boolean)
        return control(page, setting, "checkbox")
    end
    function api.CreateDropdown(page, setting, options, tooltip)
        assert(type(options)=="function")
        return control(page, setting, "dropdown", options)
    end
    function SettingsPanel:DisplayCategory(page)
        C.settings.visible={}
        for _,setting in ipairs(page.layout:GetInitializers()) do
            if not setting.heading then
                C.settings.visible[setting]=true
                if not setting.button then setting:NotifyUpdate() end
            end
        end
    end
    function api.OpenToCategory(id)
        assert(not C.combat, "Blizzard Settings opened in combat")
        local page = assert(categories[id])
        assert((page.parent or page).registered)
        C.settings.opened[#C.settings.opened+1] = page
        C.settings.current = page
        SettingsPanel:DisplayCategory(page)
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
