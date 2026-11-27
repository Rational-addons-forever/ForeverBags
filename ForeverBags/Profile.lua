local _, Bags = ...

-- The import API is public. Reads of the active profile and its category schema
-- are confined here. Baganator remains the source of truth after every import.
local function active()
    local profiles = BAGANATOR_CONFIG and BAGANATOR_CONFIG.Profiles
    local name = BAGANATOR_CURRENT_PROFILE
    return name, profiles and profiles[name], profiles
end

local function db()
    ForeverBagsDB = ForeverBagsDB or {}
    ForeverBagsDB.profiles = ForeverBagsDB.profiles or {}
    return ForeverBagsDB
end

local categoryVersion = 2

local function compatible(profile)
    if type(profile) ~= "table" or profile.category_migration ~= 5 then return false end
    for _, key in ipairs({"custom_categories", "category_modifications", "category_display_order",
        "category_hidden", "category_sections", "hide_special_container"}) do
        if type(profile[key]) ~= "table" then return false end
    end
    return true
end

function Bags.Managed()
    local name, profile = active()
    local token = db().profiles[name]
    return token ~= nil and profile ~= nil and profile.foreverBagsIdentity == token, name
end

function Bags.ManagedProfile()
    local _, profile = active()
    if Bags.Managed() and compatible(profile) then return profile end
end

-- The host reads this option when the cursor or a modifier changes. Upgrade the
-- original preset once, including profiles the player activates after login.
function Bags.UpgradePickup()
    local profile = Bags.ManagedProfile()
    if profile and not profile.foreverBagsAltPickup then
        if profile.add_to_category_buttons_2 == "drag" then
            profile.add_to_category_buttons_2 = "drag+alt"
        end
        profile.foreverBagsAltPickup = true
    end
end

local function writable()
    if InCombatLockdown() then return nil, "Wait until combat ends." end
    local _, profile = active()
    local codec = C_EncodingUtil
    if not (compatible(profile) and Baganator and Baganator.API and Baganator.API.ImportString
        and codec and codec.SerializeCBOR and codec.CompressString and codec.EncodeBase64) then
        return nil, "This Baganator profile format or import API is unavailable."
    end
    return profile
end

local characterOptions = {
    "sort_ignore_slots_count_2", "sort_ignore_bank_slots_count",
    "currencies_tracked", "currencies_tracked_imported",
}

local function importProfile(name, data)
    local export = CopyTable(data)
    export.addon, export.version, export.kind = "Baganator", 3, "profile"
    for _, key in ipairs(characterOptions) do export[key] = nil end
    -- Baganator's own v3 exporter represents bag IDs as string map keys.
    export.hide_special_container = {}
    for id, value in pairs(data.hide_special_container) do
        export.hide_special_container[tostring(id)] = value
    end
    local ok, err = pcall(function()
        local codec = C_EncodingUtil
        local packed = codec.CompressString(codec.SerializeCBOR(export))
        Baganator.API.ImportString("BGR!1!" .. codec.EncodeBase64(packed), name)
    end)
    local current, profile = active()
    local changedProfile = current == name and compatible(profile) and profile.foreverBagsIdentity == data.foreverBagsIdentity
    if not ok then
        return nil, "Baganator import failed: " .. tostring(err), changedProfile and profile or nil
    end
    if not changedProfile then
        return nil, "Baganator did not activate the expected profile. Check its Profiles menu."
    end
    return profile
end

local function withGroups(profile, groups)
    local copy = CopyTable(profile)
    for key, value in pairs(groups) do copy[key] = value end
    return copy
end

