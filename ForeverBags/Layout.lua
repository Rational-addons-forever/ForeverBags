local _, Bags = ...
local callbacks, skins = Baganator.CallbackRegistry, Baganator.API.Skins
local searches = Baganator.Constants.RefreshReason.Searches
local attached = {}

local function finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function textWidth(region)
    local font = region.GetFontString and region:GetFontString()
    local width = font and font.GetUnboundedStringWidth and font:GetUnboundedStringWidth()
    return finite(width) and width >= 0 and width or nil
end

-- Fit a whole configured row, as Bagshui did, instead of wrapping categories
-- according to their item counts. The binary search is bounded even for huge groups.
local function allocate(entries, budget)
    local total, maximum = 0, 1
    for _, entry in ipairs(entries) do
        total = total + math.max(1, entry.count)
        maximum = math.max(maximum, entry.count)
    end
    local low, high = math.max(1, math.ceil(total / budget)), maximum
    while low < high do
        local height, needed = math.floor((low + high) / 2), 0
        for _, entry in ipairs(entries) do needed = needed + math.max(1, math.ceil(entry.count / height)) end
        if needed > budget then low = height + 1 else high = height end
    end
    local widths, used = {}, 0
    for i, entry in ipairs(entries) do
        widths[i] = math.max(1, math.ceil(entry.count / low))
        used = used + widths[i]
    end
    while used < budget do
        local best, score
        for i, entry in ipairs(entries) do
            local ratio = entry.count / widths[i]
            if widths[i] < entry.count and (not score or ratio > score) then best, score = i, ratio end
        end
        if not best then break end
        widths[best], used = widths[best] + 1, used + 1
    end
    return widths
end

