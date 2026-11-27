local _, Bags = ...
local window, editor, setup, notice, profileText
local draft, selected, first, mergeFrom = nil, 1, 1, nil
local rows, visibleRows = {}, 10
local nameBox, ruleBox, itemBox, itemsLabel, assign, unassign
local up, down, merge, remove, apply, undo, previous, following, priority, borders
local redraw, refreshRows, refreshActions

local skin, skinParts = nil, {}
local function style(kind, widget)
    skinParts[#skinParts + 1] = {kind, widget}
    if skin and skin[kind] then skin[kind](widget) end
    return widget
end

local function label(parent, text, x, y, font)
    local s = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    s:SetPoint("TOPLEFT", x, y)
    s:SetJustifyH("LEFT")
    s:SetText(text)
    return s
end

local function button(parent, text, x, y, width, action)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 23)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(text)
    b:SetScript("OnClick", action)
    return style("Button", b)
end

local function input(parent, x, y, width)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetPoint("TOPLEFT", x, y)
    box:SetSize(width, 25)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    return style("EditBox", box)
end

local function status(text, isError)
    notice:SetTextColor(isError and 1 or 0.85, isError and 0.47 or 0.82, isError and 0.34 or 0.68)
    notice:SetText(text or "")
end

local function current()
    if not draft then return end
    local id = draft.groups.category_display_order[selected]
    return id, draft.groups.custom_categories[id]
end

local function dirty()
    return draft and not Bags.Same(draft.baseline, draft.groups)
end