function Bags.Setup()
    local profile, err = writable()
    if not profile then return nil, err end
    local previousName, _, profiles = active()
    local name, suffix = "Forever Bags", 1
    while profiles[name] or db().profiles[name] do
        suffix = suffix + 1
        name = "Forever Bags " .. suffix
    end
    local data = withGroups(profile, Bags.Starter())
    data.foreverBagsIdentity = ("%d/%d/%d"):format(GetServerTime(), suffix, math.random(1, 1000000000))
    data.category_section_toggled = {}
    data.bag_view_type, data.bank_view_type, data.view_type = "category", "category", "unset"
    data.bag_view_width, data.bank_view_width, data.character_bank_view_width = 13, 13, 13
    data.bag_icon_size, data.icon_text_font_size = 35, 12
    data.reduce_spacing, data.category_horizontal_spacing_2 = true, 0.08
    data.category_group_empty_slots = true
    data.category_item_grouping = false  -- Show each physical stack like Bagshui.
    data.add_to_category_buttons_2 = "drag+alt"
    data.foreverBagsAltPickup = true
    data.foreverBagsCategoryVersion = categoryVersion
    if data.current_skin == "blizzard" or data.current_skin == "dark" then
        data.current_skin = "dark"
        data.skins = data.skins or {}
        data.skins.dark = data.skins.dark or {}
        data.skins.dark.square_icons = true
    end
    local applied, message, partial = importProfile(name, data)
    if not applied then
        if partial then db().profiles[name] = partial.foreverBagsIdentity end
        return nil, message .. " Your original profile is " .. previousName .. ".", partial ~= nil
    end
    db().profiles[name] = applied.foreverBagsIdentity
    if Bags.RefreshCharacter then Bags.RefreshCharacter() end
    Baganator.API.RequestItemButtonsRefresh({Baganator.Constants.RefreshReason.Searches})
    return name
end

function Bags.Begin()
    local name, profile = active()
    if not Bags.Managed() then return nil, "Select your Forever Bags profile in Baganator." end
    if not compatible(profile) then return nil, "This Baganator category format needs an addon update." end
    local baseline = Bags.Groups(profile)
    return {name = name, profile = profile, baseline = baseline, groups = CopyTable(baseline)}
end

function Bags.Apply(draft)
    local profile, err = writable()
    if not profile then return nil, err end
    local owned, name = Bags.Managed()
    if not owned or name ~= draft.name or profile ~= draft.profile
        or not Bags.Same(Bags.Groups(profile), draft.baseline) then
        return nil, "Categories changed in Baganator. Use Revert to load them before editing."
    end
    for _, group in pairs(draft.groups.custom_categories) do
        if not group.name:find("%S") then return nil, "Give each group a name before applying." end
    end
    if Bags.Same(draft.groups, draft.baseline) then return true end
    local applied, message, partial = importProfile(name, withGroups(profile, draft.groups))
    if not applied and (not partial or Bags.Same(draft.baseline, Bags.Groups(partial))) then return nil, message end
    local result = applied or partial
    db().undo = {name = name, token = result.foreverBagsIdentity,
        before = draft.baseline, after = Bags.Groups(result)}
    if not applied then return nil, message .. " Undo can restore the previous groups.", true end
    return true
end

function Bags.CanUndo()
    local owned, name = Bags.Managed()
    local saved = db().undo
    return owned and saved ~= nil and saved.name == name and saved.token == db().profiles[name]
end

function Bags.Undo()
    local profile, err = writable()
    if not profile then return nil, err end
    local saved = db().undo
    if not Bags.CanUndo() or not Bags.Same(Bags.Groups(profile), saved.after) then
        return nil, "Undo is unavailable because this profile or its categories changed."
    end
    local applied, message, partial = importProfile(saved.name, withGroups(profile, saved.before))
    if not applied then
        if partial then
            saved.after = Bags.Groups(partial)
            if Bags.Same(saved.before, saved.after) then db().undo = nil end
        end
        return nil, message, partial ~= nil
    end
    db().undo = nil
    return true
end

-- Baganator owns the live tables. Editing the identified defaults in place
-- preserves manual objects and unrelated profile settings, including edits
-- made since the last time the client wrote SavedVariables.
function Bags.UpgradeProfile()
    if InCombatLockdown() then return end
    local profile = Bags.ManagedProfile()
    if not profile then return end
    Bags.UpgradePickup()
    if profile.foreverBagsCategoryVersion ~= nil then return end
    Bags.UpgradeDefaults(profile)
    profile.foreverBagsCategoryVersion = categoryVersion
    Baganator.API.RequestItemButtonsRefresh({Baganator.Constants.RefreshReason.Searches})
end
