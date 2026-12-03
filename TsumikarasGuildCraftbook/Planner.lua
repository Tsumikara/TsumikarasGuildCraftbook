local _, addon = ...
local T, theme = addon.Translate, addon.theme
local planner = {}
addon.planner = planner

local function craftsPerPoint(recipe, skill)
    if skill >= recipe.grey then return nil end
    if skill < recipe.yellow then return 1 end
    if skill < recipe.green then return 2 end
    return 4
end

function planner.Build(recipes, start, target, inventory)
    local steps, total = {}, {}
    local skill = start
    while skill < target do
        local best, bestAmount, bestMissing
        for _, recipe in ipairs(recipes) do
            local amount = craftsPerPoint(recipe, skill)
            if amount then
                local missing = 0
                for id, quantity in pairs(recipe.materials) do
                    local remaining = math.max(0, (inventory[id] or 0) - (total[id] or 0))
                    missing = missing + math.max(0, quantity * amount - remaining)
                end
                if not best or missing < bestMissing or (missing == bestMissing
                    and (amount < bestAmount or (amount == bestAmount and recipe.id < best.id))) then
                    best, bestAmount, bestMissing = recipe, amount, missing
                end
            end
        end
        if not best then break end
        local step = steps[#steps]
        if not step or step.id ~= best.id then
            step = { id = best.id, name = best.name, from = skill, count = 0 }
            steps[#steps + 1] = step
        end
        step.count, step.to = step.count + bestAmount, skill + 1
        step.estimated = step.estimated or bestAmount > 1
        for id, quantity in pairs(best.materials) do total[id] = (total[id] or 0) + quantity * bestAmount end
        skill = skill + 1
    end
    return steps, total, skill
end

local frame, output, scroll, scrollBody, targetBox, context, status, openRecipe
local targetProfession
local stepButtons = {}

local function showLines(lines, steps)
    local offset = 0
    for index, step in ipairs(steps or {}) do
        local control = stepButtons[index]
        if not control then
            control = theme.CreateButton(scrollBody, "", function(self)
                if openRecipe and openRecipe(self.step.id, self.step.count) then
                    planner.Hide()
                else
                    status:SetText(T("Dieses Rezept ist gerade nicht im Herstellungsreiter verfügbar."))
                end
            end)
            stepButtons[index] = control
        end
        local count = step.estimated and T("ca. %d×"):format(step.count) or ("%d×"):format(step.count)
        local prefix = index == 1 and (T("Als Nächstes") .. " · ") or ""
        control.step = step
        control:SetText(("%s%d–%d · %s %s"):format(prefix, step.from, step.to, count, step.name))
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", 0, -offset)
        control:SetSize(474, 26)
        control:Show()
        offset = offset + 29
    end
    for index = #(steps or {}) + 1, #stepButtons do stepButtons[index]:Hide() end
    output:ClearAllPoints()
    output:SetPoint("TOPLEFT", 0, -offset)
    output:SetText(table.concat(lines, "\n"))
    scrollBody:SetHeight(math.max(1, offset + output:GetStringHeight() + 8))
    scroll:UpdateScrollChildRect()
    scroll:SetVerticalScroll(0)
end

local function updatePlan()
    if not context then return end
    local profession, skill, cap, entries = context()
    local lines = {}
    showLines(lines)
    if not profession or not skill then
        status:SetText(T("Wähle zuerst ein gelerntes Rezept des Berufs."))
        return
    end
    local target = math.floor(targetBox:GetNumber() or 0)
    if target <= skill then
        status:SetText(T("Das Skillziel muss über deinem aktuellen Skill liegen."))
        return
    end
    local recipes, inventory = {}, {}
    local catalog = addon.recipes[profession] or {}
    for _, entry in ipairs(entries) do
        local data = catalog[entry.id]
        if data and next(data.r) and (data.c or data.d) then
            local yellow = data.c and data.c[1] or data.d[2]
            local grey = data.c and data.c[2] or data.d[4]
            local green = data.c and math.floor((yellow + grey) / 2) or data.d[3]
            if grey > skill then
                recipes[#recipes + 1] = { id = entry.id, name = entry.name, yellow = yellow, green = green,
                    grey = grey, materials = data.r }
                for id in pairs(data.r) do
                    if inventory[id] == nil then inventory[id] = C_Item.GetItemCount(id) or 0 end
                end
            end
        end
    end
    local limit = cap and cap > 0 and math.min(target, cap) or target
    local steps, total, reached = planner.Build(recipes, skill, limit, inventory)
    status:SetText(T("Skill %d–%d · Ziel %d"):format(skill, reached, target))
    if reached < limit then
        lines[#lines + 1] = T("Ab hier fehlt ein gelerntes Rezept mit bekannten Planungsdaten.")
    elseif limit < target then
        lines[#lines + 1] = T("Für das höhere Ziel brauchst du den nächsten Berufsrang.")
    end
    if next(total) then
        local items = {}
        for id in pairs(total) do items[#items + 1] = id end
        table.sort(items)
        lines[#lines + 1] = ""
        lines[#lines + 1] = "|cffffd361" .. T("Materialien für den Plan") .. "|r"
        for _, id in ipairs(items) do
            local onHand = inventory[id] or 0
            local name = C_Item.GetItemNameByID(id) or T("Gegenstand #%d"):format(id)
            local record = addon.auctionPrices.Get(id)
            local price = record and T("Je Stück: %s"):format(addon.auctionPrices.Money(record.price)) or T("Kein Preis")
            lines[#lines + 1] = T("%s · %d benötigt · %d vorhanden · %s"):format(name, total[id], onHand, price)
        end
    end
    showLines(lines, steps)
end

local function createWindow()
    frame = CreateFrame("Frame", "TsumikarasGuildCraftbookLevelPlanner", UIParent, "BackdropTemplate")
    frame:SetSize(535, 420)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    local header = theme.ApplyWindow(frame)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    theme.AddTitle(header, "Levelplaner")
    tinsert(UISpecialFrames, frame:GetName())
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", 18, -56)
    addon.BindText(label, "SetText", "Skillziel")
    targetBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    targetBox:SetPoint("LEFT", label, "RIGHT", 12, 0)
    targetBox:SetSize(64, 24)
    targetBox:SetAutoFocus(false)
    targetBox:SetNumeric(true)
    targetBox:SetMaxLetters(3)
    targetBox:SetScript("OnTextChanged", function(self, userInput)
        if not userInput or not targetProfession then return end
        local target = self:GetNumber()
        if target <= 0 then return end
        local settings = addon.GetSettings()
        settings.plannerGoals = settings.plannerGoals or {}
        settings.plannerGoals[targetProfession] = target
    end)
    targetBox:SetScript("OnEnterPressed", function(self) self:ClearFocus(); updatePlan() end)
    targetBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local refresh = theme.CreateButton(frame, "Plan aktualisieren", updatePlan)
    refresh:SetPoint("LEFT", targetBox, "RIGHT", 12, 0)
    refresh:SetSize(154, 26)
    status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    status:SetPoint("TOPLEFT", 18, -91)
    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 18, -114)
    addon.BindText(hint, "SetText", "Die Mengen für gelbe und grüne Rezepte sind Schätzungen.")
    scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, -139)
    scroll:SetPoint("BOTTOMRIGHT", -36, 19)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local position = self:GetVerticalScroll() - delta * 42
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), position)))
    end)
    scrollBody = CreateFrame("Frame", nil, scroll)
    scrollBody:SetSize(481, 1)
    scroll:SetScrollChild(scrollBody)
    output = scrollBody:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    output:SetPoint("TOPLEFT")
    output:SetWidth(475)
    output:SetJustifyH("LEFT")
    output:SetJustifyV("TOP")
    output:SetWordWrap(true)
end

function planner.Show(getContext, selectRecipe)
    local profession, skill, cap, _, goal = getContext()
    if not profession or not skill then return end
    if not frame then createWindow() end
    context, openRecipe = getContext, selectRecipe
    targetProfession = profession
    local goals = addon.GetSettings().plannerGoals
    local savedTarget = goals and goals[profession]
    targetBox:SetNumber(savedTarget or (goal and goal > skill and goal)
        or math.min(skill + 10, cap and cap > 0 and cap or skill + 10))
    frame:Show()
    frame:Raise()
    updatePlan()
end

function planner.Hide()
    if frame then
        frame:StopMovingOrSizing()
        frame:Hide()
    end
end

local profitWindow, profitScroll, profitBody, profitEmpty, profitRefresh
local profitRows = {}

local function reagentCosts(entry, schema)
    if schema and schema.reagentSlotSchematics then
        local reagents = {}
        for _, slot in ipairs(schema.reagentSlotSchematics) do
            if slot.required then
                local option = slot.reagents and slot.reagents[1]
                if not option or not option.itemID or option.itemID <= 0 or #slot.reagents ~= 1
                    or not slot.quantityRequired then return end
                reagents[option.itemID] = (reagents[option.itemID] or 0) + slot.quantityRequired
            end
        end
        return reagents
    end
    local catalog = addon.recipes[entry.baseProfession]
    return catalog and catalog[entry.id] and catalog[entry.id].r
end

function planner.EstimateProfit(entry)
    if entry.isEnchant then return end
    local trade = C_TradeSkillUI
    local schema
    if trade and trade.GetRecipeSchematic then
        local ok, value = pcall(trade.GetRecipeSchematic, entry.id, false, entry.recipeLevel)
        if ok then schema = value end
    end
    local output = schema and schema.outputItemID or entry.outputItemID
    local count = schema and schema.quantityMin or entry.outputQuantity
    local result = { name = entry.name, profession = entry.group, id = entry.id }
    if not output or output <= 0 or not count or count < 1 then return result end
    result.output = output
    local sale = addon.auctionPrices.Get(output)
    local reagents = reagentCosts(entry, schema)
    if not reagents then return result end
    local materialValue, purchase, missingValue, missingPurchase = 0, 0, false, false
    for id, quantity in pairs(reagents) do
        local price = addon.auctionPrices.Get(id)
        local needed = math.max(0, quantity - (C_Item.GetItemCount(id) or 0))
        if price then
            materialValue = materialValue + price.price * quantity
            purchase = purchase + price.price * needed
        else
            missingValue = true
            missingPurchase = missingPurchase or needed > 0
        end
    end
    if not missingPurchase then result.purchase = purchase end
    if sale and not missingValue then result.profit = sale.price * count - materialValue end
    return result
end

local profitRowHeight = 29
local profitWidth = 685
local function profitCell(parent, font, left, width, align)
    local cell = parent:CreateFontString(nil, "OVERLAY", font)
    cell:SetPoint("TOPLEFT", left, 0)
    cell:SetSize(width, profitRowHeight)
    cell:SetJustifyH(align)
    cell:SetJustifyV("MIDDLE")
    cell:SetMaxLines(1)
    return cell
end

local function refreshProfit()
    if not profitWindow or not profitWindow:IsShown() then return end
    local estimates = {}
    for _, snapshot in pairs(addon.GetSettings().recipeSnapshots or {}) do
        for _, entry in ipairs(snapshot.craftable or {}) do
            local estimate = planner.EstimateProfit(entry)
            if estimate then estimates[#estimates + 1] = estimate end
        end
    end
    table.sort(estimates, function(a, b)
        if a.profit ~= b.profit then
            if a.profit == nil then return false end
            if b.profit == nil then return true end
            return a.profit > b.profit
        end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    local function money(value)
        if not value then return "—" end
        return (value < 0 and "−" or "") .. addon.auctionPrices.Money(math.abs(value))
    end
    local contrast = addon.GetSettings().highContrast
    for index, estimate in ipairs(estimates) do
        local row = profitRows[index]
        if not row then
            row = CreateFrame("Frame", nil, profitBody)
            row:SetSize(profitWidth, profitRowHeight)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * profitRowHeight)
            row.background = row:CreateTexture(nil, "BACKGROUND")
            row.background:SetAllPoints()
            local divider = row:CreateTexture(nil, "ARTWORK")
            divider:SetPoint("BOTTOMLEFT")
            divider:SetPoint("BOTTOMRIGHT")
            divider:SetHeight(1)
            divider:SetColorTexture(0.52, 0.41, 0.24, 0.42)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetPoint("LEFT", 7, 0)
            row.icon:SetSize(20, 20)
            row.name = profitCell(row, "GameFontHighlight", 34, 300, "LEFT")
            row.profit = profitCell(row, "GameFontHighlight", 346, 138, "RIGHT")
            row.purchase = profitCell(row, "GameFontHighlight", 502, 172, "RIGHT")
            profitRows[index] = row
        end
        row.background:SetColorTexture(contrast and 0.16 or 0.28, contrast and 0.16 or 0.23,
            contrast and 0.16 or 0.15, index % 2 == 0 and 0.42 or 0.13)
        local output = estimate.output
        row.icon:SetTexture(output and C_Item.GetItemIconByID(output) or 134400)
        row.name:SetText((output and C_Item.GetItemNameByID(output)) or estimate.name)
        local profit = estimate.profit
        row.profit:SetText((profit and profit > 0 and "+" or "") .. money(profit))
        if not contrast and profit and profit > 0 then
            row.profit:SetTextColor(0.53, 0.91, 0.57)
        elseif not contrast and profit and profit < 0 then
            row.profit:SetTextColor(1, 0.57, 0.46)
        else
            row.profit:SetTextColor(1, 1, 1)
        end
        local purchase = estimate.purchase
        row.purchase:SetText(purchase == nil and T("Keine Schätzung")
            or purchase == 0 and T("Alles vorhanden")
            or T("Ca. %s"):format(money(purchase)))
        row:Show()
    end
    for index = #estimates + 1, #profitRows do profitRows[index]:Hide() end
    profitBody:SetHeight(math.max(1, #estimates * profitRowHeight))
    profitScroll:UpdateScrollChildRect()
    profitScroll:SetVerticalScroll(math.min(profitScroll:GetVerticalScroll(), profitScroll:GetVerticalScrollRange()))
    profitEmpty:SetShown(#estimates == 0)
    theme.PaintButton(profitRefresh, false, addon.GetSettings().highContrast)
end

function planner.ShowProfit()
    if not profitWindow then
        profitWindow = CreateFrame("Frame", "TsumikarasGuildCraftbookProfitPlanner", UIParent, "BackdropTemplate")
        profitWindow:SetSize(740, 410)
        profitWindow:SetPoint("CENTER")
        profitWindow:SetFrameStrata("FULLSCREEN_DIALOG")
        profitWindow:SetClampedToScreen(true)
        profitWindow:SetMovable(true)
        profitWindow:EnableMouse(true)
        local header = theme.ApplyWindow(profitWindow)
        header:EnableMouse(true)
        header:RegisterForDrag("LeftButton")
        header:SetScript("OnDragStart", function() profitWindow:StartMoving() end)
        header:SetScript("OnDragStop", function() profitWindow:StopMovingOrSizing() end)
        theme.AddTitle(header, "Profitplaner")
        tinsert(UISpecialFrames, profitWindow:GetName())
        local close = CreateFrame("Button", nil, profitWindow, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        local note = profitWindow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        note:SetPoint("TOPLEFT", 18, -57)
        addon.BindText(note, "SetText", "Je Herstellung · Gewinn vor Gebühren · Zukauf nur für fehlende Materialien")
        profitRefresh = theme.CreateButton(profitWindow, "Aktualisieren", refreshProfit)
        profitRefresh:SetSize(125, 24)
        profitRefresh:SetPoint("TOPRIGHT", -18, -49)
        local columns = CreateFrame("Frame", nil, profitWindow)
        columns:SetPoint("TOPLEFT", 18, -80)
        columns:SetSize(profitWidth, profitRowHeight)
        local columnBackground = columns:CreateTexture(nil, "BACKGROUND")
        columnBackground:SetAllPoints()
        columnBackground:SetColorTexture(0.49, 0.36, 0.18, 0.35)
        addon.BindText(profitCell(columns, "GameFontNormal", 7, 327, "LEFT"), "SetText", "Gegenstand")
        addon.BindText(profitCell(columns, "GameFontNormal", 346, 138, "RIGHT"), "SetText", "Gewinn")
        addon.BindText(profitCell(columns, "GameFontNormal", 502, 172, "RIGHT"), "SetText", "Zukaufkosten")
        profitScroll = CreateFrame("ScrollFrame", nil, profitWindow, "UIPanelScrollFrameTemplate")
        profitScroll:SetPoint("TOPLEFT", columns, "BOTTOMLEFT")
        profitScroll:SetPoint("BOTTOMRIGHT", -35, 18)
        profitBody = CreateFrame("Frame", nil, profitScroll)
        profitBody:SetSize(profitWidth, 1)
        profitScroll:SetScrollChild(profitBody)
        profitEmpty = profitWindow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        profitEmpty:SetPoint("TOPLEFT", 24, -120)
        addon.BindText(profitEmpty, "SetText", "Noch keine gelernten Rezepte gespeichert.")
        addon.OnLanguageChanged(refreshProfit)
    end
    profitWindow:Show()
    profitWindow:Raise()
    refreshProfit()
end

function planner.HideProfit()
    if not profitWindow then return end
    profitWindow:StopMovingOrSizing()
    profitWindow:Hide()
end
