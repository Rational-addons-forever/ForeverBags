local _, Bags = ...
local labels = {}

function Bags.ShowBorders()
    return not ForeverBagsDB or ForeverBagsDB.borders ~= false
end

-- Baganator 862 publishes labels before it assigns a pooled item layout to
-- them. Resolve the association after each completed view. A label can serve
-- a different group next time, including in the bank or an offline view.
local function itemArea(label)
    local parent = label:GetParent()
    local owner = parent and parent:GetParent()
    local layouts = owner and owner.layoutsBySourceKey
    local layout = type(layouts) == "table" and layouts[label.sourceKey]
    if (type(layout) == "table" or type(layout) == "userdata") and type(layout.IsShown) == "function"
        and layout.associatedLabel == label then
        if layout.moveOffscreen or not layout:IsShown() then return nil, true end
        return layout
    end
end

local function refresh()
    local enabled = Bags.ShowBorders() and Bags.Managed()
    for label, decoration in pairs(labels) do
        local active = enabled and label:IsVisible()
        local layout, collapsed
        if active then layout, collapsed = itemArea(label) end
        if layout then
            if not decoration.box then
                local frame = CreateFrame("Frame", nil, label, "BackdropTemplate")
                frame:EnableMouse(false)
                frame:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
                frame:SetBackdropBorderColor(0.64, 0.60, 0.65, 0.75)
                decoration.box = frame
            end
            if decoration.layout ~= layout then
                decoration.box:ClearAllPoints()
                decoration.box:SetPoint("TOPLEFT", layout, "TOPLEFT", -1, 1)
                decoration.box:SetPoint("BOTTOMRIGHT", layout, "BOTTOMRIGHT", 1, -1)
                decoration.layout = layout
            end
        end
        if decoration.box then decoration.box:SetShown(not not layout) end
        -- Older or changed host layouts can still mark the group at its title.
        local underline = active and not layout and not collapsed
        if underline and not decoration.line then
            local line = label:CreateTexture(nil, "BACKGROUND")
            line:SetColorTexture(0.64, 0.60, 0.65, 0.65)
            line:SetHeight(1)
            line:SetPoint("BOTTOMLEFT")
            line:SetPoint("BOTTOMRIGHT")
            decoration.line = line
        end
        if decoration.line then decoration.line:SetShown(not not underline) end
    end
end

function Bags.SetBorders(enabled)
    ForeverBagsDB = ForeverBagsDB or {}
    ForeverBagsDB.borders = enabled
    refresh()
end

local skins, callbacks = Baganator.API.Skins, Baganator.CallbackRegistry
if skins and skins.RegisterListener and callbacks then
    local function track(details)
        if details.regionType == "CategoryLabel" then
            labels[details.region] = labels[details.region] or {}
        end
    end
    for _, details in ipairs(skins.GetAllFrames and skins.GetAllFrames() or {}) do track(details) end
    skins.RegisterListener(track)
    callbacks:RegisterCallback("ViewComplete", refresh, labels)
    callbacks:RegisterCallback("SettingChanged", function(_, key)
        if key == "category_display_order" then C_Timer.After(0, refresh) end
    end, labels)
end
