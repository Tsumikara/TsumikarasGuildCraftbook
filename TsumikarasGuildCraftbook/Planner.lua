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
    addon.OnLanguageChanged(function()
        if frame:IsShown() then updatePlan() end
    end)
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

local materialWindow, materialScroll, materialBody, materialSummary
local projectMenu, projectName
local recipeRows, ingredientRows = {}, {}

local function accountMaterials()
    BerufskompassForeverAccount = BerufskompassForeverAccount or {}
    local account = BerufskompassForeverAccount
    account.materials = account.materials or { projects = {}, characters = {}, nextProject = 0 }
    return account.materials
end

local function materialsState()
    local settings = addon.GetSettings()
    settings.materialList = settings.materialList or { recipes = {} }
    return settings.materialList
end

local function activeProject()
    local account, legacy = accountMaterials(), materialsState()
    local guid = UnitGUID("player")
    if guid and legacy.recipes and next(legacy.recipes) then
        local key = "legacy:" .. guid
        if not account.projects[key] then
            account.projects[key] = { owner = UnitName("player"), recipes = legacy.recipes }
        end
        account.selected = account.selected or key
        legacy.recipes = {}
    end
    local key = account.selected or "default"
    if not account.projects[key] then account.projects[key] = { recipes = {} } end
    return account.projects[key]
end

local function projectLabel(project)
    return project.name or (project.owner and T("Materialliste · %s"):format(project.owner)) or T("Materialliste")
end

local function scanStock(first, last, tabs)
    local items = {}
    for index = first, last do
        local bag = tabs and tabs[index] or index
        local slots = C_Container.GetContainerNumSlots(bag) or 0
        if (tabs or index == 0) and slots == 0 then return end
        for slot = 1, slots do
            local item = C_Container.GetContainerItemInfo(bag, slot)
            if item then
                local id, count = item.itemID, item.stackCount
                if issecretvalue and (issecretvalue(id) or issecretvalue(count)) then return end
                if id then items[id] = (items[id] or 0) + (count or 1) end
            end
        end
    end
    return items
end

local bankOpen, stockQueued
local function refreshStock()
    local guid = UnitGUID("player")
    if not guid then return end
    local characters = accountMaterials().characters
    local stock = characters[guid] or {}
    characters[guid] = stock
    local name, realm = UnitFullName("player")
    stock.name = name and (realm and realm ~= "" and (name .. "-" .. realm) or name) or stock.name
    local bags = scanStock(0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4)
    if bags then stock.bags, stock.bagsAt = bags, time() end
    if bankOpen and C_Bank and C_Bank.CanViewBank(Enum.BankType.Character) then
        local kind = Enum.BankType.Character
        local tabs = C_Bank.FetchPurchasedBankTabIDs(kind)
        if tabs and #tabs > 0 and #tabs == C_Bank.FetchNumPurchasedBankTabs(kind) then
            local bank = scanStock(1, #tabs, tabs)
            if bank then stock.bank, stock.bankAt = bank, time() end
        end
    end
end

function planner.MaterialStock(id, includeLocations)
    local current = UnitGUID("player")
    local total, other, locations = 0, 0, {}
    for guid, stock in pairs(accountMaterials().characters) do
        local bags = stock.bags and stock.bags[id] or 0
        local bank = stock.bank and stock.bank[id] or 0
        total = total + bags + bank
        if guid ~= current then other = other + bags + bank end
        if includeLocations and bags + bank > 0 then
            locations[#locations + 1] = {
                name = stock.name or "?", bags = bags, bank = bank,
                bagsAt = stock.bagsAt, bankAt = stock.bankAt,
            }
        end
    end
    return total, other, locations
end

function planner.AddStockTooltip(tooltip, id)
    local total, _, locations = planner.MaterialStock(id, true)
    if total == 0 then return end
    tooltip:AddLine(T("Gespeicherter Bestand: %d"):format(total), 1, 0.82, 0.32)
    table.sort(locations, function(a, b) return a.name < b.name end)
    for _, stock in ipairs(locations) do
        tooltip:AddLine(stock.name, 1, 1, 1)
        if stock.bags > 0 then
            tooltip:AddLine(T("Taschen: %d · %s"):format(stock.bags, date(T("%d.%m %H:%M"), stock.bagsAt)), 0.8, 0.8, 0.8)
        end
        if stock.bank > 0 then
            tooltip:AddLine(T("Bank: %d · %s"):format(stock.bank, date(T("%d.%m %H:%M"), stock.bankAt)), 0.8, 0.8, 0.8)
        end
    end
end

local stockEvents = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED",
    "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_LOGOUT" }) do
    stockEvents:RegisterEvent(event)
