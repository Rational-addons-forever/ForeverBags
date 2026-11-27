local _, Bags = ...

-- The five rows are Bagshui's built-in primary layout. The last three columns
-- identify a shipped 1.0/1.1 definition. Numeric IDs alone are reusable.
local rows = {
    {
        {"explosives", "Explosives", "1", "#explosives", 2},
        {"bags", "Bags", "2", "#container | #quiver", 1},
        {"mounts", "Mounts/Companions", "3", "#mount | #pet", 2},
        {"openable", "Openable", "4", "#open", 1},
        {"junk", "Junk", "5", "#poor", -1},
        "default_other", "default_special_empty",
    }, {
        {"food", "Food", "6", "#food", 2, "Food & drink"},
        {"drink", "Drink", after = "6"},
        {"consumables", "Consumables", "7", "#consumable", 0},
        {"health", "Health", "8", "#bandages", 2, "Bandages"},
        {"mana", "Mana", after = "8"},
        {"runes", "Potions/Runes", "9", "#potions", 2, "Potions"},
        {"buffs", "Buffs", "10", "#elixirs | #flasks", 2},
    }, {
        {"recipes", "Recipes", "11", "#recipe", 2},
        {"crafts", "Profession Crafts", "12", "#crafted", 0, "Profession crafts"},
        {"reagents", "Profession Reagents", "13", "#reagent", 1, "Profession reagents"},
        {"trade", "Trade Goods", "14", "#trade goods", 0, "Trade goods"},
    }, {
        {"worn", "My Gear", "15", "#gear & #soulbound", 1, "My gear"},
        {"boe", "Bind on Equip", "16", "#gear & #boe", 1, "Bind on equip"},
        {"gear", "Gear", "17", "#gear", 0},
    }, {
        {"quest", "Quest Items", "18", "#quest", 2, "Quest items"},
        {"tokens", "Tokens", "19", "#tier token", 3, "Tier tokens"},
        {"keys", "Keys", "20", "#key", 2},
        {"classreagents", "Class Reagents", before = "21"},
        {"classitems", "Class Items", before = "21"},
        {"misc", "Misc", "21", "#miscellaneous", -1},
    },
}

Bags.ruleKeys = {}
for _, row in ipairs(rows) do
    for _, entry in ipairs(row) do
        if type(entry) == "table" then Bags.ruleKeys[entry[1]] = true end
    end
end

function Bags.Starter()
    local g = {custom_categories = {}, category_modifications = {}, category_display_order = {},
        category_hidden = {}, category_sections = {}}
    local order = g.category_display_order
    for i, row in ipairs(rows) do
        if i > 1 then order[#order + 1] = Bags.divider end
        for _, entry in ipairs(row) do
            if type(entry) == "string" then
                order[#order + 1] = entry
            else
                Bags.Add(g, #order + 1, entry[2], "@bagshui:" .. entry[1], -1)
            end
        end
    end
    return g
end

-- Insert only beside an identifiable old default. Never reconstruct the
-- order: it can include moved groups, nested sections and repeated dividers.
function Bags.UpgradeDefaults(g)
    local names, counts, anchors = {}, {}, {}
    for _, category in pairs(g.custom_categories) do
        names[category.name:lower()] = (names[category.name:lower()] or 0) + 1
    end
    for _, id in ipairs(g.category_display_order) do counts[id] = (counts[id] or 0) + 1 end
    for _, row in ipairs(rows) do
        for _, entry in ipairs(row) do
            if type(entry) == "table" and entry[3] then
                local key, name, id, search, priority, oldName = unpack(entry)
                oldName = oldName or name
                local original = {name = oldName, search = search}
                local mods = g.category_modifications[id]
                -- Direct assignments are independent of the automatic rule.
                -- Keep the same group ID and its exact addedItems table.
                if counts[id] == 1 and not g.category_hidden[id]
                    and Bags.Same(g.custom_categories[id], original)
                    and mods and Bags.Same(mods, {priority = priority, addedItems = mods.addedItems})
                    and (name:lower() == oldName:lower() or not names[name:lower()]) then
                    g.custom_categories[id].name = name
                    if not mods.addedItems then mods.priority = -1 end
                    g.custom_categories[id].search = "@bagshui:" .. key
                    anchors[id] = true
                end
            end
        end
    end
    for _, row in ipairs(rows) do
        for _, entry in ipairs(row) do
            if type(entry) == "table" and not entry[3] then
                local key, name = entry[1], entry[2]
                local anchor = entry.before or entry.after
                if anchors[anchor] and not names[name:lower()] then
                    local index = tIndexOf(g.category_display_order, anchor)
                    if entry.after then index = index + 1 end
                    Bags.Add(g, index, name, "@bagshui:" .. key, -1)
                end
            end
        end
    end
end
