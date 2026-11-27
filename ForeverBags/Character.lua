local _, Bags = ...

-- The profession book and the equipment window are the two sources Bagshui
-- remembers per character. Syndicator uses this same name/realm for offline views.
function Bags.ItemHistoryKey(link)
    local id, enchant, suffix = link:match("item:(%d+):(%d*):[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d*)")
    id = id or link:match("item:(%d+)")
    if id then return id .. ":" .. (tonumber(enchant) or 0) .. ":" .. (tonumber(suffix) or 0) end
end

local function currentState()
    local owner = Syndicator.API.GetCurrentCharacter()
    if not owner or not Bags.ManagedProfile() then return end
    ForeverBagsDB.ruleCharacters = ForeverBagsDB.ruleCharacters or {}
    local state = ForeverBagsDB.ruleCharacters[owner]
    if not state then
        state = {worn = {}, professions = {}}
        ForeverBagsDB.ruleCharacters[owner] = state
    end
    return state
end

local function equipped(state)
    local changed = false
    for slot = 1, 19 do
        local link = GetInventoryItemLink("player", slot)
        local key = link and Bags.ItemHistoryKey(link)
        if key and not state.worn[key] then
            state.worn[key], changed = true, true
        end
    end
    return changed
end

local function primaryProfessions(state)
    if not (GetProfessions and GetProfessionInfo) then return end
    local first, second = GetProfessions()
    local known = {}
    for _, index in pairs({first, second}) do
        local id = select(7, GetProfessionInfo(index))
        if not id then return end
        known[id] = true
    end
    if Bags.Same(known, state.known) then return end
    state.known = known
    return true
end

local function recipes(state)
    local api = C_TradeSkillUI
    if not (api and api.GetAllRecipeIDs and api.GetRecipeInfo and api.GetRecipeSchematic and api.GetBaseProfessionInfo)
        or (api.IsTradeSkillReady and not api.IsTradeSkillReady())
        or (api.IsTradeSkillLinked and api.IsTradeSkillLinked())
        or (api.IsTradeSkillGuild and api.IsTradeSkillGuild())
        or (api.IsNPCCrafting and api.IsNPCCrafting()) then return end
    local info = api.GetBaseProfessionInfo()
    local id = info and info.professionID
    if not id or (state.known and not state.known[id]) then return end
    local ids = api.GetAllRecipeIDs()
    if not ids or #ids == 0 then return end
    local book = {crafts = {}, reagents = {}}
    for _, recipeID in ipairs(ids) do
        local recipe = api.GetRecipeInfo(recipeID)
        if not recipe then return end
        if recipe.learned then
            local schematic = api.GetRecipeSchematic(recipeID, false)
            if not schematic or not schematic.reagentSlotSchematics then return end
            local output = schematic.outputItemID
            if not output and api.GetRecipeItemLink then
                local link = api.GetRecipeItemLink(recipeID)
                output = link and tonumber(link:match("item:(%d+)"))
            end
            if output and output > 0 then book.crafts[output] = true end
            for _, slot in ipairs(schematic.reagentSlotSchematics) do
                for _, reagent in ipairs(slot.reagents or {}) do
                    if reagent.itemID then book.reagents[reagent.itemID] = true end
                end
            end
        end
    end
    if Bags.Same(book, state.professions[id]) then return end
    state.professions[id] = book
    return true
end

local function public(value)
    return not issecretvalue or not issecretvalue(value)
end