end
stockEvents:SetScript("OnEvent", function(_, event)
    if event == "BANKFRAME_OPENED" then bankOpen = true end
    if event == "BANKFRAME_CLOSED" then bankOpen = false end
    if event == "PLAYER_LOGOUT" then refreshStock(); return end
    if stockQueued then return end
    stockQueued = true
    C_Timer.After(0, function()
        stockQueued = false
        refreshStock()
        planner.RefreshMaterials()
    end)
end)

function planner.AddMaterials(entry, amount)
    local schema
    local trade = C_TradeSkillUI
    if trade and trade.GetRecipeSchematic then
        local ok, value = pcall(trade.GetRecipeSchematic, entry.id, false, entry.recipeLevel)
        if ok then schema = value end
    end
    local reagents = reagentCosts(entry, schema)
    if not reagents or not next(reagents) then return false end
    local key = ("%d:%d"):format(entry.baseProfession, entry.id)
    local saved = activeProject().recipes
    local previous = saved[key]
    saved[key] = { id = entry.id, name = entry.name, reagents = reagents,
        amount = math.min(9999, math.floor(amount) + (previous and previous.amount or 0)) }
    planner.ShowMaterials()
    return true
end

function planner.MaterialTotals(recipes)
    local total = {}
    for _, recipe in pairs(recipes) do
        for id, quantity in pairs(recipe.reagents) do
            total[id] = (total[id] or 0) + quantity * recipe.amount
        end
    end
    return total
end

local function materialLabel(parent, x, y, width, font)
    local line = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    line:SetPoint("TOPLEFT", x, y)
    line:SetWidth(width)
    line:SetJustifyH("LEFT")
    return line
end

