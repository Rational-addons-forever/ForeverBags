local _, Bags = ...

-- Baganator uses numeric strings for custom categories. Dividers can repeat.
local divider = "----"
Bags.divider = divider

local fields = {
    "custom_categories", "category_modifications", "category_display_order",
    "category_hidden", "category_sections",
}

function Bags.Groups(profile)
    local groups = {}
    for _, key in ipairs(fields) do
        groups[key] = CopyTable(profile[key])
    end
    return groups
end

function Bags.Same(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for key, value in pairs(a) do
        if not Bags.Same(value, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

local function newID(groups)
    local n = 1
    while groups.custom_categories[tostring(n)] or groups.category_modifications[tostring(n)]
        or groups.category_hidden[tostring(n)] ~= nil or tIndexOf(groups.category_display_order, tostring(n)) do
        n = n + 1
    end
    return tostring(n)
end

function Bags.Add(groups, index, name, rule, priority)
    local id = newID(groups)
    groups.custom_categories[id] = {name = name, search = rule or ""}
    groups.category_modifications[id] = {priority = priority or 0}
    table.insert(groups.category_display_order, index, id)
    return id
end

function Bags.Label(groups, id)
    if id == divider then return "Row break" end
    if id == "__end" then return "End of section" end
    local section = groups.category_sections[id:match("^_(.+)") or ""]
    if section then return section.name end
    local category = groups.custom_categories[id]
    if category then return category.name end
    if id == "default_special_empty" then return "Empty" end
    if id == "default_other" then return "Uncategorized" end
    return (id:gsub("^default_", ""):gsub("_", " "))
end

local function sectionMarker(id)
    return id and id:sub(1, 1) == "_"
end

function Bags.CanMove(groups, index, step)
    local order = groups.category_display_order
    return order[index] and order[index + step] and not sectionMarker(order[index])
        and not sectionMarker(order[index + step])
end

function Bags.Move(groups, index, step)
    if not Bags.CanMove(groups, index, step) then return index end
    local order = groups.category_display_order
    order[index], order[index + step] = order[index + step], order[index]
    return index + step
end

function Bags.MoveTo(groups, from, into)
    local order = groups.category_display_order
    if not order[from] or not order[into] then return false end
    for i = math.min(from, into), math.max(from, into) do
        if sectionMarker(order[i]) then return false end
    end
    table.insert(order, into, table.remove(order, from))
    return true
end

-- One item ID has one direct home, including when the player moves it to the bank.
function Bags.Assign(groups, id, key)
    if not groups.custom_categories[id] then return false end
    for _, mods in pairs(groups.category_modifications) do
        if mods.addedItems then
            mods.addedItems[key] = nil
            if not next(mods.addedItems) then mods.addedItems = nil end
        end
    end
    local mods = groups.category_modifications[id] or {priority = 0}
    groups.category_modifications[id] = mods
    mods.addedItems = mods.addedItems or {}
    mods.addedItems[key] = true
    return true
end

function Bags.Remove(groups, index)
    local order = groups.category_display_order
    local id = order[index]
    if id ~= divider and not groups.custom_categories[id] then return false end
    table.remove(order, index)
    if id ~= divider then
        groups.custom_categories[id] = nil
        groups.category_modifications[id] = nil
        groups.category_hidden[id] = nil
    end
    return true
end

local function currentSection(groups, id)
    local stack = {}
    for _, entry in ipairs(groups.category_display_order) do
        if entry == id then return table.concat(stack, "/") end
        if entry == "__end" then
            table.remove(stack)
        elseif sectionMarker(entry) then
            stack[#stack + 1] = entry
        end
    end
end

function Bags.Merge(groups, from, into)
    local source, target = groups.custom_categories[from], groups.custom_categories[into]
    if not source or not target or from == into then
        return nil, "Choose two different custom groups."
    end
    local sourceMods = groups.category_modifications[from] or {}
    local targetMods = groups.category_modifications[into] or {}
    local function visibleIn(mods, where) return not (mods.hideIn and mods.hideIn[where]) end
    for _, where in ipairs({"backpack", "character_bank", "warband_bank"}) do
        if visibleIn(sourceMods, where) ~= visibleIn(targetMods, where) then
            return nil, "The groups have different bag or bank visibility."
        end
    end
    if currentSection(groups, from) ~= currentSection(groups, into)
        or (groups.category_hidden[from] or false) ~= (groups.category_hidden[into] or false)
        or sourceMods.group ~= targetMods.group
        or (sourceMods.showGroupPrefix or false) ~= (targetMods.showGroupPrefix or false) then
        return nil, "Choose groups in the same section with matching visibility and grouping."
    end
    if source.search ~= "" and target.search ~= "" and source.search ~= target.search then
        target.search = "(" .. target.search .. ") | (" .. source.search .. ")"
    elseif target.search == "" then
        target.search = source.search
    end
    for key, included in pairs(sourceMods.addedItems or {}) do
        if included then
            targetMods.addedItems = targetMods.addedItems or {}
            targetMods.addedItems[key] = true
        end
    end
    groups.category_modifications[into] = targetMods
    groups.custom_categories[from] = nil
    groups.category_modifications[from] = nil
    groups.category_hidden[from] = nil
    for i = #groups.category_display_order, 1, -1 do
        if groups.category_display_order[i] == from then table.remove(groups.category_display_order, i) end
    end
    return into
end