local function reloadDraft(message)
    local managed, name = Bags.Managed()
    local err
    draft, err = Bags.Begin()
    mergeFrom = nil
    profileText:SetText("Baganator profile  " .. (name or "(loading)"))
    editor:SetShown(draft ~= nil)
    setup:SetShown(not managed)
    if draft then
        selected = math.min(selected, #draft.groups.category_display_order)
        redraw()
    end
    status(message or (managed and err) or "", managed and err ~= nil)
end

local function clampFirst()
    local n = #draft.groups.category_display_order
    first = math.max(1, math.min(first, n - visibleRows + 1))
end

local function showSelection()
    first = math.min(first, selected)
    first = math.max(first, selected - visibleRows + 1)
    clampFirst()
end

refreshRows = function()
    local groups, order = draft.groups, draft.groups.category_display_order
    clampFirst()
    for row, control in ipairs(rows) do
        local index = first + row - 1
        local id = order[index]
        control.index = index
        control:SetShown(id ~= nil)
        if id then
            control.title:SetText(Bags.Label(groups, id))
            control.selection:SetShown(index == selected)
            if id == Bags.divider then
                control.title:SetTextColor(0.65, 0.61, 0.52)
            elseif groups.custom_categories[id] then
                control.title:SetTextColor(1, 0.94, 0.79)
            else
                control.title:SetTextColor(0.73, 0.73, 0.73)
            end
        end
    end
    previous:SetEnabled(first > 1)
    following:SetEnabled(first + visibleRows <= #order)
end

refreshActions = function()
    local id, group = current()
    local groups = draft.groups
    nameBox:SetEnabled(group ~= nil)
    ruleBox:SetEnabled(group ~= nil)
    priority:SetEnabled(group ~= nil)
    local mods = groups.category_modifications[id]
    priority:SetText("Priority: " .. tostring(mods and mods.priority or "default"))
    borders:SetText(Bags.ShowBorders() and "Group borders: on" or "Group borders: off")
    itemBox:SetEnabled(group ~= nil)
    assign:SetEnabled(group ~= nil)
    unassign:SetEnabled(group ~= nil)
    up:SetEnabled(not not Bags.CanMove(groups, selected, -1))
    down:SetEnabled(not not Bags.CanMove(groups, selected, 1))
    merge:SetEnabled(group ~= nil)
    merge:SetText(mergeFrom and "Cancel merge" or "Merge into...")
    remove:SetEnabled(group ~= nil or id == Bags.divider)
    apply:SetEnabled(not not dirty())
    undo:SetEnabled(not dirty() and Bags.CanUndo() or false)
end

redraw = function()
    local id, group = current()
    local mods = draft.groups.category_modifications[id]
    local count = 0
    for _, included in pairs(mods and mods.addedItems or {}) do
        if included then count = count + 1 end
    end
    nameBox:SetText(group and group.name or "")
    ruleBox:SetText(group and group.search or "")
    itemsLabel:SetText(("Direct items (%d)"):format(count))
    refreshRows()
    refreshActions()
end

local function selectRow(index)
    local order = draft.groups.category_display_order
    if mergeFrom then
        local sourceName = Bags.Label(draft.groups, mergeFrom)
        local into, err = Bags.Merge(draft.groups, mergeFrom, order[index])
        if not into then status(err, true) return end
        for i, id in ipairs(order) do if id == into then index = i break end end
        mergeFrom = nil
        local priority = (draft.groups.category_modifications[into] or {}).priority
        status(("Merged %s into %s. Destination priority: %s. Click Apply."):format(
            sourceName, Bags.Label(draft.groups, into), priority or "default"))
    else
        status("")
    end
    selected = index
    itemBox:SetText("")
    showSelection()
    redraw()
end

local function itemKey(allowText)
    local kind, id, link = GetCursorInfo()
    if kind == "item" and type(id) == "number" then
        local pet = link and link:match("battlepet:(%d+)")
        return pet and "p:" .. pet or "i:" .. id, true
    end
    if not allowText then return end
    local text = itemBox:GetText()
    local pet = text:match("battlepet:(%d+)")
    local item = tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
    if pet then return "p:" .. pet end
    if item and item > 0 then return "i:" .. item end
end

local function editItem(index, adding, allowText)
    if not draft then return end
    local groups = draft.groups
    local id = groups.category_display_order[index]
    if not groups.custom_categories[id] then status("Choose a custom group.", true) return end
    local key, onCursor = itemKey(allowText)
    if not key then status("Drag an item here or enter its item ID or link.", true) return end
    if adding then
        Bags.Assign(groups, id, key)
    else
        local mods = groups.category_modifications[id]
        if not (mods and mods.addedItems and mods.addedItems[key]) then
            status("This group has no direct assignment for that item.", true)
            return
        end
        mods.addedItems[key] = nil
        if not next(mods.addedItems) then mods.addedItems = nil end
    end
    if onCursor then ClearCursor() end
    selected, mergeFrom = index, nil
    itemBox:SetText("")
    status((adding and "Assigned " or "Removed ") .. key:sub(3) .. (adding and " to " or " from ")
        .. Bags.Label(groups, id) .. ". Click Apply.")
    redraw()
end

local function move(step)
    selected = Bags.Move(draft.groups, selected, step)
    mergeFrom = nil
    showSelection()
    redraw()
    status("Order changed. Click Apply.")
end

local function addEntry(isBreak)
    local order = draft.groups.category_display_order
    selected = math.min(selected + 1, #order + 1)
    if isBreak then
        table.insert(order, selected, Bags.divider)
    else
        Bags.Add(draft.groups, selected, "New group")
    end
    mergeFrom = nil
    showSelection()
    redraw()
    if not isBreak then nameBox:SetFocus() nameBox:HighlightText() end
    status(isBreak and "Row break added. Click Apply." or "Name the group, then add items or a search rule.")
end

local function nativeOptions()
    if Baganator_AddonCompartmentCallback then
        window:Hide()
        Baganator_AddonCompartmentCallback()
    end
end

local function bindText(box, key)
    box:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        local _, group = current()
        if group then
            group[key] = self:GetText()
            refreshRows()
            refreshActions()
        end
    end)
end

local function build()
    window = CreateFrame("Frame", "ForeverBagsEditor", UIParent, "BackdropTemplate")
    window:Hide()
    window:SetSize(632, 429)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    table.insert(UISpecialFrames, "ForeverBagsEditor")
    window:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    window:SetBackdropColor(0.075, 0.07, 0.065, 0.97)
    window:SetBackdropBorderColor(0.49, 0.45, 0.38)
    style("Shell", window)
    label(window, "Forever Bags", 17, -14, "GameFontNormalLarge")
    profileText = label(window, "", 18, -40, "GameFontHighlightSmall")
    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() window:Hide() end)
    style("CloseButton", close)
    notice = label(window, "", 18, -377, "GameFontHighlightSmall")
    notice:SetWidth(594)
    notice:SetHeight(40)
    notice:SetJustifyV("TOP")

    setup = CreateFrame("Frame", nil, window)
    setup:SetAllPoints()
    label(setup, "Bagshui layout", 18, -83, "GameFontNormalLarge")
    label(setup, "Five compact rows for supplies, consumables, professions, gear and quest items.", 18, -115, "GameFontHighlight")
    label(setup, "Only groups containing items appear. Bags and bank share the order.", 18, -139, "GameFontHighlight")
    label(setup, "Create a separate Baganator profile to start editing.", 18, -182, "GameFontNormal")
    local function install()
        local name, err, changed = Bags.Setup()
        if changed then reloadDraft() end
        if not name then status(err, true) return end
        selected, first = 1, 1
        reloadDraft("Profile ready. Press your usual bag key to see the layout.")
    end
    button(setup, "Create profile", 18, -208, 137, install)
    button(setup, "Baganator settings", 165, -208, 137, nativeOptions)

    editor = CreateFrame("Frame", nil, window)
    editor:SetPoint("TOPLEFT", 18, -70)
    editor:SetPoint("BOTTOMRIGHT", -18, 50)
    label(editor, "Drag to reorder", 0, -2)
    local function scroll(step)
        first = first + step
        refreshRows()
    end
    previous = button(editor, "^", 147, 2, 27, function() scroll(-visibleRows) end)
    following = button(editor, "v", 177, 2, 27, function() scroll(visibleRows) end)
    local draggingIndex
    for i = 1, visibleRows do
        local row = CreateFrame("Button", nil, editor)
        rows[i] = row
        row:SetPoint("TOPLEFT", 0, -25 - (i - 1) * 22)
        row:SetSize(206, 21)
        row.selection = row:CreateTexture(nil, "BACKGROUND")
        row.selection:SetAllPoints()
        row.selection:SetColorTexture(0.49, 0.38, 0.20, 0.55)
        row.title = label(row, "", 5, -4, "GameFontHighlightSmall")
        row.title:SetWidth(196)
        row.title:SetWordWrap(false)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta) scroll(-delta * 3) end)
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", function(self)
            if not GetCursorInfo() then
                draggingIndex, mergeFrom = self.index, nil
                status("Drop on another row to take its position.")
            end
        end)
        row:SetScript("OnDragStop", function()
            local from = draggingIndex
            draggingIndex = nil
            if not from then return end
            for _, target in ipairs(rows) do
                if target:IsShown() and target:IsMouseOver() then
                    if Bags.MoveTo(draft.groups, from, target.index) then
                        selectRow(target.index)
                        status("Order changed. Click Apply.")
                    else
                        status("Use Baganator settings to move groups across section boundaries.", true)
                    end
                    return
                end
            end
        end)
        row:SetScript("OnClick", function(self)
            if GetCursorInfo() == "item" then editItem(self.index, true, false)
            else selectRow(self.index) end
        end)
        row:SetScript("OnReceiveDrag", function(self)
            if GetCursorInfo() == "item" then editItem(self.index, true, false) end
        end)
    end
    button(editor, "New group", 0, -252, 100, function() addEntry(false) end)
    button(editor, "Row break", 106, -252, 100, function() addEntry(true) end)

    local x = 230
    label(editor, "Group name", x, -2)
    priority = button(editor, "", x + 240, 4, 115, function(_, mouseButton)
        local id = current()
        local mods = draft.groups.category_modifications[id] or {}
        draft.groups.category_modifications[id] = mods
        local step = mouseButton == "RightButton" and -1 or 1
        mods.priority = ((mods.priority or 0) + step + 1) % 5 - 1
        refreshActions()
        status("Higher priority wins overlapping searches. At the same priority, the earlier group wins.")
    end)
    priority:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    priority:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Search priority")
        GameTooltip:AddLine("Left-click to raise, right-click to lower. Priorities cycle from -1 to 3.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    priority:SetScript("OnLeave", function() GameTooltip:Hide() end)
    nameBox = input(editor, x + 3, -20, 351)
    label(editor, "Item search (blank for manual groups)", x, -60)
    ruleBox = input(editor, x + 3, -78, 351)
    bindText(nameBox, "name")
    bindText(ruleBox, "search")
    itemsLabel = label(editor, "", x, -119)
    label(editor, "Drop an item on a group, or paste a link or ID. Includes all copies.", x, -139, "GameFontHighlightSmall")
    itemBox = input(editor, x + 3, -158, 197)
    assign = button(editor, "Assign", x + 207, -158, 65, function() editItem(selected, true, true) end)
    unassign = button(editor, "Remove", x + 278, -158, 77, function() editItem(selected, false, true) end)
    assign:SetScript("OnReceiveDrag", function() editItem(selected, true, false) end)
    itemBox:SetScript("OnReceiveDrag", function() editItem(selected, true, false) end)
    up = button(editor, "Move up", x, -209, 79, function() move(-1) end)
    down = button(editor, "Move down", x + 84, -209, 86, function() move(1) end)
    merge = button(editor, "Merge into...", x + 175, -209, 108, function()
        if mergeFrom then mergeFrom = nil status("")
        else
            mergeFrom = current()
            status("Click the destination group. Its name, position and search priority will apply to both groups.")
        end
        refreshActions()
    end)
    remove = button(editor, "Delete", x + 288, -209, 67, function()
        local groups = draft.groups
        if Bags.Remove(groups, selected) then
            selected = math.min(selected, #groups.category_display_order)
            mergeFrom = nil
            showSelection()
            redraw()
            status("Removed from the layout. Its items return to automatic grouping when you click Apply.")
        end
    end)
    button(editor, "Baganator settings", x, -252, 145, nativeOptions)
    borders = button(editor, "", x + 151, -252, 134, function()
        Bags.SetBorders(not Bags.ShowBorders())
        refreshActions()
    end)
    undo = button(editor, "Undo last apply", 0, -282, 135, function()
        local ok, err, changed = Bags.Undo()
        if changed then reloadDraft() end
        if ok then reloadDraft("Restored the previous groups.") else status(err, true) end
    end)
    button(editor, "Revert", x + 174, -282, 79, function() reloadDraft("Loaded the current Baganator categories.") end)
    apply = button(editor, "Apply", x + 260, -282, 95, function()
        local ok, err, changed = Bags.Apply(draft)
        if changed then reloadDraft() end
        if ok then reloadDraft("Applied to your bags and bank.") else status(err, true) end
    end)
end

local function open()
    if not window then build() end
    -- Keep unsaved work when closing the panel to pick up an item.
    if not dirty() then reloadDraft() end
    window:Show()
    window:Raise()
end

ForeverBags = {
    Open = open,
    ShowBorders = Bags.ShowBorders,
    SetBorders = Bags.SetBorders,
    SetEditorSkin = function(handle)
        skin = handle
        for _, part in ipairs(skinParts) do
            if skin[part[1]] then skin[part[1]](part[2]) end
        end
    end,
}
SLASH_FOREVERBAGS1 = "/fbags"
SlashCmdList.FOREVERBAGS = open

if Baganator.API.RegisterRegion then
    local parking = CreateFrame("Frame")
    parking:Hide()
    local shortcut = CreateFrame("Button", nil, parking)
    shortcut:SetSize(46, 20)
    shortcut:SetNormalFontObject(GameFontNormalSmall)
    shortcut:SetHighlightFontObject(GameFontHighlightSmall)
    shortcut:SetText("Groups")
    shortcut:SetScript("OnClick", open)
    Baganator.API.RegisterRegion("Forever Bags", "foreverbags_editor", "backpack", "bottom_left", shortcut)
end
