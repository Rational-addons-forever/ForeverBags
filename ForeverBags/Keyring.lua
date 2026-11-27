local _, Bags = ...
local callbacks, skins = Baganator.CallbackRegistry, Baganator.API.Skins
local searches = Baganator.Constants.RefreshReason.Searches
local attached = {}

local function managedProfile()
    local profile = Bags.ManagedProfile()
    if profile and profile.hide_special_container.keyring == nil then
        profile.hide_special_container.keyring = true
    end
    return profile
end

local function attach(view)
    local manager = view.LayoutManager
    if not manager or attached[manager] or type(manager.Layout) ~= "function" then return end
    attached[manager] = true
    local original, wasHidden = manager.Layout, nil
    manager.Layout = function(self, allBags, bagWidth, bagTypes, bagIndexes, ...)
        local profile = managedProfile()
        local hidden = profile ~= nil and profile.hide_special_container.keyring == true
        if hidden ~= wasHidden then
            -- Discard the host's temporary holes when hiding an entire container.
            self.emptySlotsComposed = nil
            view.refreshState[searches] = true
            wasHidden = hidden
        end
        if hidden then
            local shownBags = {}
            for index, contents in ipairs(allBags) do
                -- Preserve bag indexes and the shared inventory cache.
                shownBags[index] = bagIndexes[index] == Enum.BagIndex.Keyring and {} or contents
            end
            allBags = shownBags
        end
        return original(self, allBags, bagWidth, bagTypes, bagIndexes, ...)
    end
    if view:IsVisible() then Baganator.API.RequestItemButtonsRefresh({searches}) end
end

local function track(details)
    if details.regionType ~= "ButtonFrame" or not details.tags or details.tags[1] ~= "backpack" then return end
    local function ready() attach(details.region) end
    ready()
    details.region:HookScript("OnShow", ready)
    C_Timer.After(0, ready)
end
for _, details in ipairs(skins.GetAllFrames()) do track(details) end
skins.RegisterListener(track)

local parking = CreateFrame("Frame")
parking:Hide()
local shortcut = CreateFrame("Button", nil, parking)
shortcut:SetSize(80, 20)
shortcut:SetNormalFontObject(GameFontNormalSmall)
shortcut:SetHighlightFontObject(GameFontHighlightSmall)
local function refresh()
    local profile = managedProfile()
    shortcut:SetText(profile and not profile.hide_special_container.keyring and "Hide keyring" or "Show keyring")
end
shortcut:SetScript("OnClick", function()
    local profile = managedProfile()
    if not profile then
        UIErrorsFrame:AddMessage("Select your Forever Bags profile first.", 1, 0.3, 0.3)
        return
    end
    if InCombatLockdown() then
        UIErrorsFrame:AddMessage("Wait until combat ends to change keyring visibility.", 1, 0.3, 0.3)
        return
    end
    profile.hide_special_container.keyring = not profile.hide_special_container.keyring
    refresh()
    callbacks:TriggerEvent("SpecialBagToggled")
end)
shortcut:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Keyring visibility")
    GameTooltip:AddLine("Show or hide items and empty slots in your keyring. This choice is saved with your bag profile.", 1, 1, 1, true)
    GameTooltip:Show()
end)
shortcut:SetScript("OnLeave", function() GameTooltip:Hide() end)
shortcut:SetScript("OnShow", refresh)
callbacks:RegisterCallback("ViewComplete", refresh)
callbacks:RegisterCallback("SettingChanged", refresh)
callbacks:RegisterCallback("SpecialBagToggled", function()
    refresh()
    Baganator.API.RequestItemButtonsRefresh({searches})
end)
refresh()
Baganator.API.RegisterRegion("Forever Bags", "foreverbags_keyring", "backpack", "bottom_left", shortcut)
