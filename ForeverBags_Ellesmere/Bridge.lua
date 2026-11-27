local addonName = ...

local function openFromPanel(open)
    return function()
        if EllesmereUI.Hide then EllesmereUI:Hide() end
        open()
    end
end

if EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin(addonName, ForeverBags.SetEditorSkin)
end

if EllesmereUI.RegisterPlugin then
    EllesmereUI.RegisterPlugin(addonName, {
        label = "Forever Bags",
        modules = {{
            key = "Inventory",
            title = "Bag groups",
            description = "Edit the layout shared by your backpack and bank.",
            pages = {"Groups"},
            buildPage = function(_, parent, y)
                local widgets = EllesmereUI.Widgets
                local _, height = widgets:Toggle(parent, "Group borders", y, ForeverBags.ShowBorders, ForeverBags.SetBorders)
                y = y - height
                _, height = widgets:WideButton(parent, "Open group editor", y, openFromPanel(ForeverBags.Open))
                y = y - height
                _, height = widgets:WideButton(parent, "Baganator appearance and profiles", y, openFromPanel(Baganator_AddonCompartmentCallback))
                return math.abs(y - height)
            end,
        }},
    })
end
