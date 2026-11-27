local _, Bags = ...
local callbacks = Baganator.CallbackRegistry

local function categoryView(button)
    local parent = button and button:GetParent()
    while parent and parent ~= UIParent do
        if parent.LayoutManager and parent.location then return parent end
        parent = parent:GetParent()
    end
end

local function watchAltPickup(button)
    if not button.PreClickHook then return end -- only native live container buttons
    local pickup
    button:HookScript("PreClick", function(self, mouse)
        pickup = nil
        if mouse ~= "LeftButton" or not IsAltKeyDown() or IsShiftKeyDown() or IsControlKeyDown()
            or GetCursorInfo() or InCombatLockdown() or SpellIsTargeting()
            or IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP") or IsModifiedClick("SPLITSTACK")
            or IsModifiedClick("EXPANDITEM") then return end
        local info, view = self.BGR, categoryView(self)
        local profile = view and view.isLive and Bags.ManagedProfile()
        if not (profile and profile.add_to_category_buttons_2 == "drag+alt" and info and info.itemLink and info.category) then return end
        local loc = {bagID = self:GetParent():GetID(), slotIndex = self:GetID()}
        if C_Item.DoesItemExist(loc) and not C_Item.IsLocked(loc) then
            pickup = {loc = loc, guid = C_Item.GetItemGUID(loc), category = info.category,
                id = info.itemID, link = info.itemLink, direct = self.addedDirectly}
        end
    end)
    button:HookScript("PostClick", function()
        local item = pickup
        pickup = nil
        -- Some client bindings consume Alt as a modified click. If the native
        -- click already picked up the item, its own hooks show the targets.
        if not item or GetCursorInfo() or (StackSplitFrame and StackSplitFrame:IsShown()) or not C_Item.DoesItemExist(item.loc)
            or C_Item.GetItemGUID(item.loc) ~= item.guid or C_Item.IsLocked(item.loc) then return end
        C_Container.PickupContainerItem(item.loc.bagID, item.loc.slotIndex)
        local cursor = C_Cursor.GetCursorItem()
        if cursor and cursor:IsBagAndSlot() and C_Item.DoesItemExist(cursor) and C_Item.GetItemGUID(cursor) == item.guid then
            callbacks:TriggerEvent("CategoryAddItemStart", item.category, item.id, item.link, item.direct)
        end
    end)
end

local skins = Baganator.API.Skins
local function track(details)
    if details.regionType == "ItemButton" then watchAltPickup(details.region) end
end
for _, details in ipairs(skins.GetAllFrames()) do track(details) end
skins.RegisterListener(track)

if TooltipDataProcessor then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
        if tooltip ~= GameTooltip then return end
        local owner = tooltip:GetOwner()
        if not owner or not owner.BGR or not owner.BGR.category or owner.isDummy then return end
        local view = categoryView(owner)
        local profile = view and view.isLive and Bags.ManagedProfile()
        if not profile then return end
        if profile.add_to_category_buttons_2 == "drag+alt" then
            tooltip:AddLine("Alt-left-click or hold Alt after pickup to show the + category targets.", 1, 0.82, 0.35, true)
        end
    end)
end