local function buildPlan(view, composed, bagWidth, profile, state)
    local layouts = view.activeLayouts
    local icon, padding = profile.bag_icon_size, profile.reduce_spacing and 1 or 4
    local spacing = profile.category_horizontal_spacing_2
    if type(layouts) ~= "table" or type(composed) ~= "table" or type(composed.details) ~= "table"
        or #layouts ~= #composed.details or not finite(bagWidth) or bagWidth < 1
        or not finite(icon) or icon <= 0 or not finite(spacing) or spacing < 0 then return end
    local pitch, header = icon + padding, profile.reduce_spacing and 3 or 6
    local width, gap = math.floor(bagWidth) * pitch - padding, spacing * pitch
    local indentStep = icon * 0.2 + padding
    if not finite(pitch) or not finite(width) or not finite(gap) or not finite(indentStep) then return end
    local hidden, toggled = profile.category_hidden, profile.category_section_toggled
    if type(hidden) ~= "table" or type(toggled) ~= "table" then return end
    state.rows, state.sections = state.rows or {}, state.sections or {}
    local blocks, dividers, rowID = {}, {}, 1
    local entries, rowIndent = {}, nil
    local function finishRow()
        blocks[#blocks + 1] = {kind = "row", entries = entries, id = rowID, indent = rowIndent or 0}
        entries, rowIndent, rowID = {}, nil, rowID + 1
    end
    local function indent(level) return math.min(math.max(0, level) * indentStep, width - icon) end
    for index, details in ipairs(composed.details) do
        local layout = layouts[index]
        if type(details) ~= "table" or type(details.section) ~= "table"
            or (type(layout) ~= "table" and type(layout) ~= "userdata") then return end
        local collapsed = layout.moveOffscreen
        for _, section in ipairs(details.section) do collapsed = collapsed or toggled[section] end
        if details.type == "divider" then
            finishRow()
            if layout.type == "divider" and not collapsed then
                if not layout.SetPoint or not layout.SetSize or not layout.ClearAllPoints or not layout.Show or not layout.Hide then return end
                blocks[#blocks + 1] = {kind = "divider", layout = layout, indent = indent(#details.section)}
                dividers[#dividers + 1] = layout
            end
        elseif details.type == "section" then
            finishRow()
            if not collapsed then
                local key = tostring(index) .. ":" .. tostring(details.source)
                if layout.type == "section" then
                    if not textWidth(layout) or not layout.SetPoint
                        or not layout.ClearAllPoints or not layout.SetSize or not layout.Show then return end
                    state.sections[key] = true
                    blocks[#blocks + 1] = {kind = "section", layout = layout, indent = indent(#details.section)}
                elseif state.sections[key] then
                    blocks[#blocks + 1] = {kind = "section", indent = indent(#details.section)}
                end
            end
        elseif details.type == "category" then
            if not collapsed and not hidden[details.source] then
                local x = indent(#details.section - 1)
                if rowIndent and rowIndent ~= x then finishRow() end
                local key = details.sourceKey
                local previous = state.rows[rowID]
                local reserved = key and previous and previous.widths[key]
                local count = layout.type == "category" and type(layout.buttons) == "table" and #layout.buttons or 0
                if count > 0 or reserved then
                    if type(key) ~= "string" then return end
                    local label = layout.associatedLabel
                    if count > 0 and (not layout.Flow or not layout.ClearAllPoints or not layout.SetPoint or not layout.SetSize
                        or not layout.Show or not label or not label.GetHeight or not label.GetFontString
                        or not textWidth(label) or not label.ClearAllPoints or not label.SetPoint
                        or not label.SetWidth or not label.Show or not finite(label:GetHeight()) or label:GetHeight() < 0) then return end
                    rowIndent = x
                    entries[#entries + 1] = {key = key, count = count, cols = reserved,
                        layout = count > 0 and layout or nil, label = count > 0 and label or nil}
                end
            end
        else return end
    end
    finishRow()

    local actions, offset, visualRow, pendingDivider = {}, 0, 1, nil
    local content, lastKind = false, nil
    local function separator()
        if pendingDivider and content then
            actions[#actions + 1] = {kind = "divider", layout = pendingDivider.layout,
                x = pendingDivider.indent, y = -offset, width = width - pendingDivider.indent}
            offset = offset + 1 + header
        end
        pendingDivider = nil
    end
    for _, block in ipairs(blocks) do
        if block.kind == "divider" then
            pendingDivider = block
        elseif block.kind == "section" then
            separator()
            if block.layout then
                actions[#actions + 1] = {kind = "section", layout = block.layout, x = block.indent, y = -offset,
                    width = math.min(width - block.indent, 20 + textWidth(block.layout)), row = visualRow}
            end
            offset, visualRow, content, lastKind = offset + 20 + header, visualRow + 1, true, "section"
        else
            local row = state.rows[block.id] or {widths = {}, heights = {}}
            state.rows[block.id] = row
            local available = width - block.indent
            local maxGroups = math.max(1, math.floor((available + padding + gap) / (pitch + gap)))
            local chunkCount = math.ceil(#block.entries / maxGroups)
            -- Entirely emptied rows keep their space until the next compaction.
            chunkCount = math.max(chunkCount, #row.heights)
            if chunkCount > 0 then separator() end
            for chunk = 1, chunkCount do
                local group = {}
                for i = (chunk - 1) * maxGroups + 1, math.min(chunk * maxGroups, #block.entries) do group[#group + 1] = block.entries[i] end
                local budget = math.floor((available + padding - gap * math.max(0, #group - 1)) / pitch)
                if budget < #group then return end
                local widths, used, allKnown, anyKnown = {}, 0, true, false
                for i, entry in ipairs(group) do
                    widths[i] = entry.cols or 1
                    used = used + widths[i]
                    allKnown = allKnown and entry.cols ~= nil
                    anyKnown = anyKnown or entry.cols ~= nil
                end
                if #group > 0 and (used > budget or not anyKnown) then
                    widths = allocate(group, budget)
                elseif not allKnown then
                    -- Use spare columns for a newly visible category without narrowing its neighbours.
                    local spare = budget - used
                    for i, entry in ipairs(group) do
                        if not entry.cols and spare > 0 then
                            local extra = math.min(spare, math.max(0, entry.count - 1))
                            widths[i], spare = widths[i] + extra, spare - extra
                        end
                    end
                end
                local labelHeight, itemRows = 0, 0
                for i, entry in ipairs(group) do
                    row.widths[entry.key] = widths[i]
                    itemRows = math.max(itemRows, math.ceil(entry.count / widths[i]))
                    labelHeight = math.max(labelHeight, entry.label and entry.label:GetHeight() or 0)
                end
                local height = math.max(row.heights[chunk] or 0, itemRows * pitch + labelHeight + header * 1.5)
                if not finite(height) then return end
                row.heights[chunk] = height
                local x = block.indent
                for i, entry in ipairs(group) do
                    local groupWidth = widths[i] * pitch - padding
                    if x + groupWidth > width + 0.01 then return end
                    if entry.layout then
                        actions[#actions + 1] = {kind = "category", layout = entry.layout, label = entry.label,
                            cols = widths[i], x = x, y = -offset, width = groupWidth,
                            height = height - labelHeight - header * 1.5, labelHeight = labelHeight,
                            labelWidth = math.min(textWidth(entry.label), groupWidth + gap, width - x), row = visualRow}
                    end
                    x = x + groupWidth + gap + padding
                end
                offset, visualRow, content, lastKind = offset + height, visualRow + 1, true, "row"
            end
        end
    end
    local bottom = profile.reduce_spacing and 4 or 2
    if not finite(offset) then return end
    return {actions = actions, dividers = dividers, width = width,
        height = math.max(1, offset - (lastKind == "row" and header / 2 or 0) - header + bottom), header = header}
end

local function applyPlan(plan)
    for _, divider in ipairs(plan.dividers) do divider:Hide() end
    for _, action in ipairs(plan.actions) do
        local layout = action.layout
        layout:ClearAllPoints()
        if action.kind == "category" then
            layout:Flow(action.cols)
            action.label:ClearAllPoints()
            action.label:SetPoint("TOPLEFT", action.x, action.y)
            action.label:SetWidth(action.labelWidth)
            action.label:Show()
            layout:SetPoint("TOPLEFT", action.x, action.y - action.labelHeight - plan.header / 2)
            layout:SetSize(action.width, action.height)
        else
            layout:SetPoint("TOPLEFT", action.x, action.y)
            layout:SetSize(action.width, action.kind == "section" and 20 or 1)
        end
        layout.row, layout.visible = action.row, true
        layout:Show()
    end
end

local function request(entry)
    if not Bags.ManagedProfile() then return end
    entry.view.refreshState[searches] = true
    if entry.queued then return end
    entry.queued = true
    C_Timer.After(0, function()
        entry.queued = nil
        if entry.view:IsVisible() and Bags.ManagedProfile() then Baganator.API.RequestItemButtonsRefresh({searches}) end
    end)
end

local function reset(entry, redraw)
    entry.state, entry.context = nil, nil
    if not Bags.ManagedProfile() then return end
    entry.manager.emptySlotsComposed = nil
    if redraw then request(entry) else entry.view.refreshState[searches] = true end
end

local function attach(view)
    local manager = view and view.LayoutManager
    if not manager or attached[manager] or type(manager.Display) ~= "function" or type(view.refreshState) ~= "table" then return end
    local entry = {view = view, manager = manager}
    attached[manager] = entry
    local original = manager.Display
    manager.Display = function(self, bagWidth, bagIndexes, bagTypes, composed, ...)
        local width, height, first, last = original(self, bagWidth, bagIndexes, bagTypes, composed, ...)
        local profile = Bags.ManagedProfile()
        if not profile then entry.state, entry.context = nil, nil return width, height, first, last end
        if type(bagIndexes) ~= "table" or type(bagTypes) ~= "table" then return width, height, first, last end
        local context = {profile = profile, character = view.lastCharacter, live = view.isLive,
            tab = view.currentTab, indexes = table.concat(bagIndexes, ","), types = table.concat(bagTypes, ","), width = bagWidth, grouping = view.isGrouping,
            icon = profile.bag_icon_size, spacing = profile.category_horizontal_spacing_2, reduced = profile.reduce_spacing,
            emptyTop = profile.bag_empty_space_at_top, keyring = profile.hide_special_container.keyring}
        if not entry.context or entry.context.profile ~= profile or not Bags.Same(context, entry.context) then entry.state = nil end
        entry.context = context
        local state = CopyTable(entry.state or {})
        local plan = buildPlan(view, composed, bagWidth, profile, state)
        if not plan then entry.state = nil return width, height, first, last end
        applyPlan(plan)
        -- Add/remove targets use the normal geometry as a starting point only.
        if not (view.addToCategoryMode and self.showAddButtons) then entry.state = state end
        return plan.width, plan.height, first, last
    end
    view:HookScript("OnHide", function() entry.sortRequested = nil reset(entry, false) end)
    local function afterSort()
        if entry.sortQueued then return end
        entry.sortQueued = true
        C_Timer.After(0, function()
            entry.sortQueued = nil
            local sorter = view.sortManager
            if sorter and (sorter.timer or (sorter.GetScript and sorter:GetScript("OnUpdate"))) then return end
            if entry.sortRequested then entry.sortRequested = nil reset(entry, true) end
        end)
    end
    if type(view.CombineStacksAndSort) == "function" then
        hooksecurefunc(view, "CombineStacksAndSort", function()
            if Bags.ManagedProfile() and not InCombatLockdown() then entry.sortRequested = true afterSort() end
        end)
        if view.sortManager and type(view.sortManager.Apply) == "function" then
            hooksecurefunc(view.sortManager, "Apply", function() if entry.sortRequested then afterSort() end end)
        end
    end
    request(entry)
end

local function track(details)
    if details.regionType ~= "ButtonFrame" or not details.tags then return end
    local tag, frame = details.tags[1], details.region
    if tag ~= "backpack" and tag ~= "bank" then return end
    local function ready() attach(tag == "bank" and frame.Character or frame) end
    ready()
    frame:HookScript("OnShow", ready)
    C_Timer.After(0, ready)
end
for _, details in ipairs(skins.GetAllFrames()) do track(details) end
skins.RegisterListener(track)
callbacks:RegisterCallback("SettingChanged", function(_, key)
    if key ~= nil and type(key) ~= "string" then return end
    if not key or key:match("^category_") or key:match("view_width$") or key == "bag_icon_size"
        or key == "reduce_spacing" or key == "bag_empty_space_at_top" or key == "reverse_groups_sort_order"
        or key == "current_skin" or key == "hide_special_container" then
        for _, entry in pairs(attached) do reset(entry, true) end
    end
end)
callbacks:RegisterCallback("SpecialBagToggled", function()
    for _, entry in pairs(attached) do if entry.view.location == "backpack" then reset(entry, true) end end
end)