function planner.RefreshMaterials()
    if not materialWindow or not materialWindow:IsShown() then return end
    local project = activeProject()
    local recipes = project.recipes
    projectMenu:SetDefaultText(projectLabel(project))
    local keys = {}
    for key in pairs(recipes) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b)
        if recipes[a].name == recipes[b].name then return a < b end
        return recipes[a].name < recipes[b].name
    end)
    local contrast = addon.GetSettings().highContrast
    local offset = 0
    for index, key in ipairs(keys) do
        local row = recipeRows[index]
        if not row then
            row = CreateFrame("Frame", nil, materialBody)
            row:SetSize(356, 28)
            row.name = materialLabel(row, 0, -7, 218)
            row.name:SetMaxLines(1)
            row.amount = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
            row.amount:SetPoint("TOPLEFT", 225, -2)
            row.amount:SetSize(42, 23)
            row.amount:SetAutoFocus(false)
            row.amount:SetNumeric(true)
            row.amount:SetMaxLetters(4)
            row.amount:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
            row.amount:SetScript("OnEscapePressed", function(self)
                local recipe = row.project.recipes[row.key]
                if recipe then self:SetNumber(recipe.amount) end
                self:ClearFocus()
            end)
            row.amount:SetScript("OnEditFocusLost", function(self)
                local recipe = row.project.recipes[row.key]
                if not recipe then return end
                recipe.amount = math.max(1, self:GetNumber())
                planner.RefreshMaterials()
            end)
            row.remove = theme.CreateButton(row, "Entfernen", function()
                row.project.recipes[row.key] = nil
                planner.RefreshMaterials()
            end)
            row.remove:SetSize(78, 23)
            row.remove:SetPoint("TOPRIGHT", 0, -2)
            recipeRows[index] = row
        end
        row.key, row.project = key, project
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -offset)
        local recipe = recipes[key]
        row.name:SetText(C_Spell.GetSpellName(recipe.id) or recipe.name)
        if not row.amount:HasFocus() then row.amount:SetNumber(recipe.amount) end
        theme.PaintButton(row.remove, false, contrast)
        row:Show()
        offset = offset + 28
    end
    for index = #keys + 1, #recipeRows do recipeRows[index]:Hide() end

    local total = planner.MaterialTotals(recipes)
    local ids, names = {}, {}
    for id in pairs(total) do
        ids[#ids + 1] = id
        names[id] = C_Item.GetItemNameByID(id) or T("Gegenstand #%d"):format(id)
    end
    table.sort(ids, function(a, b)
        if names[a] == names[b] then return a < b end
        return names[a] < names[b]
    end)
    local subtotal, priced, incomplete, missing = 0, false, false, false
    offset = offset + 10
    for index, id in ipairs(ids) do
        local row = ingredientRows[index]
        if not row then
            row = CreateFrame("Frame", nil, materialBody)
            row:SetSize(356, 42)
            row.background = row:CreateTexture(nil, "BACKGROUND")
            row.background:SetPoint("TOPLEFT")
            row.background:SetPoint("BOTTOMRIGHT", -1, 2)
            row.icon = addon.CreateMaterialIcon(row, 26, 5)
            row.name = materialLabel(row, 37, -4, 314, "GameFontNormal")
            row.name:SetMaxLines(1)
            row.details = materialLabel(row, 37, -22, 314)
            ingredientRows[index] = row
        end
        local owned = planner.MaterialStock(id)
        local needed = math.max(0, total[id] - owned)
        local price = addon.auctionPrices.Get(id)
        local unit = price and T("Je Stück: %s"):format(addon.auctionPrices.Money(price.price)) or T("Kein Preis")
        if needed > 0 then
            missing = true
            if price then
                subtotal, priced = subtotal + needed * price.price, true
            else
                incomplete = true
            end
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -offset)
        if needed == 0 then
            row.background:SetColorTexture(0.10, 0.26, 0.14, 0.88)
        elseif owned == 0 then
            row.background:SetColorTexture(0.32, 0.10, 0.10, 0.88)
        else
            row.background:SetColorTexture(0.33, 0.26, 0.09, 0.88)
        end
        row.itemID = id
        row.icon:SetTexture(C_Item.GetItemIconByID(id) or 134400)
        row.name:SetText(names[id])
        row.details:SetText(T("%d benötigt · %d erfasst · %s"):format(total[id], owned, unit))
        row:Show()
        offset = offset + 42
    end
    for index = #ids + 1, #ingredientRows do ingredientRows[index]:Hide() end
    materialBody:SetHeight(math.max(1, offset))
    materialScroll:UpdateScrollChildRect()
    materialScroll:SetVerticalScroll(math.min(materialScroll:GetVerticalScroll(), materialScroll:GetVerticalScrollRange()))
    materialSummary:SetText(#keys == 0 and T("Füge Rezepte über „Zur Materialliste“ hinzu.")
        or not missing and T("Alles vorhanden")
        or priced and T(incomplete and "Teilsumme: %s" or "Einkauf ca. %s"):format(addon.auctionPrices.Money(subtotal))
        or T("Keine Schätzung"))
end