local function readable(value)
    return public(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end
Bags.PublicValue, Bags.ReadableTable = public, readable

local function objectives(state, allowEmpty)
    local api = C_QuestLog
    if not (api and api.GetNumQuestLogEntries and api.GetInfo and api.GetQuestObjectives) then return end
    local count = api.GetNumQuestLogEntries()
    if not public(count) or type(count) ~= "number" or (count == 0 and not allowEmpty) then return end
    local items = {}
    for index = 1, count do
        local entry = api.GetInfo(index)
        if not readable(entry) or not public(entry.isHeader) or not public(entry.questID) then return end
        if not entry.isHeader and entry.questID and entry.questID > 0 then
            local list = api.GetQuestObjectives(entry.questID)
            if not readable(list) then return end
            for _, obj in ipairs(list) do
                if not readable(obj) or not public(obj.type) or not obj.type then return end
                if obj.type == "item" or obj.type == "object" then
                    if not public(obj.itemID) or not public(obj.text) then return end
                    if type(obj.itemID) == "number" and obj.itemID > 0 then
                        items[obj.itemID] = true
                    end
                    if type(obj.text) == "string" then
                        local name = obj.text:match("^(.-):%s*%d+%s*/%s*%d+%s*$")
                            or obj.text:match("^%s*%d+%s*/%s*%d+%s+(.+)$")
                        if name and name ~= "" then items[name:lower()] = true end
                    end
                end
            end
        end
    end
    if Bags.Same(items, state.objectives) then return end
    state.objectives = items
    return true
end

function Bags.RuleCharacter(owner)
    local data = owner and Syndicator.API.GetCharacter(owner)
    local state = owner and ForeverBagsDB and ForeverBagsDB.ruleCharacters and ForeverBagsDB.ruleCharacters[owner]
    local class = data and data.details and data.details.className
    if not class and owner and owner == Syndicator.API.GetCurrentCharacter() then class = select(2, UnitClass("player")) end
    local c = {class = class, crafts = {}, reagents = {}, known = state and state.known or {},
        worn = state and state.worn or {}, objectives = state and state.objectives or {}}
    for id, book in pairs(state and state.professions or {}) do
        if not state.known or state.known[id] then
            for item in pairs(book.crafts) do c.crafts[item] = true end
            for item in pairs(book.reagents) do c.reagents[item] = true end
        end
    end
    return c
end

local activeToken
function Bags.RefreshCharacter()
    local state = currentState()
    if state then
        activeToken = Bags.ManagedProfile().foreverBagsIdentity
        equipped(state)
        primaryProfessions(state)
        objectives(state)
    end
end

local function refresh()
    Baganator.API.RequestItemButtonsRefresh({Baganator.Constants.RefreshReason.Searches})
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_EQUIPMENT_CHANGED",
    "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "TRADE_SKILL_CLOSE", "QUEST_LOG_UPDATE", "ITEM_DATA_LOAD_RESULT", "SPELL_DATA_LOAD_RESULT"}) do events:RegisterEvent(event) end

local bookOpen, bookQueued, profileQueued, questQueued = false, false, false, false
events:SetScript("OnEvent", function(_, event, id, success)
    if event == "ITEM_DATA_LOAD_RESULT" or event == "SPELL_DATA_LOAD_RESULT" then
        if Bags.RuleDataReady and Bags.RuleDataReady(event, id, success) then refresh() end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then Bags.UpgradeProfile() end
    local state = currentState()
    if event == "TRADE_SKILL_CLOSE" then bookOpen = false return end
    if not state then return end
    if event == "PLAYER_ENTERING_WORLD" then
        Bags.RefreshCharacter()
        refresh()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        if equipped(state) then refresh() end
    elseif event == "SKILL_LINES_CHANGED" then
        if primaryProfessions(state) then refresh() end
    elseif event == "QUEST_LOG_UPDATE" then
        if not questQueued then
            questQueued = true
            C_Timer.After(0, function()
                questQueued = false
                if objectives(state, true) then refresh() end
            end)
        end
    elseif event:find("^TRADE_SKILL_") then
        if event == "TRADE_SKILL_SHOW" then bookOpen = true end
        if bookOpen and not bookQueued then
            bookQueued = true
            C_Timer.After(0, function()
                bookQueued = false
                if bookOpen and recipes(state) then refresh() end
            end)
        end
    end
end)

Baganator.CallbackRegistry:RegisterCallback("SettingChanged", function()
    local p = Bags.ManagedProfile()
    if not p then activeToken = nil return end
    if profileQueued or (activeToken == p.foreverBagsIdentity and p.foreverBagsCategoryVersion and p.foreverBagsAltPickup) then return end
    profileQueued = true
    C_Timer.After(0, function()
        profileQueued = false
        Bags.UpgradeProfile()
        local current = Bags.ManagedProfile()
        if current and activeToken ~= current.foreverBagsIdentity then
            Bags.RefreshCharacter()
            refresh()
        end
    end)
end, events)
