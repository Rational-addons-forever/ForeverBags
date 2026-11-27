local _, Bags = ...
local lookup = Bags.ruleItems
local search = Syndicator.Search
local nativeCheck = search.CheckItem

-- Baganator uses container subclass IDs for specialty bags. Values here are
-- profession skill-line IDs, as returned by GetProfessionInfo.
local bagSkills = {[2] = 182, [3] = 333, [4] = 202, [5] = 755, [6] = 186,
    [7] = 165, [8] = 773, [9] = 356, [10] = 185}

local public, readable = Bags.PublicValue, Bags.ReadableTable
local function has(text, needle)
    return needle and needle ~= "" and text:find(needle:lower(), 1, true)
end

local function winner(item, context, partial)
    search.GetClassSubClass(item)
    search.GetTooltipInfoSpell(item)
    if not partial and (not item.classID or not public(item.tooltipInfoSpell) or not item.tooltipInfoSpell) then return end
    local id, kind, sub = item.itemID, item.classID, item.subClassID
    local classID = Enum.ItemClass
    local consumable = kind == classID.Consumable
    local gear = kind == classID.Armor or kind == classID.Weapon
    local name = item.itemName or C_Item.GetItemNameByID(id)
    if not public(name) or not name then
        C_Item.RequestLoadItemDataByID(id)
        if not partial then return end
        name = ""
    end
    name = name:lower()
    local lines, onEquip, questItem, openable, classBook = {}, false, false, false, false
    local char = context.character
    local localizedClass = char.class and ((LOCALIZED_CLASS_NAMES_MALE or {})[char.class]
        or (LOCALIZED_CLASS_NAMES_FEMALE or {})[char.class])
    local rows = readable(item.tooltipInfoSpell) and item.tooltipInfoSpell.lines
    for _, row in ipairs(readable(rows) and rows or {}) do
        local value = readable(row) and row.leftText
        if public(value) and type(value) == "string" then
            lines[#lines + 1] = value:lower()
            if value == ITEM_BIND_ON_EQUIP then onEquip = true end
            if value == ITEM_BIND_QUEST or value == ITEM_STARTS_QUEST then questItem = true end
            if value == ITEM_OPENABLE then openable = true end
            if localizedClass and ITEM_CLASSES_ALLOWED and has(value:lower(), localizedClass) then
                local prefix = ITEM_CLASSES_ALLOWED:match("^(.-)%%")
                if prefix and value:sub(1, #prefix) == prefix then classBook = true end
            end
        end
    end
    local tip = table.concat(lines, "\n")
    local class, bag = char.class, item.bagType
    local activeQuest
    if context.live and item.bagID and item.slotID and C_Container.GetContainerItemQuestInfo then
        local q = C_Container.GetContainerItemQuestInfo(item.bagID, item.slotID)
        if readable(q) and public(q.isActive) and public(q.isQuestItem) and public(q.questID) then
            activeQuest = q.isActive or (q.questID and C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(q.questID))
            questItem = questItem or q.isQuestItem or q.questID
        end
    end

    -- Config/Categories.lua evaluates the lowest sequence first among the
    -- categories in the layout. The five display rows have a different order.
    local best, bestRank = false, 103
    local function offer(group, rank, matched)
        if matched and context.enabled[group] and rank < bestRank then best, bestRank = group, rank end
    end

    offer("quest", 61, activeQuest or char.objectives[id] or char.objectives[name])
    offer("classitems", 65, kind == classID.Recipe and sub == 0 and classBook)
    offer("recipes", 66, kind == classID.Recipe or has(tip, "teaches you how to")
        or name:match("^top half of advanced") or name:match("^bottom half of advanced"))
    offer("crafts", 66, char.crafts[id])
    offer("misc", 67, lookup.tools[id])

    local eating = lookup.food[id] or lookup.buffFood[id] or has(tip, "while eating") or has(tip, "while drinking and eating")
    local drinking = lookup.drink[id] or has(tip, "while drinking") or has(tip, "while eating and drinking")
    local foodBuff = lookup.buffFood[id] or (eating and (has(tip, "well fed") or has(tip, "well-fed") or has(tip, "also increases your")))
    offer("buffs", 67, foodBuff)
    offer("runes", 68, lookup.runes[id])
    offer("buffs", 68, lookup.buffs[id] or (consumable and (sub == 2 or sub == 3))
        or name:match("^elixir ") or (kind == classID.Questitem and has(name, "juju")))
    offer("classreagents", 68, Bags.classReagents[class] and Bags.classReagents[class][id])
    offer("reagents", 68, char.reagents[id] or (bagSkills[bag] and char.known[bagSkills[bag]]))
    offer("food", 68, eating)
    offer("drink", 69, drinking)
    offer("health", 69, lookup.health[id] or (consumable and (sub == 7 or has(name, "bandage") or has(name, "anti-venom")
        or has(name, "healing potion") or tip:match("restores [%d,]+ to [%d,]+ health%."))))
    offer("mana", 69, lookup.mana[id] or (consumable and (has(name, "mana potion") or tip:match("restores [%d,]+ to [%d,]+ mana%."))))
    offer("buffs", 69, (consumable and sub == 4) or name:match("^scroll of "))
    offer("classitems", 69, (Bags.classItems[class] and Bags.classItems[class][id])
        or (class == "HUNTER" and (kind == classID.Projectile or bag == "quiver"))
        or (class == "ROGUE" and consumable and classBook and has(name, "poison"))
        or (class == "WARLOCK" and (bag == 1 or (consumable and has(name, "soulstone"))
            or (item.invType == "INVTYPE_HOLDABLE" and (has(name, "firestone") or has(name, "spellstone"))))))
    offer("misc", 74, lookup.teleports[id])
    offer("tokens", 74, lookup.tokens[id])
    offer("quest", 75, kind == classID.Questitem or questItem)
    offer("openable", 76, item.hasLoot or openable)
    offer("worn", 87, gear and char.worn[Bags.ItemHistoryKey(item.itemLink)])
    offer("worn", 88, gear and item.isBound)
    offer("bags", 88, kind == classID.Container or kind == classID.Quiver)
    offer("boe", 89, onEquip and not item.isBound)
    offer("explosives", 89, consumable and sub == 0)
    offer("keys", 90, kind == classID.Key or lookup.keys[id])
    offer("mounts", 90, (kind == classID.Miscellaneous and (sub == 5 or sub == 2))
        or has(tip, "summons and dismisses a rideable") or has(tip, "emits a high frequency sound")
        or has(tip, "summon and dismiss your"))
    offer("buffs", 90, has(name, "sharpening stone") or has(name, "weightstone") or has(name, "wizard oil")
        or has(name, "mana oil") or has(name, "frost oil") or has(name, "shadow oil"))
    offer("runes", 90, consumable and (sub == 1 or has(name, "potion")))
    offer("trade", 90, kind == classID.Tradegoods or bagSkills[bag] or bag == "reagentBag")
    offer("gear", 90, gear)
    offer("consumables", 90, consumable)
    offer("junk", 99, item.quality == 0)
    return best
end

-- Syndicator's search API is read-only. Give Baganator's category filter a
-- per-pass copy of each search record and supply the results of our predicates
-- through its normal fullMatchInfo cache. Its ordinary search parser still
-- evaluates native terms in edited or merged groups.
local token = "^%s*@bagshui:([a-z]+)%s*$"
local lateItems, lateSpells = {}, {}

function Bags.RuleDataReady(event, id, success)
    local pending = event == "ITEM_DATA_LOAD_RESULT" and lateItems or lateSpells
    if not pending[id] then return end
    pending[id] = nil
    return success
end

local function queryResult(item, query, group)
    local key = query:match(token)
    if key then return key == group end
    local resolved = query:gsub("[^!~&|()]+", function(term)
        local rule = term:match(token)
        if rule and Bags.ruleKeys[rule] then return rule == group and "()" or "(!())" end
        return term
    end)
    return nativeCheck(item, resolved)
end

local function filterGroups(view, filter, original, composed, records, done)
    local enabled, queries, attached = {}, {}, {}
    for _, entry in ipairs(composed.details) do
        if entry.source == "default_other" then entry.label = "Uncategorized" end
        local query = entry.search
        if query and query:find("@bagshui:", 1, true) then
            queries[#queries + 1] = query
            for term in query:gmatch("[^!~&|()]+") do
                local rule = term:match(token)
                if Bags.ruleKeys[rule] then enabled[rule] = true end
            end
        end
        for key, included in pairs(entry.attachedItems or {}) do
            if included then attached[key] = true end
        end
    end
    if not next(enabled) then return original(filter, composed, records, done) end
    local context = {enabled = enabled, character = Bags.RuleCharacter(view.lastCharacter), live = view.isLive}
    local working, sources, pending = {}, {}, {}
    for index, item in ipairs(records) do
        local pet = item.itemLink:match("battlepet:(%d+)")
        local id = pet and "p:" .. pet or "i:" .. item.itemID
        if attached[item.key] or attached[id] then
            -- Let the host apply direct assignments, including native automatic
            -- groups indexed by the original key, even when the item is uncached.
            working[index] = item
        else
            pending[#pending + 1] = index
        end
    end

    local deadline = debugprofilestop() + 1000
    local function prepare(index)
        local item = records[index]
        local group = winner(item, context)
        if group == nil then
            if debugprofilestop() < deadline then return false end
            -- A missing tooltip must not hold every bag or bank slot offscreen.
            -- Show what the client knows and reclassify when the data arrives.
            if not C_Item.IsItemDataCachedByID(item.itemID) then lateItems[item.itemID] = true end
            local _, spell = C_Item.GetItemSpell(item.itemID)
            if spell and C_Spell and not C_Spell.IsSpellDataCached(spell) then lateSpells[spell] = true end
            group = winner(item, context, true)
        end
        local matches = {}
        for _, query in ipairs(queries) do
            local match = queryResult(item, query, group)
            if match == nil and debugprofilestop() < deadline then return false end
            if match == nil then match = false end
            matches[query] = match
        end
        -- Native keys can be identical across specialty bags. Only split
        -- those keys inside this pass; drawing, stacking and moving use the
        -- original native item and key.
        local proxy = setmetatable({key = item.key .. "\031" .. (group or ""),
            fullMatchInfo = setmetatable(matches, {__index = item.fullMatchInfo})}, {__index = item})
        working[index], sources[proxy] = proxy, item
        return true
    end

    local function finish()
        for _, group in ipairs(composed.details) do
            for i, item in ipairs(group.results or {}) do
                group.results[i] = sources[item] or item
            end
        end
        done()
    end

    local index, waiting = 1, {}
    local function resume()
        local start = debugprofilestop()
        while index <= #pending do
            local slot = pending[index]
            if not prepare(slot) then waiting[#waiting + 1] = slot end
            index = index + 1
            if index <= #pending and debugprofilestop() - start >= 5 then
                filter:SetScript("OnUpdate", resume)
                return
            end
        end
        if #waiting > 0 then
            pending, waiting, index = waiting, {}, 1
            filter:SetScript("OnUpdate", resume)
            return
        end
        filter:SetScript("OnUpdate", nil)
        filter:ResetCaches()
        original(filter, composed, working, finish)
    end
    -- Baganator clears the filter's OnUpdate on hide or before a new pass.
    resume()
end

local attachedViews = {}
local function attach(view)
    local filter = view and view.LayoutManager and view.LayoutManager.CategoryFilter
    if not filter or attachedViews[filter] or type(filter.ApplySearches) ~= "function" then return end
    attachedViews[filter] = true
    local original = filter.ApplySearches
    filter.ApplySearches = function(self, composed, records, done)
        if not Bags.ManagedProfile() then return original(self, composed, records, done) end
        return filterGroups(view, self, original, composed, records, done)
    end
    if view:IsVisible() then Baganator.API.RequestItemButtonsRefresh({Baganator.Constants.RefreshReason.Searches}) end
end

local function track(details)
    if details.regionType ~= "ButtonFrame" or not details.tags then return end
    local tag, frame = details.tags[1], details.region
    if tag ~= "backpack" and tag ~= "bank" then return end
    local function ready() attach(tag == "bank" and frame.Character or frame) end
    ready()
    frame:HookScript("OnShow", ready)
    C_Timer.After(0, ready) -- backpack publishes its skin before creating the filter
end
local skins = Baganator.API.Skins
for _, details in ipairs(skins.GetAllFrames()) do track(details) end
skins.RegisterListener(track)