function planner.ShowMaterials()
    refreshStock()
    if not materialWindow then
        materialWindow = CreateFrame("Frame", "TsumikarasGuildCraftbookMaterialList", UIParent, "BackdropTemplate")
        materialWindow:SetSize(410, 435)
        materialWindow:SetFrameStrata("FULLSCREEN_DIALOG")
        materialWindow:SetToplevel(true)
        materialWindow:SetClampedToScreen(true)
        materialWindow:SetMovable(true)
        materialWindow:EnableMouse(true)
        materialWindow:SetScript("OnMouseDown", materialWindow.Raise)
        local saved = materialsState()
        if saved.x and saved.y then
            materialWindow:SetPoint("TOPLEFT", UIParent, "TOPLEFT", saved.x, saved.y)
        else
            materialWindow:SetPoint("LEFT", UIParent, "LEFT", 24, 0)
        end
        local header = theme.ApplyWindow(materialWindow)
        header:EnableMouse(true)
        header:RegisterForDrag("LeftButton")
        header:SetScript("OnDragStart", function()
            materialWindow:Raise()
            materialWindow:StartMoving()
        end)
        header:SetScript("OnDragStop", function()
            materialWindow:StopMovingOrSizing()
            saved.x = materialWindow:GetLeft() - UIParent:GetLeft()
            saved.y = materialWindow:GetTop() - UIParent:GetTop()
        end)
        theme.AddTitle(header, "Materialliste")
        local close = CreateFrame("Button", nil, materialWindow, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        projectMenu = CreateFrame("DropdownButton", nil, materialWindow, "WowStyle1DropdownTemplate")
        projectMenu:SetPoint("TOPLEFT", 16, -55)
        projectMenu:SetSize(180, 25)
        projectMenu:SetupMenu(function(_, root)
            local account = accountMaterials()
            local keys = {}
            for key in pairs(account.projects) do keys[#keys + 1] = key end
            table.sort(keys, function(a, b)
                local left, right = projectLabel(account.projects[a]), projectLabel(account.projects[b])
                if left == right then return a < b end
                return left < right
            end)
            for _, key in ipairs(keys) do
                root:CreateButton(projectLabel(account.projects[key]), function()
                    account.selected = key
                    planner.RefreshMaterials()
                end)
            end
        end)
        projectName = CreateFrame("EditBox", nil, materialWindow, "InputBoxTemplate")
        projectName:SetPoint("LEFT", projectMenu, "RIGHT", 12, 0)
        projectName:SetSize(112, 23)
        projectName:SetMaxLetters(32)
        projectName:SetAutoFocus(false)
        projectName:SetTextInsets(4, 4, 0, 0)
        projectName:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(T("Projektname"))
            GameTooltip:Show()
        end)
        projectName:SetScript("OnLeave", function(self)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        local function createProject()
            local name = projectName:GetText():match("^%s*(.-)%s*$")
            if name == "" then return end
            local account = accountMaterials()
            account.nextProject = account.nextProject + 1
            local key = tostring(account.nextProject)
            account.projects[key] = { name = name, recipes = {} }
            account.selected = key
            projectName:SetText("")
            projectName:ClearFocus()
            planner.RefreshMaterials()
        end
        projectName:SetScript("OnEnterPressed", createProject)
        projectName:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        local newProject = theme.CreateButton(materialWindow, T("Neu"), createProject)
        newProject:SetPoint("LEFT", projectName, "RIGHT", 7, 0)
        newProject:SetSize(60, 25)
        materialScroll = CreateFrame("ScrollFrame", nil, materialWindow, "UIPanelScrollFrameTemplate")
        materialScroll:SetPoint("TOPLEFT", 16, -91)
        materialScroll:SetPoint("BOTTOMRIGHT", -34, 47)
        materialBody = CreateFrame("Frame", nil, materialScroll)
        materialBody:SetSize(356, 1)
        materialScroll:SetScrollChild(materialBody)
        materialSummary = materialLabel(materialWindow, 16, -398, 376, "GameFontNormal")
        addon.OnLanguageChanged(function()
            newProject:SetText(T("Neu"))
            planner.RefreshMaterials()
        end)
    end
    materialWindow:Show()
    materialWindow:Raise()
    planner.RefreshMaterials()
end
