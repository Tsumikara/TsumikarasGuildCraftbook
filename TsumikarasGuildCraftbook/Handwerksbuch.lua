local _, addon = ...
local T = addon.Translate
local theme = addon.theme
local trade = C_TradeSkillUI
local catalog = addon.recipes
local WINDOW_WIDTH, WINDOW_HEIGHT = 820, 632
local window = CreateFrame("Frame", "BerufskompassForeverWindow", UIParent, "BackdropTemplate")
window:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
window:SetPoint("CENTER", UIParent, "CENTER", 100, 0)
window:SetFrameStrata("DIALOG")
window:SetClampedToScreen(true)
window:SetMovable(true)
window:EnableMouse(true)
window:Hide()
tinsert(UISpecialFrames, window:GetName())

local MIN_WINDOW_PERCENT, MAX_WINDOW_PERCENT = 50, 150
local function clampWindowPercent(value)
    return math.max(MIN_WINDOW_PERCENT, math.min(MAX_WINDOW_PERCENT, math.floor(value + 0.5)))
end

function addon.GetWindowPercent()
    return clampWindowPercent(tonumber(addon.GetSettings().windowPercent) or 100)
end

function addon.SetWindowPercent(value)
    local percent = clampWindowPercent(value)
    addon.GetSettings().windowPercent = percent
    window:SetScale(percent / 100)
    return percent
end

local resizeGrip = CreateFrame("Button", nil, window)
resizeGrip:SetSize(24, 24)
resizeGrip:SetPoint("BOTTOMRIGHT", -4, 4)
resizeGrip:SetFrameLevel(window:GetFrameLevel() + 10)
resizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
resizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
resizeGrip:Hide()

local function finishWindowResize()
    if not resizeGrip:GetScript("OnUpdate") then return end
    resizeGrip:SetScript("OnUpdate", nil)
    addon.SetWindowPercent(window:GetScale() * 100)
end

resizeGrip:SetScript("OnMouseDown", function(self, mouseButton)
    if mouseButton ~= "LeftButton" then return end
    local startX, startY = GetCursorPosition()
    local initialPercent = addon.GetWindowPercent()
    local effectiveScale = window:GetEffectiveScale()
    local left, top = window:GetLeft() * effectiveScale, window:GetTop() * effectiveScale
    local parentScale = UIParent:GetEffectiveScale()
    self:SetScript("OnUpdate", function()
        local x, y = GetCursorPosition()
        local projected = (x - startX) * WINDOW_WIDTH - (y - startY) * WINDOW_HEIGHT
        local dimensionsSquared = WINDOW_WIDTH * WINDOW_WIDTH + WINDOW_HEIGHT * WINDOW_HEIGHT
        local percent = clampWindowPercent(initialPercent + 100 * projected / (parentScale * dimensionsSquared))
        local scale = percent / 100
        if scale == window:GetScale() then return end
        window:SetScale(scale)
        local offsetScale = window:GetEffectiveScale()
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / offsetScale, top / offsetScale)
    end)
end)
resizeGrip:SetScript("OnMouseUp", finishWindowResize)
resizeGrip:SetScript("OnHide", finishWindowResize)
local function attachEditModeButton()
    local manager = EditModeManagerFrame
    if not manager then return false end

    local control = CreateFrame("Button", nil, manager, "UIPanelButtonTemplate")
    control:SetSize(148, 26)
    control:SetFrameStrata("FULLSCREEN_DIALOG")
    control:SetFrameLevel(manager:GetFrameLevel() + 5)
    addon.BindText(control, "SetText", "Berufskompass")
    control:SetScript("OnClick", function()
        window:SetShown(not window:IsShown())
    end)
    local function onEditorShow()
        local saveOffset = manager.SaveChangesButton and select(5, manager.SaveChangesButton:GetPoint())
        control:ClearAllPoints()
        if saveOffset and saveOffset >= 40 then
            control:SetPoint("BOTTOMRIGHT", manager, "BOTTOMRIGHT", -15, 10)
        else
            control:SetPoint("TOPRIGHT", manager, "TOPRIGHT", -16, -44)
        end
        control:Show()
        resizeGrip:Show()
    end
    manager:HookScript("OnShow", onEditorShow)
    manager:HookScript("OnHide", function()
        control:Hide()
        resizeGrip:Hide()
    end)
    control:Hide()
    if manager:IsShown() then onEditorShow() end
    return true
end

if not attachEditModeButton() then
    local waitForEditMode = CreateFrame("Frame")
    waitForEditMode:RegisterEvent("ADDON_LOADED")
    waitForEditMode:SetScript("OnEvent", function(self)
        if attachEditModeButton() then self:UnregisterEvent("ADDON_LOADED") end
    end)
end

local function label(parent, font, x, y, width)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", x, y)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    return text
end

local buttons = {}
local function button(text, width, x, y, action)
    local control = theme.CreateButton(window, text, action)
    control:SetSize(width, 27)
    control:SetPoint("TOPLEFT", x, y)
    buttons[#buttons + 1] = control
    return control
end

local function panel(x, y, width, height)
    local frame = CreateFrame("Frame", nil, window, "BackdropTemplate")
    frame:SetPoint("TOPLEFT", x, y)
    frame:SetSize(width, height)
    frame:SetFrameLevel(window:GetFrameLevel())
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(0.085, 0.077, 0.067, 1)
    frame:SetBackdropBorderColor(0.34, 0.28, 0.20, 1)
    return frame
end

local listPanel = panel(16, -163, 382, 448)
local detailsPanel = panel(407, -173, 400, 438)


local header = theme.ApplyWindow(window)
header:EnableMouse(true)
header:RegisterForDrag("LeftButton")
header:SetScript("OnDragStart", function() window:StartMoving() end)
header:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
theme.AddTitle(header, "Berufskompass")
local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -4, -4)
local guildStatus = label(window, "GameFontHighlight", 18, -614, 784)
local status = label(window, "GameFontHighlight", 18, -614, 784)
status:SetText(T("Wähle zuerst einen Beruf."))

local search = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
search:SetSize(359, 25)
search:SetPoint("TOPLEFT", 29, -169)
search:SetAutoFocus(false)
search:SetMaxLetters(100)
search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
local searchHint = search:CreateFontString(nil, "ARTWORK", "GameFontDisable")
searchHint:SetPoint("LEFT", 4, 0)
addon.BindText(searchHint, "SetText", "Rezept suchen ...")

local detailTitle = label(window, "GameFontNormalLarge", 423, -183, 369)
detailTitle:SetShadowColor(0.95, 0.72, 0.21, 0.85)
detailTitle:SetShadowOffset(0.65, 0)
local detail = label(window, "GameFontHighlight", 490, -215, 294)
detail:SetHeight(122)
local detailPreview = CreateFrame("Button", nil, window)
detailPreview:SetSize(51, 51)
detailPreview:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
detailPreview:Hide()
local detailIcon = detailPreview:CreateTexture(nil, "ARTWORK")
detailIcon:SetAllPoints()
detail:SetJustifyV("TOP")
local detailSummary = label(window, "GameFontHighlightSmall", 490, -215, 294)
detailPreview:SetPoint("TOPLEFT", detailSummary, "TOPLEFT", -67, 0)
local detailValues = label(window, "GameFontHighlight", 604, -278, 182)
detailValues:SetJustifyH("RIGHT")
detail:ClearAllPoints()
detail:SetPoint("TOPLEFT", 423, -278)
detail:SetWidth(180)
detail:SetHeight(61)

local function addNumberArrows(field)
    field:SetTextInsets(5, 24, 0, 0)
    field:SetJustifyH("CENTER")
    for _, step in ipairs({1, -1}) do
        local arrow = CreateFrame("Button", nil, field, "BackdropTemplate")
        arrow:SetSize(19, 12)
        arrow:SetPoint(step == 1 and "TOPRIGHT" or "BOTTOMRIGHT", -2, step == 1 and -1 or 1)
        arrow:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        arrow:SetBackdropColor(0.16, 0.11, 0.06, 1)
        arrow:SetBackdropBorderColor(0.48, 0.35, 0.20, 1)
        for _, side in ipairs({-1, 1}) do
            local stroke = arrow:CreateTexture(nil, "ARTWORK")
            stroke:SetSize(6, 2)
            stroke:SetPoint("CENTER", side * 1.9, 0)
            stroke:SetColorTexture(1, 0.84, 0.49, 1)
            stroke:SetRotation(-step * side * math.pi / 4)
        end
        arrow:SetScript("OnClick", function()
            if step < 0 then
                local amount = field:GetNumber()
                if amount > 1 then
                    field:SetNumber(amount - 1)
                elseif field.maxCrafts and field.maxCrafts > 0 then
                    field:SetNumber(math.min(9999, field.maxCrafts))
                end
            else
                field:SetNumber(math.max(1, math.min(9999, field:GetNumber() + 1)))
            end
        end)
    end
end

local function divider(y)
    local line = window:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(0.51, 0.35, 0.17, 0.7)
    line:SetSize(373, 1)
    line:SetPoint("TOPLEFT", 423, y)
    line:Hide()
    return line
end
local summaryDivider = divider(-272)
local materialDivider = divider(-342)
local craftDivider = divider(-541)

local mode, listStart, selected = "craft", 1, nil
local requestedProfession, loadedProfession
local learnedProfessions = {}
local catalogView = false
local cachedView = false
local craftable, missing = {}, {}
local trainerGoals = {}
local difficulty = Enum.TradeskillRelativeDifficulty
local skillChances = {
    [difficulty.Optimal] = { rank = 3, text = "Orange · hoch", color = {1, 0.55, 0.20} },
    [difficulty.Medium] = { rank = 2, text = "Gelb · mittel", color = {1, 0.88, 0.25} },
    [difficulty.Easy] = { rank = 1, text = "Grün · gering", color = {0.50, 0.86, 0.46} },
}
local noSkillUp = { rank = 0, text = "Grau · kein Aufstieg", color = {0.73, 0.73, 0.73} }
local unknownSkillUp = { rank = 0, text = "Chance unbekannt", color = {0.83, 0.83, 0.83} }
local rows = {}
local VISIBLE_ROWS = 8
local ROW_HEIGHT = 44
local ROW_GAP = 1
local loadProfession, render, craftSelected, ownProfessionIsOpen, craftingTransaction, availableCount
local requestLiveProfession
local selectedTier, defaultTier

local function activeSkillTier()
    if selectedTier == nil then return defaultTier end
    return selectedTier
end

local skillRange = CreateFrame("DropdownButton", nil, window, "WowStyle1DropdownTemplate")
skillRange:SetPoint("TOPLEFT", 24, -197)
skillRange:SetWidth(365)
addon.BindText(skillRange, "SetDefaultText", "Skillbereich auswählen")
skillRange:Hide()
skillRange:SetupMenu(function(_, root)
    local ranges, seen = {}, {}
    for _, entry in ipairs(craftable) do
        local key = entry.tier or entry.group
        if not seen[key] then
            seen[key] = true
            ranges[#ranges + 1] = entry
        end
    end
    if type(defaultTier) == "number" and not seen[defaultTier] then
        ranges[#ranges + 1] = {
            tier = defaultTier,
            group = addon.GetProfessionLabel(defaultTier),
        }
    end
    table.sort(ranges, function(a, b) return a.group < b.group end)
    local function addRange(entry)
        local group = addon.GetProfessionLabel(entry.tier or defaultTier, entry.group)
        local caption = entry.skillCap and entry.skillCap > 0
            and (T("%s · Level 1–%d")):format(group, entry.skillCap) or group
        root:CreateRadio(caption, function(key) return activeSkillTier() == key end, function(key)
            selectedTier, listStart, selected = key, 1, nil
            render()
        end, entry.tier or entry.group)
    end
    for _, entry in ipairs(ranges) do
        if (entry.tier or entry.group) == defaultTier then addRange(entry) end
    end
    root:CreateRadio(T("Alle Skillbereiche"), function() return not activeSkillTier() end, function()
        selectedTier, listStart, selected = false, 1, nil
        render()
    end)
    for _, entry in ipairs(ranges) do
        if (entry.tier or entry.group) ~= defaultTier then addRange(entry) end
    end
end)
local contrast = false
local activeMember
local openPlannedRecipe
local plannerButton = CreateFrame("DropdownButton", nil, window, "WowStyle1DropdownTemplate")
plannerButton:SetPoint("TOPLEFT", 521, -132)
plannerButton:SetWidth(109)
addon.BindText(plannerButton, "SetDefaultText", "Planer")
local function showLevelPlanner()
    local profession = loadedProfession
    addon.planner.Show(function()
        if loadedProfession ~= profession or catalogView then return end
        local entry
        for _, candidate in ipairs(craftable) do
            if candidate.id == selected then entry = candidate; break end
        end
        entry = entry or craftable[1]
        if entry then
            local learned = learnedProfessions[profession]
            return profession, (learned and learned.rank) or entry.currentSkill,
                (learned and learned.cap) or entry.skillCap, craftable,
                trainerGoals[profession] and trainerGoals[profession].rank
        end
    end, function(id, amount)
        if loadedProfession ~= profession then return false end
        return openPlannedRecipe(profession, id, amount)
    end)
end
plannerButton:SetupMenu(function(_, root)
    local level = root:CreateButton(T("Levelplaner"), showLevelPlanner)
    level:SetEnabled(not not plannerButton.canLevel)
    root:CreateButton(T("Profitplaner"), addon.planner.ShowProfit)
    root:CreateButton(T("Materialliste"), addon.planner.ShowMaterials)
end)
local professionButtons = {}
local function setIcon(control)
    local icon = control:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("LEFT", 5, 0)
    icon:SetSize(18, 18)
    return icon
end
local professionOrder = { 171, 186, 202, 165, 164, 197, 333, 185, 129, 356, 182, 393 }
local wrappedProfessionNames = {
    ["Ingenieurskunst"] = "Ingenieurs-\nkunst",
    ["Lederverarbeitung"] = "Leder-\nverarbeitung",
    ["Schmiedekunst"] = "Schmiede-\nkunst",
    ["Verzauberkunst"] = "Verzauber-\nkunst",
    ["Kräuterkunde"] = "Kräuter-\nkunde",
    ["Leatherworking"] = "Leather-\nworking", ["Blacksmithing"] = "Black-\nsmithing",
}
for slot, id in ipairs(professionOrder) do
    local control = button("", 63, 22 + (slot - 1) * 65, -53, function(self)
        if mode == "guild" or mode == "raid" or not learnedProfessions[self.professionID] then mode = "craft" end
        loadProfession(self.professionID)
        if mode == "craft" or mode == "raid" then requestLiveProfession() end
    end)
    control.professionID = id
    control.icon = setIcon(control)
    control:SetHeight(73)
    control.icon:SetSize(31, 31)
    control.icon:ClearAllPoints()
    control.icon:SetPoint("TOP", 0, -5)
    control.rankBackground = control:CreateTexture(nil, "ARTWORK")
    control.rankBackground:SetPoint("TOP", 0, -27)
    control.rankBackground:SetSize(49, 12)
    control.rankBackground:SetColorTexture(0.06, 0.045, 0.025, 0.94)
    control.rankText = control:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    control.rankText:SetPoint("CENTER", control.rankBackground)
    control.caption = control:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    control.caption:SetPoint("TOP", 0, -39)
    control.caption:SetWidth(59)
    control.caption:SetHeight(32)
    control.caption:SetJustifyH("CENTER")
    control.caption:SetJustifyV("MIDDLE")
    control.caption:SetWordWrap(true)
    control.caption:SetNonSpaceWrap(true)
    control.caption:SetMaxLines(3)
    control:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.professionName)
        local learned = learnedProfessions[self.professionID]
        GameTooltip:AddLine(learned and T("Gelernt") or T("Nicht gelernt · Rezeptkatalog"), 1, 1, 1)
        if learned and learned.rank and learned.cap then
            GameTooltip:AddLine(("%d / %d"):format(learned.rank, learned.cap), 1, 0.82, 0.32)
        end
        GameTooltip:Show()
    end)
    control:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    control:Hide()
    professionButtons[slot] = control
end
local resultText = label(window, "GameFontHighlightSmall", 26, -586, 350)
local syncingListScroll = false
local listScroll = CreateFrame("Slider", nil, window)
listScroll:SetOrientation("VERTICAL")
listScroll:SetPoint("TOPLEFT", 382, -235)
listScroll:SetSize(12, 327)
listScroll:EnableMouse(true)
listScroll:SetMinMaxValues(1, 2)
listScroll:SetValueStep(1)
listScroll:SetObeyStepOnDrag(true)
local listTrack = listScroll:CreateTexture(nil, "BACKGROUND")
listTrack:SetPoint("TOP")
listTrack:SetPoint("BOTTOM")
listTrack:SetWidth(3)
listTrack:SetColorTexture(0.39, 0.31, 0.20, 1)
local listThumb = listScroll:CreateTexture(nil, "ARTWORK")
listThumb:SetSize(10, 26)
listThumb:SetColorTexture(0.88, 0.66, 0.33, 1)
listScroll:SetThumbTexture(listThumb)
local function scrollRecipes(_, delta)
    if listScroll:IsShown() then listScroll:SetValue(listStart - delta * 3) end
end
listPanel:EnableMouseWheel(true)
listPanel:SetScript("OnMouseWheel", scrollRecipes)
listScroll:EnableMouseWheel(true)
listScroll:SetScript("OnMouseWheel", scrollRecipes)
listScroll:SetScript("OnValueChanged", function(_, value)
    value = math.floor(value + 0.5)
    if syncingListScroll or value == listStart then return end
    listStart = value
    render()
end)
local craftAmount = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
craftAmount:SetPoint("TOPLEFT", 489, -550)
craftAmount:SetSize(94, 27)
craftAmount:SetAutoFocus(false)
craftAmount:SetNumeric(true)
craftAmount:SetMaxLetters(4)
craftAmount:SetNumber(1)
craftAmount:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
craftAmount:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
addNumberArrows(craftAmount)
openPlannedRecipe = function(profession, id, amount, keepSession)
    for index, entry in ipairs(craftable) do
        if entry.id == id then
            mode = "craft"
            selectedTier = false
            search:SetText("")
            listStart, selected = index, id
            render()
            craftAmount:SetNumber(amount)
            if cachedView and not keepSession then requestLiveProfession() end
            return true
        end
    end
    return false
end
local craftButton = button("Herstellen", 174, 618, -550, function() craftSelected() end)
craftButton:SetMotionScriptsWhileDisabled(true)
craftButton:SetScript("OnEnter", function(self)
    if self:IsEnabled() or not self.disabledReason then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(self.disabledReason, 1, 1, 1, 1, true)
    GameTooltip:Show()
end)
craftButton:SetScript("OnLeave", function(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)
local craftHint = label(window, "GameFontHighlightSmall", 423, -560, 65)
addon.BindText(craftHint, "SetText", "Anzahl Herstellungen")
local craftEntryID
local enchantTargetGUID
local enchantTarget = CreateFrame("DropdownButton", nil, window, "WowStyle1DropdownTemplate")
enchantTarget:SetPoint("TOPLEFT", 454, -550)
enchantTarget:SetWidth(154)
addon.BindText(enchantTarget, "SetDefaultText", "Ziel auswählen")
enchantTarget:Hide()
do
    local preview = CreateFrame("Frame", nil, window)
    preview:SetPoint("TOPLEFT", 423, -550)
    preview:SetSize(26, 26)
    preview:EnableMouse(true)
    preview.icon = preview:CreateTexture(nil, "ARTWORK")
    preview.icon:SetAllPoints()
    preview:Hide()
    preview:SetScript("OnEnter", function(self)
        local location = enchantTargetGUID and C_Item.GetItemLocation(enchantTargetGUID)
        if not location or not location:IsValid() then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if location:IsEquipmentSlot() then
            GameTooltip:SetInventoryItem("player", location:GetEquipmentSlot())
        else
            local bag, slot = location:GetBagAndSlot()
            GameTooltip:SetBagItem(bag, slot)
        end
        GameTooltip:Show()
    end)
    local function hideTooltip(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    preview:SetScript("OnLeave", hideTooltip)
    preview:SetScript("OnHide", hideTooltip)
    enchantTarget.RefreshPreview = function()
        local location = enchantTargetGUID and C_Item.GetItemLocation(enchantTargetGUID)
        local valid = location and location:IsValid()
        local link = valid and C_Item.GetItemLink(location)
        local itemID = link and not (issecretvalue and issecretvalue(link)) and tonumber(link:match("item:(%d+)"))
        preview.icon:SetTexture(itemID and C_Item.GetItemIconByID(itemID) or 134400)
        preview:SetShown(not not valid)
    end
end
do
    -- A real click casts the profession spell through WoW's secure handler.
    local action = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate,SecureHandlerStateTemplate")
    action:SetFrameStrata(window:GetFrameStrata())
    action:SetFrameLevel(enchantTarget:GetFrameLevel() + 10)
    action:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    action:SetAttribute("type", "spell")
    action:SetAttribute("spell", C_Spell.GetSpellName(7411) or 7411)
    action:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then self:Hide() end
    ]])
    action:Hide()
    RegisterStateDriver(action, "combat", "[combat] combat; peace")
    action:SetScript("PreClick", function()
        enchantTarget.requestedAt = GetTime()
        enchantTarget.requestedSkill = 333
        enchantTarget.openMenuRequest = { recipe = selected, expires = GetTime() + 6 }
    end)
    action:SetScript("PostClick", function()
        if enchantTarget.ConcealNativePanel then enchantTarget.ConcealNativePanel() end
        C_Timer.After(0, function()
            if enchantTarget.ConcealNativePanel then enchantTarget.ConcealNativePanel() end
            if window:IsShown() then window:Raise() end
        end)
    end)
    local oldLeft, oldBottom, oldWidth, oldHeight
    local function syncAction()
        if InCombatLockdown() then return end
        if not enchantTarget:IsVisible() or not enchantTarget.loadProfession then
            action:Hide()
            return
        end
        local left, bottom, width, height = enchantTarget:GetRect()
        if not left then return end
        local scale = enchantTarget:GetEffectiveScale() / UIParent:GetEffectiveScale()
        left, bottom, width, height = left * scale, bottom * scale, width * scale, height * scale
        if left ~= oldLeft or bottom ~= oldBottom or width ~= oldWidth or height ~= oldHeight then
            action:ClearAllPoints()
            action:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
            action:SetSize(width, height)
            oldLeft, oldBottom, oldWidth, oldHeight = left, bottom, width, height
        end
        if not action:IsShown() then action:Show() end
    end
    enchantTarget:HookScript("OnUpdate", syncAction)
    enchantTarget:HookScript("OnShow", syncAction)
    enchantTarget:HookScript("OnHide", syncAction)
end
local guildShare = CreateFrame("CheckButton", nil, window, "UICheckButtonTemplate")
guildShare:SetPoint("TOPLEFT", 23, -574)
guildShare:SetSize(22, 22)
local guildShareLabel = guildShare:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
guildShareLabel:SetPoint("LEFT", guildShare, "RIGHT", 3, 0)
addon.BindText(guildShareLabel, "SetText", "Rezepte mit der Gilde teilen (kontoweit)")
guildShare:SetScript("OnClick", function(self)
    self:SetChecked(addon.guild.SetSharing(self:GetChecked()))
    addon.guild.Refresh()
    render()
end)
guildShare:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(T("Teilt gelernte Rezepte, Berufsstufen und beobachtete Rezeptquellen mit der eigenen Gilde."), 1, 1, 1, 1, true)
    GameTooltip:Show()
end)
guildShare:SetScript("OnLeave", function(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)
guildShare:Hide()
local guildLookup = button("Mitglieder aktualisieren", 162, 416, -546, function() addon.guild.Refresh(); render() end)
local guildStock = button("Taschen und Bank prüfen", 191, 416, -582, function() addon.ShowRecipeStock() end)
local guildWishList = button("Gesuchte Rezepte", 180, 613, -582, function() addon.ShowRecipeWishes() end)
local guildOrders = button("Herstellungsanfragen", 197, 595, -546, addon.orders.Show)
local requestCraft = button("Bei Gilde anfragen", 174, 618, -585, function(self)
    if self.recipeID then addon.orders.Compose(self.recipeID, self.profession, self.outputID) end
end)
requestCraft:SetHeight(22)
local addMaterials = button("Zur Materialliste", 174, 423, -585, function(self)
    if self.entry and not addon.planner.AddMaterials(self.entry, math.max(1, craftAmount:GetNumber())) then
        UIErrorsFrame:AddMessage(T("Für dieses Rezept fehlen eindeutige Materialdaten."), 1, 0.82, 0.32)
    end
end)
addMaterials:SetHeight(22)
local recipeWish = button("Rezept vormerken", 190, 416, -582, function(self)
    if not self.recipeID then return end
    local _, limit = addon.guild.SetRecipeWanted(self.recipeID, not addon.guild.IsRecipeWanted(self.recipeID))
    if limit then
        UIErrorsFrame:AddMessage(T("Du kannst bis zu %d Rezepte vormerken."):format(limit), 1, 0.82, 0.32)
    end
end)
local guildProfession = CreateFrame("DropdownButton", nil, window, "WowStyle1DropdownTemplate")
guildProfession:SetPoint("TOPLEFT", 423, -355)
guildProfession:SetWidth(164)
addon.BindText(guildProfession, "SetDefaultText", "Beruf auswählen")
guildProfession:Hide()
local guildRecipeProfession, guildRecipeMember
local guildRecipeSearch = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
guildRecipeSearch:SetPoint("TOPLEFT", 596, -357)
guildRecipeSearch:SetSize(174, 23)
guildRecipeSearch:SetAutoFocus(false)
guildRecipeSearch:SetMaxLetters(100)
guildRecipeSearch:Hide()
local guildRecipeHint = guildRecipeSearch:CreateFontString(nil, "ARTWORK", "GameFontDisable")
guildRecipeHint:SetPoint("LEFT", 4, 0)
addon.BindText(guildRecipeHint, "SetText", "Rezept suchen ...")
local materialTitle = label(window, "GameFontNormal", 423, -352, 369)
materialTitle:SetShadowColor(0.95, 0.72, 0.21, 0.85)
materialTitle:SetShadowOffset(0.65, 0)
local materialScroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
local MATERIAL_VIEW_HEIGHT, MATERIAL_ROW_HEIGHT = 147, 31
materialScroll:SetPoint("TOPLEFT", 423, -390)
materialScroll:SetSize(355, MATERIAL_VIEW_HEIGHT)
local requiredHeader = label(window, "GameFontNormalSmall", 646, -373, 63)
addon.BindText(requiredHeader, "SetText", "Benötigt")
requiredHeader:SetJustifyH("RIGHT")
local ownedHeader = label(window, "GameFontNormalSmall", 715, -373, 58)
addon.BindText(ownedHeader, "SetText", "Vorhanden")
ownedHeader:SetJustifyH("RIGHT")
local materialBody = CreateFrame("Frame", nil, materialScroll)
materialBody:SetSize(355, MATERIAL_VIEW_HEIGHT)
materialScroll:SetScrollChild(materialBody)
local materialText = label(materialBody, "GameFontHighlightSmall", 0, 0, 340)
materialText:SetJustifyV("TOP")
local materialRows = {}
local auctionTotal = label(window, "GameFontHighlightSmall", 423, -373, 215)
local auctionScan = button("Preise erfassen", 133, 659, -344, addon.auctionPrices.Scan)
auctionScan:SetHeight(22)
local guildCrafters = label(window, "GameFontHighlight", 423, -516, 355)
guildCrafters:SetJustifyV("TOP")
guildCrafters:SetWordWrap(true)
guildCrafters:SetMaxLines(5)
guildCrafters:Hide()
local speak = button("Auswahl vorlesen", 132, 551, -10, function()
    local text = detailTitle:GetText()
    if not text or text == "" then return end
    text = (text .. ". " .. (detail:GetText() or "") .. " " .. (materialText:GetText() or "")):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|T.-|t", ""):gsub("[<>&]", "")
    if not C_TTSSettings or not C_VoiceChat or not C_VoiceChat.SpeakText then return end
    local voice = addon.GetSettings().voiceID or C_TTSSettings.GetVoiceOptionID(Enum.TtsVoiceType.Standard)
    if not voice then return end
    local rate, volume = C_TTSSettings.GetSpeechRate(), C_TTSSettings.GetSpeechVolume()
    local legacy = Enum.VoiceTtsDestination
    if legacy and legacy.LocalPlayback then
        local ok = pcall(C_VoiceChat.SpeakText, voice, text, legacy.LocalPlayback, rate, volume, false)
        if ok then return end
    end
    C_VoiceChat.SpeakText(voice, text, rate, volume, false)
end)
local stopSpeech = button("Stopp", 78, 690, -10, function()
    if C_VoiceChat and C_VoiceChat.StopSpeakingText then C_VoiceChat.StopSpeakingText() end
end)
local function switchMode(newMode)
    mode, listStart, selected = newMode, 1, nil
    if mode == "guild" then addon.guild.Refresh() end
    search:SetText("")
    render()
end

local craftTab = button("Herstellen", 145, 21, -132, function() switchMode("craft") end)
local missingTab = button("Fehlende Rezepte", 158, 169, -132, function() switchMode("missing") end)
local guildTab = button("Gilde", 80, 330, -132, function() switchMode("guild") end)
button("Cooldowns", 105, 413, -132, addon.cooldowns.ToggleWindow)
local raid = {
    names = { "Tiefengrabhügel", "Hyjalgipfel", "Onyxias Hort", "Alle Raids" },
    selected = 1,
    roles = { "auto", "tank", "healer", "physical", "caster", "all" },
    roleLabels = {
        auto = "Automatisch", tank = "Tank", healer = "Heiler", physical = "Physischer Schaden",
        caster = "Magischer Schaden", all = "Alle Rollen",
    },
    classRoles = {
        HUNTER = "physical", ROGUE = "physical", MAGE = "caster", WARLOCK = "caster",
    },
    specRoles = {
        [62] = "caster", [63] = "caster", [64] = "caster", [65] = "healer", [66] = "tank", [70] = "physical",
        [71] = "physical", [72] = "physical", [73] = "tank", [102] = "caster", [103] = "physical",
        [104] = "tank", [105] = "healer", [256] = "healer", [257] = "healer", [258] = "caster",
        [262] = "caster", [263] = "physical", [264] = "healer",
    },
    talentRoles = {
        DRUID = { Balance = "caster", Gleichgewicht = "caster", ["Feral Combat"] = "physical",
            Wildheit = "physical", Feral = "physical", Restoration = "healer", Wiederherstellung = "healer" },
        PALADIN = { Holy = "healer", Heilig = "healer", Protection = "tank", Schutz = "tank",
            Retribution = "physical", Vergeltung = "physical" },
        PRIEST = { Discipline = "healer", Disziplin = "healer", Holy = "healer", Heilig = "healer",
            Shadow = "caster", Schatten = "caster" },
        SHAMAN = { Elemental = "caster", Elementar = "caster", Enhancement = "physical", ["Verstärkung"] = "physical",
            Restoration = "healer", Wiederherstellung = "healer" },
        WARRIOR = { Arms = "physical", Waffen = "physical", Fury = "physical", Furor = "physical",
            Protection = "tank", Schutz = "tank" },
    },
    general = {
        [171] = {
            all = { 17553, 17580, 22732, 1231583, 17635 }, tank = { 17570 }, healer = { 17636 },
            physical = { 17571 }, caster = { 17573, 17637 },
        },
        [129] = { all = { 1244436, 470349 } },
        [185] = {
            all = { 18240 }, tank = { 25659, 18246 }, healer = { 1249961, 1249962 },
            physical = { 18244, 18246 }, caster = { 18243, 18247 },
        },
        [333] = { healer = { 25130 }, caster = { 25129 } },
        [164] = { tank = { 16640, 16641, 22757 }, physical = { 16640, 16641, 22757 } },
    },
    ammo = { 19800, 1293849, 1293850 },
    outputItems = {
        [1244436] = 13446, [17574] = 13457, [17635] = 13510, [17638] = 13513,
        [1293559] = 274273, [1293560] = 274274, [1293561] = 274275, [1293562] = 274276,
    },
    hints = {
        [17574] = "Feuerschutz für Onyxias Hort.",
        [17635] = "Zusätzliche Gesundheit in allen Raids.",
        [17638] = "Widerstände für Onyxias Hort.",
        [1293559] = "Zusatzbonus im Tiefengrabhügel und auf dem Hyjalgipfel.",
        [1293560] = "Zusatzbonus im Tiefengrabhügel und auf dem Hyjalgipfel.",
        [1293561] = "Zusatzbonus im Tiefengrabhügel und auf dem Hyjalgipfel.",
        [1293562] = "Zusatzbonus im Tiefengrabhügel und auf dem Hyjalgipfel.",
    },
    hyjal = {
        all = { 1293562 }, tank = { 1293559, 1293561 }, healer = { 1293560 },
        physical = { 1293559, 1293560, 1293561 }, caster = { 1293559, 1293560 },
    },
    onyxia = { all = { 17574, 17638 } },
}

function raid.DetectRole()
    local _, class = UnitClass("player")
    if raid.classRoles[class] then return raid.classRoles[class] end

    local choices = raid.talentRoles[class]
    local specAPI = C_SpecializationInfo
    local config
    -- Forever's primary and secondary talent tabs use combat configs by spec group.
    if choices and specAPI and specAPI.GetActiveSpecGroup and specAPI.GetCombatConfigIDForSpecGroup then
        local group = specAPI.GetActiveSpecGroup()
        if group then config = specAPI.GetCombatConfigIDForSpecGroup(group) end
    end
    if not config and choices and C_ClassTalents and C_ClassTalents.GetActiveConfigID then
        config = C_ClassTalents.GetActiveConfigID()
    end
    if config and C_Traits and C_Traits.GetConfigInfo and C_Traits.GetGroupDisplayInfoByTreeID
        and C_Traits.GetGroupCurrencyInfo then
        local info = C_Traits.GetConfigInfo(config)
        local names, groups, labels = {}, {}, {}
        for _, tree in ipairs(info and info.treeIDs or {}) do
            for _, display in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(tree) or {}) do
                local groupID, name = display.groupID, display.displayName
                if choices[name] and not names[groupID] then
                    names[groupID], labels[groupID] = choices[name], name
                    groups[#groups + 1] = groupID
                end
            end
        end
        local best, highest, label = "all", 0
        if #groups > 0 then
            for _, group in ipairs(C_Traits.GetGroupCurrencyInfo(config, groups) or {}) do
                local currency = group.currencyInfos and group.currencyInfos[1]
                local points = currency and currency.spent or 0
                local groupID = group.traitNodeGroupID
                local candidate = names[groupID]
                if candidate and points > 0 then
                    if points > highest then
                        best, highest, label = candidate, points, labels[groupID]
                    elseif points == highest and candidate ~= best then
                        best, label = "all", nil
                    end
                end
            end
        end
        if highest > 0 then return best, label end
    end
    local spec = specAPI and specAPI.GetSpecialization and specAPI.GetSpecialization()
    local id = spec and specAPI.GetSpecializationInfo and specAPI.GetSpecializationInfo(spec)
    return (id and raid.specRoles[id]) or "all"
end

function raid.GetRememberedRole()
    local remembered = addon.GetSettings().raidFallbackRole
    if remembered and remembered ~= "auto" and remembered ~= "all" and raid.roleLabels[remembered] then
        return remembered
    end
end

function raid.UpdateRecipes()
    local roleChoice = raid.roleChoice or "auto"
    if roleChoice == "remembered" then roleChoice = raid.GetRememberedRole() or "auto" end
    raid.activeRole = roleChoice == "auto" and raid.DetectRole() or roleChoice
    raid.recipes = {}
    local function add(profession, lists)
        for role, ids in pairs(lists) do
            if role == "all" or raid.activeRole == "all" or role == raid.activeRole then
                for _, id in ipairs(ids) do raid.recipes[id] = profession end
            end
        end
    end
    for profession, lists in pairs(raid.general) do add(profession, lists) end
    if raid.selected ~= 3 then add(171, raid.hyjal) end
    if raid.selected >= 3 then add(171, raid.onyxia) end
    local _, class = UnitClass("player")
    if class == "HUNTER" or roleChoice == "physical" or roleChoice == "all" then
        for _, id in ipairs(raid.ammo) do raid.recipes[id] = 202 end
    end
    if learnedProfessions[202] or roleChoice == "all" then raid.recipes[12760] = 202 end
end

raid.tab = button("Raids", 70, 633, -132, function()
    raid.roleChoice = nil
    switchMode("raid")
end)
raid.menu = CreateFrame("DropdownButton", nil, window, "WowStyle1DropdownTemplate")
raid.menu:SetPoint("TOPLEFT", 29, -197)
raid.menu:SetWidth(169)
raid.menu:Hide()
raid.menu:SetupMenu(function(_, root)
    for index, name in ipairs(raid.names) do
        root:CreateRadio(T(name), function(value) return raid.selected == value end, function(value)
            raid.selected = value
            listStart, selected = 1, nil
            render()
        end, index)
    end
end)
raid.roleMenu = CreateFrame("DropdownButton", nil, window, "WowStyle1DropdownTemplate")
raid.roleMenu:SetPoint("TOPLEFT", 203, -197)
raid.roleMenu:SetWidth(175)
raid.roleMenu:Hide()
raid.roleMenu:SetupMenu(function(_, root)
    local function addOption(option, label)
        root:CreateRadio(label, function(value) return (raid.roleChoice or "auto") == value end,
            function(value)
                raid.roleChoice = value
                if value ~= "auto" and value ~= "all" and value ~= "remembered" then
                    addon.GetSettings().raidFallbackRole = value
                end
                listStart, selected = 1, nil
                render()
            end, option)
    end
    for _, option in ipairs(raid.roles) do
        local label = option == "auto" and T("Auto: %s"):format(T(raid.roleLabels[raid.DetectRole()]))
            or T(raid.roleLabels[option])
        addOption(option, label)
    end
    local remembered = raid.GetRememberedRole()
    if remembered then addOption("remembered", T("Gemerkte Rolle: %s"):format(T(raid.roleLabels[remembered]))) end
end)
raid.roleMenu:HookScript("OnEnter", function(self)
    local detected, talent = raid.DetectRole()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(T("Raid-Rollenerkennung"))
    if talent then GameTooltip:AddLine(T("Aktiver Talentbaum: %s"):format(talent), 1, 1, 1, true) end
    GameTooltip:AddLine(T("Automatisch erkannt: %s"):format(T(raid.roleLabels[detected])), 1, 0.82, 0.32, true)
    GameTooltip:Show()
end)
raid.roleMenu:HookScript("OnLeave", function(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)
raid.events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_SPECIALIZATION_CHANGED", "TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED" }) do
    raid.events:RegisterEvent(event)
end
raid.events:SetScript("OnEvent", function()
    if mode == "raid" and window:IsShown() then render() end
end)
local disenchant = button("Entzaubern", 92, 706, -132)
disenchant:Hide()
do
    -- Keep the protected action independent of the movable add-on window.
    local action = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate,SecureHandlerStateTemplate")
    action:SetFrameStrata(window:GetFrameStrata())
    action:SetFrameLevel(disenchant:GetFrameLevel() + 1)
    action:EnableMouse(true)
    action:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    action:SetAttribute("type", "spell")
    action:SetAttribute("spell", 13262)
    action:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then self:Hide() end
    ]])
    action:Hide()
    RegisterStateDriver(action, "combat", "[combat] combat; peace")
    action:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetSpellByID(13262)
        GameTooltip:Show()
    end)
    action:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    local lastLeft, lastBottom, lastWidth, lastHeight
    local function syncAction()
        if InCombatLockdown() then return end
        if not disenchant:IsVisible() then
            action:Hide()
            return
        end
        local left, bottom, width, height = disenchant:GetRect()
        if not left then return end
        local scale = disenchant:GetEffectiveScale() / UIParent:GetEffectiveScale()
        left, bottom, width, height = left * scale, bottom * scale, width * scale, height * scale
        if left ~= lastLeft or bottom ~= lastBottom or width ~= lastWidth or height ~= lastHeight then
            action:ClearAllPoints()
            action:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
            action:SetSize(width, height)
            lastLeft, lastBottom, lastWidth, lastHeight = left, bottom, width, height
        end
        if not action:IsShown() then action:Show() end
    end
    disenchant:SetScript("OnUpdate", syncAction)
    disenchant:SetScript("OnShow", syncAction)
    disenchant:SetScript("OnHide", syncAction)
end
for index = 1, VISIBLE_ROWS do
    local row = CreateFrame("Button", nil, window)
    row:SetSize(357, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 20, -209 - (index - 1) * (ROW_HEIGHT + ROW_GAP))
    local background = row:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    row.background = background
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(28, 28)
    row.icon:SetPoint("LEFT", 7, 0)
    row.name = label(row, "GameFontHighlight", 7, -5, 286)
    row.name:SetMaxLines(1)
    row.note = label(row, "GameFontHighlightSmall", 7, -18, 180)
    row.note:SetMaxLines(1)
    row.source = label(row, "GameFontHighlightSmall", 7, -20, 332)
    row.source:SetMaxLines(2)
    row.skill = label(row, "GameFontHighlightSmall", 188, -18, 150)
    row.skill:SetJustifyH("RIGHT")
    row.count = label(row, "GameFontNormalSmall", 260, -5, 90)
    row.count:SetJustifyH("RIGHT")
    row:SetScript("OnClick", function(self)
        if not self.entry then return end
        selected = self.entry.id
        render()
        if mode == "craft" or mode == "raid" then requestLiveProfession() end
    end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", scrollRecipes)
    row:SetScript("OnEnter", function(self)
        local entry = self.entry
        if not entry or (not entry.source and not self.raidCrafters) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(entry.name)
        if self.raidCrafters then
            GameTooltip:AddLine(addon.GetProfessionLabel(entry.baseProfession), 1, 1, 1, true)
            local hint = raid.hints[entry.id]
            if hint then GameTooltip:AddLine(T(hint), 1, 0.82, 0.32, true) end
            local names = self.raidCrafters
            local summary = #names > 0 and T("Kann in der Gilde herstellen: %s"):format(table.concat(names, ", "))
                or T("Laut geteiltem Gildenstand ist kein Hersteller bekannt.")
            GameTooltip:AddLine(summary, 1, 0.82, 0.32, true)
        end
        if entry.source then GameTooltip:AddLine(entry.source, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    rows[index] = row
end

local requestedItemData = {}
local itemRefreshQueued = false
local function itemName(id)
    local name = C_Item.GetItemNameByID(id)
    if name then
        requestedItemData[id] = nil
        return name
    end
    if requestedItemData[id] or not C_Item.DoesItemExistByID(id) then return nil end

    requestedItemData[id] = true
    Item:CreateFromItemID(id):ContinueOnItemLoad(function()
        if itemRefreshQueued then return end
        itemRefreshQueued = true
        C_Timer.After(0, function()
            itemRefreshQueued = false
            if window:IsShown() then render() end
        end)
    end)
end

local function recipeOutput(entry)
    local ok, schematic = pcall(trade.GetRecipeSchematic, entry.id, false, entry.recipeLevel)
    local schema = ok and schematic or nil
    local link
    if trade.GetRecipeItemLink then
        local linkOK, result = pcall(trade.GetRecipeItemLink, entry.id)
        if linkOK and type(result) == "string" and result:match("item:%d+") then link = result end
    end
    local linkID = link and tonumber(link:match("item:(%d+)"))
    local raidOutput = mode == "raid" and raid.outputItems[entry.id]
    local id = raidOutput or linkID or (schema and schema.outputItemID) or entry.outputItemID
    local icon
    if id and id > 0 then
        if linkID ~= id then link = ("item:%d"):format(id) end
        icon = C_Item.GetItemIconByID(id)
        if not icon then itemName(id) end
    end
    return {
        schema = schema, id = id, link = link,
        icon = icon or entry.icon or C_Spell.GetSpellTexture(entry.id) or 134400,
    }
end

function raid.SortRecipes(entries)
    local levels = {}
    for _, entry in ipairs(entries) do
        local id = raid.outputItems[entry.id] or entry.outputItemID or recipeOutput(entry).id
        if id and id > 0 then
            local _, _, _, _, level = C_Item.GetItemInfo(id)
            levels[entry.id] = level
            if level == nil then itemName(id) end
        end
    end
    table.sort(entries, function(a, b)
        local left, right = levels[a.id] or -1, levels[b.id] or -1
        if left ~= right then return left > right end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return levels
end

local function openOrderRecipe(order)
    for _, entry in ipairs(craftable) do
        if entry.id == order.recipe then
            local output = recipeOutput(entry)
            local perCraft = output.schema and output.schema.quantityMin
            if not perCraft or perCraft < 1 then return false end
            return openPlannedRecipe(order.profession, order.recipe, math.ceil(order.amount / perCraft), true)
        end
    end
    return false
end

local function describeMaterials(entry, schematic)
    local slots = schematic and schematic.reagentSlotSchematics
    if not slots or #slots == 0 then
        local data = catalog[entry.baseProfession] and catalog[entry.baseProfession][entry.id]
        if data and next(data.r) then
            slots = {}
            local ids = {}
            for itemID in pairs(data.r) do ids[#ids + 1] = itemID end
            table.sort(ids)
            for _, itemID in ipairs(ids) do
                slots[#slots + 1] = {
                    required = true, reagentType = Enum.CraftingReagentType.Basic,
                    quantityRequired = data.r[itemID], reagents = { { itemID = itemID } },
                }
            end
        elseif not slots then
            return T("WoW stellt für dieses Rezept gerade keine Materialdaten bereit.")
        end
    end
    local lines, rows, inventory = {}, {}, {}
    for _, slot in ipairs(slots) do
        if slot.required then
            local counted = {}
            local currencies = {}
            local names, total = {}, 0
            for _, reagent in ipairs(slot.reagents or {}) do
                local id = reagent.itemID
                if id and id > 0 and not counted[id] then
                    counted[id] = true
                    local onHand = C_Item.GetItemCount(id) or 0
                    total = total + onHand
                    local name = itemName(id) or (T("Gegenstand #%d")):format(id)
                    names[name] = names[name] or C_Item.GetItemIconByID(id) or 134400
                    if onHand > 0 then inventory[#inventory + 1] = ("%d x %s"):format(onHand, name) end
                elseif (not id or id <= 0) and reagent.currencyID and not currencies[reagent.currencyID] then
                    currencies[reagent.currencyID] = true
                    local currency = C_CurrencyInfo.GetCurrencyInfo(reagent.currencyID)
                    if currency and currency.name then
                        names[currency.name] = currency.iconFileID or 134400
                        total = total + (currency.quantity or 0)
                    end
                end
            end
            local alternatives = {}
            for name in pairs(names) do alternatives[#alternatives + 1] = name end
            table.sort(alternatives)
            if slot.quantityRequired and #alternatives > 0 then
                local required = slot.quantityRequired
                local itemID = next(counted)
                if (itemID and next(counted, itemID)) or next(currencies) then itemID = nil end
                rows[#rows + 1] = {
                    icon = names[alternatives[1]],
                    name = table.concat(alternatives, " / "),
                    required = slot.quantityRequired,
                    owned = total,
                    itemID = itemID,
                }
                lines[#lines + 1] = (T("%s\n%d je Craft · %d in Taschen · %d fehlt")):format(
                    table.concat(alternatives, " / "), slot.quantityRequired, total, math.max(0, required - total))
            else
                lines[#lines + 1] = T("Zusätzliche Pflichtmaterialien stehen im WoW-Rezept.")
                rows[#rows + 1] = { name = lines[#lines] }
            end
        end
    end
    return #lines > 0 and table.concat(lines, "\n\n") or T("Dieses Rezept benötigt keine Pflichtmaterialien."), rows, inventory
end

local function setExtraDetails(title, text, materials)
    materialTitle:SetText(title or "")
    materialTitle:SetShown(title ~= nil)
    materialScroll:SetShown(title ~= nil)
    materialText:SetText(text or "")
    local hasRows = materials and #materials > 0
    auctionScan:SetShown(not not (hasRows and addon.auctionPrices.CanScan()))
    auctionScan:SetEnabled(not addon.auctionPrices.IsScanning())
    auctionTotal:SetShown(not not hasRows)
    local amount = (mode == "craft" or mode == "raid") and not catalogView and math.max(1, craftAmount:GetNumber()) or 1
    local subtotal, priced, incomplete, missing = 0, false, false, false
    local used = {}
    requiredHeader:SetShown(not not hasRows)
    ownedHeader:SetShown(not not hasRows)
    materialText:SetShown(not hasRows)
    local rowOffset = 0
    for index = 1, math.max(#materialRows, hasRows and #materials or 0) do
        local material = materials and materials[index]
        local row = materialRows[index]
        if material and not row then
            row = CreateFrame("Frame", nil, materialBody)
            row:SetWidth(350)
            row.icon = addon.CreateMaterialIcon(row, 23, 0)
            row.name = label(row, "GameFontHighlightSmall", 30, -3, 187)
            row.name:SetMaxLines(2)
            row.required = label(row, "GameFontHighlight", 223, -7, 63)
            row.required:SetJustifyH("RIGHT")
            row.owned = label(row, "GameFontHighlight", 292, -7, 58)
            row.owned:SetJustifyH("RIGHT")
            row.price = label(row, "GameFontHighlightSmall", 30, -16, 320)
            materialRows[index] = row
        end
        row:SetShown(material ~= nil)
        if material then
            row.name:SetText(material.name)
            row.required:SetText(material.required or "")
            row.owned:SetText(material.owned or "")
            row.icon:SetTexture(material.icon)
            local id = material.itemID
            row.itemID = id
            local owned = material.owned or 0
            if id then owned = math.max(0, owned - (used[id] or 0)) end
            local required = (material.required or 0) * amount
            if id then used[id] = (used[id] or 0) + math.min(owned, required) end
            local lack = math.max(0, required - owned)
            local record = id and addon.auctionPrices.Get(id)
            if record then
                local line = T("Je Stück: %s"):format(addon.auctionPrices.Money(record.price))
                if lack > 0 then
                    subtotal, priced = subtotal + record.price * lack, true
                end
                row.price:SetText(line .. " · " .. date(T("%d.%m %H:%M"), record.stamp))
            else
                row.price:SetText(lack > 0 and T("Kein Preis") or "")
            end
            if id then
                local _, alts = addon.planner.MaterialStock(id)
                if alts > 0 then
                    local priceText = row.price:GetText()
                    row.price:SetText((priceText ~= "" and (priceText .. "\n") or "") .. T("Auf Twinks: %d"):format(alts))
                end
            end
            local nameHeight = math.ceil(row.name:GetStringHeight())
            local priceHeight = row.price:GetText() ~= "" and math.ceil(row.price:GetStringHeight()) or 0
            local rowHeight = math.max(MATERIAL_ROW_HEIGHT, nameHeight + priceHeight + 9)
            row.price:ClearAllPoints()
            row.price:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -rowOffset)
            row:SetHeight(rowHeight)
            rowOffset = rowOffset + rowHeight
            missing = missing or lack > 0
            incomplete = incomplete or (not record and lack > 0) or not material.required
        end
    end
    auctionTotal:SetText(priced and T(incomplete and "Teilsumme: %s" or "Einkauf ca. %s"):format(addon.auctionPrices.Money(subtotal))
        or addon.auctionPrices.IsScanning() and T("Erfasse Auktionspreise …")
        or T(addon.auctionPrices.ScanStatus())
        or (missing or incomplete) and T("Keine Auktionspreise") or "")
    local height = materialScroll:GetHeight()
    materialBody:SetHeight(hasRows and math.max(height, rowOffset)
        or math.max(height, materialText:GetStringHeight() + 8))
    materialScroll:SetVerticalScroll(0)
end

local function guildProfessionName(id)
    return addon.GetProfessionLabel(id)
end

local function guildRecipeProfessions(member)
    local professions = {}
    for id, snapshot in pairs(member.recipes or {}) do
        professions[#professions + 1] = { id = id, name = guildProfessionName(id), count = #snapshot.ids }
    end
    table.sort(professions, function(a, b)
        if a.name == b.name then return a.id < b.id end
        return a.name < b.name
    end)
    return professions
end

guildProfession:SetupMenu(function(_, root)
    if not activeMember then return end
    local function selectedProfession(id) return guildRecipeProfession == id end
    local function selectProfession(id)
        guildRecipeProfession = id
        render()
    end
    for _, profession in ipairs(guildRecipeProfessions(activeMember)) do
        root:CreateRadio(("%s (%d)"):format(profession.name, profession.count),
            selectedProfession, selectProfession, profession.id)
    end
    root:CreateRadio(T("Alle Berufe"), selectedProfession, selectProfession, false)
end)

local function describeGuildRecipes(member)
    local query = (strlower or string.lower)(guildRecipeSearch:GetText())
    local groups = {}
    for _, profession in ipairs(guildRecipeProfessions(member)) do
        local professionID, name = profession.id, profession.name
        local snapshot = member.recipes[professionID]
        if guildRecipeProfession == false or guildRecipeProfession == professionID then
            local names = {}
            for _, id in ipairs(snapshot.ids) do
                local data = catalog[professionID] and catalog[professionID][id]
                local recipe = C_Spell.GetSpellName(id) or (data and data.n) or ("#%d"):format(id)
                if query == "" or (strlower or string.lower)(recipe .. " " .. name):find(query, 1, true) then
                    names[#names + 1] = recipe
                end
            end
            if #names > 0 or query == "" then
                table.sort(names)
                local stamp = snapshot.updated and date("%d.%m.%Y %H:%M", snapshot.updated) or T("Datum unbekannt")
                local heading = ("|cffffd675%s (%d)|r · %s"):format(name, #snapshot.ids, stamp)
                groups[#groups + 1] = heading .. (#names > 0 and ("\n" .. table.concat(names, "\n")) or "")
            end
        end
    end
    table.sort(groups)
    if #groups > 0 then return table.concat(groups, "\n\n") end
    if query ~= "" and next(member.recipes or {}) then return T("Keine passenden Rezepte.") end
    return T("Für diesen Charakter liegen noch keine geteilten Rezepte vor.")
end

do
    local function showOutputTooltip(self)
        if not self.outputLink then return end
        local link = self.outputLink
        local entry = self.entry
        local active = (mode == "craft" or mode == "raid") and not cachedView and not catalogView and ownProfessionIsOpen()
            and not (trade.IsDataSourceChanging and trade.IsDataSourceChanging()) and trade.GetBaseProfessionInfo()
        if active and active.professionID == loadedProfession
            and Professions and ProfessionsUtil and CreateProfessionsRecipeTransaction and trade.GetRecipeOutputItemData then
            local ok, data = pcall(function()
                local info = trade.GetRecipeInfo(entry.id)
                if not info or not info.learned or info.isRecraft or info.isSalvageRecipe then return end
                local schema = ProfessionsUtil.GetRecipeSchematic(info.recipeID, false, info.unlockedRecipeLevel)
                if not schema then return end
                local transaction = craftingTransaction(info, schema)
                return trade.GetRecipeOutputItemData(info.recipeID, transaction:GetCraftingReagentInfos())
            end)
            if ok and data and data.hyperlink then link = data.hyperlink end
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(link)
        GameTooltip:AddLine(T("Vorschau · Werte können je nach Qualität und Zusätzen abweichen."), 0.9, 0.78, 0.47, true)
        GameTooltip:Show()
    end
    local function closeOutputTooltip(self)
        self.pinned = nil
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    detailPreview.closeTooltip = closeOutputTooltip
    detailPreview:SetScript("OnEnter", showOutputTooltip)
    detailPreview:SetScript("OnLeave", function(self)
        if not self.pinned then closeOutputTooltip(self) end
    end)
    detailPreview:SetScript("OnClick", function(self)
        if self.pinned then
            closeOutputTooltip(self)
        elseif self.outputLink then
            self.pinned = true
            showOutputTooltip(self)
        end
    end)
    detailPreview:SetScript("OnHide", closeOutputTooltip)
end

local function showDetails(entry, output, guildKnown)
    local names = entry and guildKnown and guildKnown[entry.id]
    guildCrafters:SetShown(entry ~= nil and guildKnown ~= nil)
    guildCrafters:SetText(names and T("Kann in der Gilde herstellen: %s"):format(table.concat(names, ", "))
        or T("Laut geteiltem Gildenstand ist kein Hersteller bekannt."))
    local raidMissing = mode == "raid" and entry and entry.source ~= nil
    local otherProfession = mode == "raid" and entry and entry.baseProfession ~= loadedProfession
    local canCraft = (mode == "craft" or mode == "raid" and not raidMissing and not otherProfession) and not catalogView
    local showCraft = canCraft and entry ~= nil
    local active = showCraft and not cachedView and not (trade.IsDataSourceChanging and trade.IsDataSourceChanging())
        and ownProfessionIsOpen() and trade.GetBaseProfessionInfo()
    local liveSession = active and active.professionID == loadedProfession
    local liveInfo = liveSession and trade.GetRecipeInfo(entry.id)
    local liveCount = liveInfo and liveInfo.learned and availableCount(liveInfo)
    craftAmount.maxCrafts = liveCount
    local canWish = entry and not otherProfession
        and (mode == "missing" or raidMissing or catalogView and not learnedProfessions[loadedProfession])
        and mode ~= "guild" and IsInGuild() and addon.guild.CanShare()
    recipeWish.recipeID = canWish and entry.id or nil
    recipeWish:SetShown(not not canWish)
    local canRequest = entry and mode ~= "guild" and addon.guild.OrderContext()
    requestCraft.recipeID = canRequest and entry.id or nil
    requestCraft.profession = canRequest and entry.baseProfession or nil
    requestCraft:SetShown(not not canRequest)
    addMaterials.entry = canCraft and entry or nil
    addMaterials:SetShown(addMaterials.entry ~= nil)
    if canWish then
        recipeWish:SetText(addon.guild.IsRecipeWanted(entry.id) and T("Vormerkung entfernen") or T("Rezept vormerken"))
    end
    materialScroll:SetHeight(canCraft and MATERIAL_VIEW_HEIGHT or (mode == "guild" and 148 or (canWish or canRequest) and 180 or 196))
    detailTitle:SetText(entry and entry.name or "")
    output = output or (entry and mode ~= "guild" and recipeOutput(entry))
    local texture = output and output.icon
    local schema, outputID, outputLink
    if output then
        schema, outputID, outputLink = output.schema, output.id, output.link
        detailIcon:SetTexture(texture)
    end
    requestCraft.outputID = outputID
    if not detailPreview.entry or not entry or detailPreview.entry.id ~= entry.id or detailPreview.outputLink ~= outputLink then
        detailPreview:closeTooltip()
    end
    detailPreview.entry, detailPreview.outputLink = entry, outputLink
    detailPreview:EnableMouse(outputLink ~= nil)
    detailPreview:SetShown(not not texture)
    local text, summary, values = "", "", ""
    if entry then
        if mode == "guild" then
            text = entry.online and T("Online") or T("Offline")
            summary = table.concat(entry.overview, "\n")
            if guildRecipeMember ~= entry.id then
                guildRecipeMember, guildRecipeProfession = entry.id, nil
            end
            if guildRecipeProfession ~= false and not (entry.recipes and entry.recipes[guildRecipeProfession]) then
                local first = guildRecipeProfessions(entry)[1]
                guildRecipeProfession = first and first.id
            end
            setExtraDetails(T("Gelernte Rezepte"), describeGuildRecipes(entry))
            materialTitle:Hide()
        elseif otherProfession then
            summary = addon.GetProfessionLabel(entry.baseProfession)
            text = entry.source or ""
            local materialDetails, rows = describeMaterials(entry, schema)
            setExtraDetails(T("Materialien pro Herstellung"), materialDetails, rows)
        elseif catalogView then
            text = entry.source or ""
            summary = addon.GetProfessionLabel(entry.baseProfession, entry.group) .. "\n" .. (learnedProfessions[loadedProfession] and T("Rezeptkatalog") or T("Nicht gelernt · Rezeptkatalog"))
            local materialDetails, rows = describeMaterials(entry, schema)
            setExtraDetails(T("Materialien pro Herstellung"), materialDetails, rows)
        elseif mode == "missing" or raidMissing then
            text = entry.source
            local materialDetails, rows = describeMaterials(entry, schema)
            setExtraDetails(T("Materialien pro Herstellung"), materialDetails, rows)
        else
            local outputName = outputID and outputID > 0 and itemName(outputID)
            local baseName = addon.GetProfessionLabel(entry.baseProfession, entry.baseName or entry.group)
            local skillRequirement = entry.requiredSkill and tostring(entry.requiredSkill) or "—"
            local expansion = entry.group:match("^(.-)%-" .. baseName:gsub("([^%w])", "%%%1") .. "$")
            local professionLabel = expansion and ("%s (%s)"):format(baseName, expansion) or baseName
            summary = (T("%s\nErfordert: |cffffd100%s%s|r")):format(professionLabel, baseName,
                entry.requiredSkill and (" (%d)"):format(entry.requiredSkill) or "")
            if outputName then
                summary = summary .. (T("\nFertigt: %d x %s")):format(schema and schema.quantityMin or 1, outputName)
            end
            local materialDetails, rows, inventory = describeMaterials(entry, schema)
            text = T("Aktueller Skill:\nBenötigter Skill:\nInventar:\nMögliche Herstellvorgänge:")
            local inventoryText = inventory and inventory[1] or "—"
            if inventory and #inventory > 1 then
                inventoryText = inventoryText .. (" + %d"):format(#inventory - 1)
            end
            values = ("%s\n%s\n%s\n%d"):format(entry.currentSkill and ("%d / %s"):format(entry.currentSkill,
                entry.skillCap or "?") or "—", skillRequirement, inventoryText, liveCount or entry.count)
            setExtraDetails(T("Materialien pro Herstellung"), materialDetails, rows)
        end
    end
    if not entry then setExtraDetails(nil) end
    detail:SetText(text)
    if outputLink then
        summary = summary .. (summary ~= "" and "\n" or "") .. T("|cffffd675Produktbild: Werte & Effekte|r")
    end
    detailSummary:SetText(summary)
    detailValues:SetText(values)
    summaryDivider:SetShown(not not texture)
    materialDivider:SetShown(entry ~= nil)
    plannerButton.canLevel = mode == "craft" and entry ~= nil and entry.currentSkill ~= nil
    local showTarget = showCraft and (entry.isEnchant or (liveInfo and liveInfo.isEnchantingRecipe)
        or (schema and schema.recipeType == Enum.TradeskillRecipeType.Enchant))
    local canChooseTarget = showTarget and liveInfo and liveInfo.learned
        and trade.GetEnchantItems and trade.CraftEnchant and trade.IsEnchantTargetValid
    if craftEntryID ~= (showCraft and entry.id or nil) or not canChooseTarget then
        enchantTargetGUID = nil
    end
    if showCraft and craftEntryID ~= entry.id then craftAmount:SetNumber(1) end
    craftEntryID = showCraft and entry.id or nil
    craftDivider:SetShown(showCraft)
    craftButton:SetShown(showCraft)
    craftButton:SetText(showTarget and T("Verzaubern") or T("Herstellen"))
    enchantTarget.loadProfession = showTarget and cachedView
    enchantTarget:SetShown(not not showTarget)
    enchantTarget.RefreshPreview()
    if showTarget then enchantTarget:GenerateMenu() end
    local request = enchantTarget.openMenuRequest
    if request and (not showTarget or request.recipe ~= entry.id or GetTime() > request.expires) then
        enchantTarget.openMenuRequest = nil
    elseif request and canChooseTarget then
        enchantTarget.openMenuRequest = nil
        C_Timer.After(0, function()
            if selected ~= request.recipe or not enchantTarget:IsVisible() or enchantTarget.loadProfession
                or InCombatLockdown() then return end
            if enchantTarget.OpenMenu then
                if not enchantTarget:IsMenuOpen() then enchantTarget:OpenMenu() end
            else
                enchantTarget:Click()
            end
        end)
    end
    craftAmount:SetShown(showCraft and not showTarget)
    craftHint:SetShown(showCraft and not showTarget)
    craftButton:SetEnabled(not not (showCraft and ((showTarget and canChooseTarget and enchantTargetGUID ~= nil)
        or (not showTarget and liveSession and liveCount and liveCount > 0))))
    craftButton.disabledReason = showTarget and T(canChooseTarget and "Zielgegenstand auswählen"
        or "Zielgegenstand auswählen")
        or (not liveSession and T("Wähle das Rezept in TGC aus, um die Berufsdaten zu laden."))
        or T("Diese Menge ist gerade nicht herstellbar. Prüfe Vorrat und Voraussetzungen.")
    craftHint:SetText(cachedView and T("Gespeichert") or T("Menge:"))
    activeMember = mode == "guild" and entry or nil
    local hasGuildRecipes = activeMember and next(activeMember.recipes or {}) ~= nil
    guildProfession:SetShown(not not hasGuildRecipes)
    if hasGuildRecipes then guildProfession:GenerateMenu() end
    guildRecipeSearch:SetShown(not not hasGuildRecipes)
    guildStock:SetShown(mode == "guild")
    guildWishList:SetShown(mode == "guild")
    guildOrders:SetShown(mode == "guild")
    guildLookup:SetShown(mode == "guild")
    local useSpeech = addon.GetSettings().readAloud
    speak:SetShown(not not useSpeech)
    speak:SetEnabled(entry ~= nil)
    stopSpeech:SetShown(not not useSpeech)
end

local function lower(text)
    return (strlower or string.lower)(text)
end

local function recipeSource(id, knownInGuild)
    local observation, hasDrop = addon.GetObservedRecipeSource(id)
    local function withObservation(source)
        return hasDrop and (source .. "\n" .. observation) or source
    end
    local names = {}
    local seen = {}
    for _, vendor in ipairs(addon.recipeVendors[id] or {}) do
        local map = vendor[2] and C_Map.GetMapInfo(vendor[2])
        names[#names + 1] = map and ("%s (%s)"):format(vendor[1], map.name) or vendor[1]
        seen[vendor[1]] = true
    end
    for _, sources in ipairs({ addon.observedRecipeVendors[id] or {}, addon.GetObservedMerchantNames(id) }) do
        for _, name in ipairs(sources) do
            if not seen[name] then
                names[#names + 1], seen[name] = name, true
            end
        end
    end
    local trainer = addon.trainerRanks[id] and T("Forever-Herkunft: Berufslehrer")
    if #names > 0 then
        local vendors = T("Händler:") .. " " .. table.concat(names, " · ")
        return withObservation(trainer and (trainer .. "\n" .. vendors) or vendors)
    end
    if trainer then return withObservation(trainer) end
    if addon.automaticRecipes[id] then return withObservation(T("Wird mit dem Beruf automatisch gelernt.")) end
    if id == 19435 then return withObservation(T("Questbelohnung: Sacred Cloth · Meilosh lehrt das Rezept erneut ab Schneiderei 241.")) end
    if hasDrop then return observation end
    if knownInGuild then return T("In Forever von Gildenmitgliedern gelernt.") end

    local historical = addon.historicRecipeSources[id]
    if historical then
        local sources = {}
        if historical.v then
            sources[#sources + 1] = #historical.v > 0 and T("Händler:") .. " " .. table.concat(historical.v, ", ") or T("Händler")
        end
        if historical.t then sources[#sources + 1] = T("Berufslehrer") end
        if historical.q then sources[#sources + 1] = T("Questbelohnung") end
        if historical.d then
            sources[#sources + 1] = #historical.d > 0 and T("Beute:") .. " " .. table.concat(historical.d, ", ") or T("Beute")
        end
        if historical.c then sources[#sources + 1] = T("Behälter") end
        local hint = T("Classic-Hinweis:") .. " " .. table.concat(sources, " · ") .. "\n" .. T("Für Forever unbestätigt.")
        return observation and (observation .. "\n" .. hint) or hint
    end
    return observation or T("Bezugsquelle für Forever noch nicht erfasst.")
end

local function catalogEntry(professionID, group, id, data, knownInGuild)
    local name = C_Spell.GetSpellName(id) or (data and data.n)
    name = name or T("Rezept #%d"):format(id)
    local source = recipeSource(id, knownInGuild)
    return { id = id, name = name, source = source, group = group, tier = professionID,
        baseProfession = professionID, search = lower(table.concat({ name, group, source }, " ")) }
end

local function appendCatalogRecipes(entries, professionID, group, excluded, known)
    local data = catalog[professionID] or {}
    local function add(id)
        if excluded[id] then return end
        excluded[id] = true
        entries[#entries + 1] = catalogEntry(professionID, group, id, data[id], known[id])
    end
    for id in pairs(data) do add(id) end
    for id in pairs(known) do add(id) end
    for id in pairs(addon.GetObservedProfessionRecipes(professionID)) do add(id) end
end

local function compareCatalogNames(a, b)
    if a.name == b.name then return a.id < b.id end
    return a.name < b.name
end

render = function()
    local guildKnown = mode ~= "guild" and catalogView and loadedProfession and not learnedProfessions[loadedProfession]
        and addon.guild.GetKnownRecipeCrafters(loadedProfession) or nil
    local query = mode ~= "guild" and lower(search:GetText()) or ""
    searchHint:SetShown(query == "" and not search:HasFocus())
    local filtered = {}
    local visible = mode == "craft" and craftable or missing
    local raidLevels, raidCrafters
    if mode == "raid" then
        raid.UpdateRecipes()
        local active = {}
        for _, list in ipairs({ craftable, missing }) do
            for _, entry in ipairs(list) do
                active[entry.id] = entry
            end
        end
        visible = {}
        for id, profession in pairs(raid.recipes) do
            local data = catalog[profession] and catalog[profession][id]
            local entry = active[id] or (data and catalogEntry(profession, addon.GetProfessionLabel(profession), id, data))
            if entry then visible[#visible + 1] = entry end
        end
        raidLevels = raid.SortRecipes(visible)
        local members = addon.guild.GetMembers()
        raidCrafters = {}
        for _, entry in ipairs(visible) do
            local profession = entry.baseProfession
            if not raidCrafters[profession] then
                raidCrafters[profession] = addon.guild.GetKnownRecipeCrafters(profession, members)
            end
        end
    elseif mode == "guild" then
        local message
        visible, message = addon.guild.GetMembers()
        guildStatus:SetText(message)
    end
    guildStatus:SetShown(mode == "guild")
    status:SetShown(mode ~= "guild" and mode ~= "raid")
    defaultTier = craftable[1] and craftable[1].tier
    local tier = mode == "craft" and activeSkillTier()
    for _, entry in ipairs(visible) do
        if (not tier or tier == (entry.tier or entry.group))
            and (query == "" or entry.search:find(query, 1, true)) then
            filtered[#filtered + 1] = entry
        end
    end
    local recipeCount = #filtered
    local maxStart = math.max(1, recipeCount - VISIBLE_ROWS + 1)
    listStart = math.max(1, math.min(listStart, maxStart))
    local current = filtered[listStart]
    for _, entry in ipairs(filtered) do
        if entry.id == selected then
            current = entry
            break
        end
    end
    local height = (mode == "craft" or mode == "raid") and 40 or ROW_HEIGHT
    local top = (mode == "craft" or mode == "raid") and 235 or (mode == "guild" and 175 or 209)
    local currentOutput
    for index, row in ipairs(rows) do
        local entry = filtered[listStart + index - 1]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 20, -top - (index - 1) * (height + ROW_GAP))
        row:SetHeight(height)
        row.entry = entry
        row.raidCrafters = entry and raidCrafters and (raidCrafters[entry.baseProfession][entry.id] or {})
        row:EnableMouse(row.entry ~= nil)
        row:SetShown(entry ~= nil)
        local output = entry and mode ~= "guild" and recipeOutput(entry)
        if entry == current then currentOutput = output end
        local recipeIcon = output and output.icon
        local muted = entry and guildKnown and not guildKnown[entry.id]
        row:SetAlpha(muted and 0.62 or 1)
        row.icon:SetDesaturated(not not muted)
        row.icon:SetShown(not not recipeIcon)
        if recipeIcon then row.icon:SetTexture(recipeIcon) end
        local textX = recipeIcon and 42 or 7
        for _, region in ipairs({ row.name, row.note, row.source }) do
            local _, _, _, _, y = region:GetPoint()
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", textX, y)
        end
        row.source:SetWidth(349 - textX)
        if entry then
            row.name:SetText(entry.name)
            if (mode == "craft" or mode == "raid") and entry.skill and not contrast then
                row.name:SetTextColor(unpack(entry.skill.color))
            else
                row.name:SetTextColor(1, 1, 1)
            end
            row.note:SetText(entry.baseProfession and addon.GetProfessionLabel(entry.baseProfession, entry.group) or entry.group)
            local sourceLine = entry.source and entry.source:gsub("%s*[\r\n]+%s*", "  ·  ")
            if mode == "raid" then
                local names = row.raidCrafters
                local summary = #names > 0 and T("Gilde: %s"):format(table.concat(names, ", ", 1, math.min(2, #names)))
                    or T("Gilde: Kein Hersteller bekannt")
                if #names > 2 then summary = summary .. (" +%d"):format(#names - 2) end
                sourceLine = addon.GetProfessionLabel(entry.baseProfession) .. " · " .. summary
            end
            if mode == "guild" then
                sourceLine = table.concat(entry.overview, "  ·  ")
            end
            row.note:SetShown(sourceLine == nil and mode ~= "craft")
            row.source:SetShown(sourceLine ~= nil)
            row.source:SetText(sourceLine or "")
            local requiredSkill = mode == "craft" and entry.requiredSkill
            local useLevel = raidLevels and raidLevels[entry.id]
            local requirement = requiredSkill and T("Skill %d"):format(requiredSkill)
                or useLevel and useLevel > 0 and T("Ab Stufe %d"):format(useLevel)
            row.name:SetWidth((requirement and 253 or 349) - textX)
            row.count:SetText(requirement or "")
            row.skill:SetText(contrast and entry.skill and T(entry.skill.text) or "")
            if entry.skill then
                if contrast then row.skill:SetTextColor(1, 1, 1)
                else row.skill:SetTextColor(unpack(entry.skill.color)) end
            end
            if entry == current then
                row.background:SetColorTexture(contrast and 0.34 or 0.48, contrast and 0.34 or 0.25, contrast and 0.34 or 0.06, 1)
            else
                row.background:SetColorTexture(0.15, 0.125, 0.095, index % 2 == 1 and 1 or 0.62)
            end
        end
    end
    resultText:SetText((T("%d Treffer")):format(recipeCount))
    local showLists = loadedProfession ~= nil or mode == "guild" or mode == "raid"
    syncingListScroll = true
    listScroll:ClearAllPoints()
    listScroll:SetPoint("TOPLEFT", 382, -top)
    listScroll:SetHeight(VISIBLE_ROWS * (height + ROW_GAP) - ROW_GAP)
    listScroll:SetMinMaxValues(1, math.max(2, maxStart))
    listScroll:SetValue(listStart)
    listScroll:SetShown(showLists and maxStart > 1)
    syncingListScroll = false
    theme.PaintButton(craftTab, mode == "craft", contrast)
    theme.PaintButton(missingTab, mode == "missing", contrast)
    theme.PaintButton(guildTab, mode == "guild", contrast)
    craftTab:SetEnabled(mode ~= "craft")
    craftTab:SetText(catalogView and T("Rezeptkatalog") or T("Herstellen"))
    missingTab:SetEnabled(mode ~= "missing" and not catalogView)
    guildTab:SetEnabled(mode ~= "guild")
    disenchant:SetShown(mode ~= "guild" and requestedProfession == 333 and not not learnedProfessions[333])
    disenchant:SetEnabled(not InCombatLockdown())
    for _, control in ipairs(professionButtons) do
        local active = control.professionID and control.professionID == requestedProfession
        theme.PaintButton(control, active, contrast)
    end
    search:SetShown(showLists and mode ~= "guild")
    skillRange:SetShown(showLists and mode == "craft")
    if skillRange:IsShown() then skillRange:GenerateMenu() end
    listPanel:SetShown(showLists)
    detailsPanel:SetShown(showLists)
    resultText:SetShown(showLists and mode ~= "guild")
    theme.PaintButton(raid.tab, mode == "raid", contrast)
    raid.tab:SetEnabled(mode ~= "raid")
    raid.menu:SetShown(mode == "raid")
    raid.roleMenu:SetShown(mode == "raid")
    if mode == "raid" then
        raid.menu:GenerateMenu()
        raid.roleMenu:GenerateMenu()
    end
    guildShare:SetShown(mode == "guild")
    guildShare:SetEnabled(addon.guild.CanShare())
    guildShare:SetChecked(addon.guild.IsSharingEnabled())
    selected = current and current.id or nil
    showDetails(current, currentOutput, guildKnown)
end

addon.ApplyAccessibility = function()
    contrast = not not addon.GetSettings().highContrast
    theme.Refresh()
    if contrast then
        for _, frame in ipairs({ listPanel, detailsPanel }) do
            frame:SetBackdropColor(0, 0, 0, 1)
            frame:SetBackdropBorderColor(0.85, 0.85, 0.85, 1)
        end
    else
        for _, frame in ipairs({ listPanel, detailsPanel }) do
            frame:SetBackdropColor(0.075, 0.073, 0.056, 1)
            frame:SetBackdropBorderColor(0.42, 0.34, 0.21, 1)
        end
    end
    for _, control in ipairs(buttons) do
        theme.PaintButton(control, false, contrast)
    end
    if window:IsShown() then render() end
end

availableCount = function(info)
    if not info.craftable or info.disabled then return 0 end
    local count = trade.GetCraftableCount(info.recipeID, info.unlockedRecipeLevel) or 0
    if count <= 0 then return 0 end
    local cooldown, charges = addon.cooldowns.GetRemaining(info.recipeID, true)
    if charges then
        count = math.min(count, charges)
    elseif cooldown and cooldown > 0 then
        return 0
    end
    for _, requirement in ipairs(trade.GetRecipeRequirements(info.recipeID) or {}) do
        if not requirement.met then return 0 end
    end
    return count
end

local function restoreEnchantingPanel(closePanel)
    local saved = enchantTarget.nativePanel
    if not saved then return end
    if closePanel then saved.closePending = true end
    if InCombatLockdown() then return end
    local panel = saved.panel
    enchantTarget.nativePanel = nil
    if saved.closePending and panel:IsShown() then
        if HideUIPanel then HideUIPanel(panel) end
        if panel:IsShown() then panel:Hide() end
        if panel:IsShown() then
            enchantTarget.nativePanel = saved
            return
        end
    end
    panel:ClearAllPoints()
    for _, point in ipairs(saved.points) do panel:SetPoint(unpack(point)) end
    panel:SetClampedToScreen(saved.clamped)
    panel:SetAlpha(saved.alpha)
end

local function concealEnchantingPanel()
    local requestedAt = enchantTarget.requestedAt
    local panel = ProfessionsFrame
    if not requestedAt or not panel or enchantTarget.nativePanel or InCombatLockdown()
        or not window:IsShown() or not panel:IsShown() then return end
    enchantTarget.requestedAt = nil
    if GetTime() - requestedAt > 6 then return end
    local points = {}
    for index = 1, panel:GetNumPoints() do points[index] = { panel:GetPoint(index) } end
    enchantTarget.nativePanel = { panel = panel, points = points,
        clamped = panel:IsClampedToScreen(), alpha = panel:GetAlpha(), skill = enchantTarget.requestedSkill }
    panel:SetAlpha(0)
    panel:SetClampedToScreen(false)
    panel:ClearAllPoints()
    panel:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -100, -100)
    window:Raise()
end

enchantTarget.ConcealNativePanel = concealEnchantingPanel
if ShowUIPanel and hooksecurefunc then
    hooksecurefunc("ShowUIPanel", function(panel)
        if panel and panel == ProfessionsFrame and enchantTarget.requestedAt then concealEnchantingPanel() end
    end)
end

ownProfessionIsOpen = function()
    return ProfessionsFrame and ProfessionsFrame:IsShown() and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage:IsShown()
        and (not trade.IsTradeSkillReady or trade.IsTradeSkillReady())
        and not ((trade.IsTradeSkillLinked and trade.IsTradeSkillLinked())
            or (trade.IsTradeSkillGuild and trade.IsTradeSkillGuild())
            or (trade.IsTradeSkillGuildMember and trade.IsTradeSkillGuildMember())
            or trade.IsNPCCrafting() or trade.IsRuneforging())
end

craftingTransaction = function(info, schema)
    local transaction = CreateProfessionsRecipeTransaction(schema)
    transaction:SetRecraft(false)
    Professions.AllocateAllBasicReagents(transaction,
        not info.alwaysUsesLowestQuality and Professions.ShouldAllocateBestQualityReagents())
    return transaction
end

enchantTarget:SetupMenu(function(_, root)
    if cachedView then
        root:CreateTitle(T("Zielgegenstand auswählen"))
        return
    end
    local info = selected and not cachedView and trade.GetRecipeInfo(selected)
    if not info or not trade.GetEnchantItems or not ProfessionsUtil or not Professions
        or not CreateProfessionsRecipeTransaction then return end
    local schema = ProfessionsUtil.GetRecipeSchematic(info.recipeID, false, info.unlockedRecipeLevel)
    if not schema then return end
    local allocations = craftingTransaction(info, schema):GetCraftingReagentInfos()
    local found = false
    for _, guid in ipairs(trade.GetEnchantItems(info.recipeID, allocations) or {}) do
        local location = C_Item.GetItemLocation(guid)
        if location and location:IsValid() then
            local name = C_Item.GetItemName(location)
            if name then
                local caption = C_Item.GetItemLink(location) or name
                if location:IsEquipmentSlot() then
                    caption = caption .. T(" · Ausgerüstet")
                else
                    local bag, slot = location:GetBagAndSlot()
                    caption = caption .. (T(" · Tasche %d, Platz %d")):format(bag, slot)
                end
                root:CreateRadio(caption, function(id) return enchantTargetGUID == id end,
                    function(id)
                        enchantTargetGUID = id
                        enchantTarget.RefreshPreview()
                        craftButton:Enable()
                    end, guid)
                found = true
            end
        end
    end
    if not found then root:CreateTitle(T("Keine passenden Gegenstände")) end
end)

requestLiveProfession = function()
    if InCombatLockdown() or not loadedProfession or catalogView or not learnedProfessions[loadedProfession] then return end
    local active = ownProfessionIsOpen() and trade.GetBaseProfessionInfo()
    if active and active.professionID == loadedProfession then return end
    if enchantTarget.requestedSkill == loadedProfession then return end
    if trade.IsDataSourceChanging and trade.IsDataSourceChanging() then
        status:SetText(T("WoW lädt die Rezepte …"))
        return
    end
    if not trade.OpenTradeSkill then
        status:SetText(T("Öffne den passenden Beruf in WoW und lade die Rezeptliste erneut."))
        return
    end
    local skill = loadedProfession
    local requestedAt = GetTime()
    enchantTarget.requestedAt, enchantTarget.requestedSkill = requestedAt, skill
    status:SetText(T("WoW lädt die Rezepte …"))
    local ok, opened = pcall(trade.OpenTradeSkill, skill)
    if not ok or opened == false then
        enchantTarget.requestedAt, enchantTarget.requestedSkill = nil, nil
        status:SetText(T("Öffne den passenden Beruf in WoW und lade die Rezeptliste erneut."))
    else
        concealEnchantingPanel()
        C_Timer.After(6, function()
            if enchantTarget.requestedSkill ~= skill or not window:IsShown() then return end
            if enchantTarget.requestedAt and enchantTarget.requestedAt ~= requestedAt then return end
            enchantTarget.requestedAt, enchantTarget.requestedSkill = nil, nil
            if loadedProfession == skill then
                status:SetText(T("Öffne den passenden Beruf in WoW und lade die Rezeptliste erneut."))
            end
        end)
    end
end

craftSelected = function()
    if InCombatLockdown() or (mode ~= "craft" and mode ~= "raid") or not selected or catalogView or not learnedProfessions[loadedProfession] then return end
    local active = ownProfessionIsOpen() and trade.GetBaseProfessionInfo()
    if not active or active.professionID ~= loadedProfession or (trade.IsDataSourceChanging and trade.IsDataSourceChanging()) then return end
    local info = trade.GetRecipeInfo(selected)
    if not info or not info.learned then return end
    if info.isSalvageRecipe or info.isRecraft then
        status:SetText(T("Dieses Rezept braucht eine Zielauswahl im WoW-Berufsfenster."))
        return
    end
    if not CreateProfessionsRecipeTransaction or not ProfessionsUtil or not Professions then
        status:SetText(T("WoWs Materialauswahl ist noch nicht bereit."))
        return
    end
    local schema = ProfessionsUtil.GetRecipeSchematic(info.recipeID, false, info.unlockedRecipeLevel)
    if not schema or schema.recipeType == Enum.TradeskillRecipeType.Salvage then
        status:SetText(T("Für dieses Rezept ist das direkte Herstellen nicht verfügbar."))
        return
    end
    local isEnchant = info.isEnchantingRecipe or schema.recipeType == Enum.TradeskillRecipeType.Enchant
    local amount = isEnchant and 1 or craftAmount:GetNumber()
    if not isEnchant and (amount < 1 or amount > availableCount(info)) then
        status:SetText(T("Diese Menge ist gerade nicht herstellbar. Prüfe Vorrat und Voraussetzungen."))
        return
    end
    local transaction = craftingTransaction(info, schema)
    if not transaction:HasMetAllRequirements() or transaction:HasMissingDependentReagents() then
        status:SetText(T("WoW konnte die Pflichtmaterialien nicht vollständig zuweisen."))
        return
    end
    if isEnchant then
        if not trade.CraftEnchant or not trade.IsEnchantTargetValid then return end
        local guid = enchantTargetGUID
        local location = guid and C_Item.GetItemLocation(guid)
        if not location or not location:IsValid() or not trade.IsEnchantTargetValid(info.recipeID, guid, transaction:GetCraftingReagentInfos()) then
            enchantTargetGUID = nil
            render()
            status:SetText(T("Das Verzauberungsziel ist nicht mehr verfügbar. Wähle einen Gegenstand aus."))
            return
        end
        transaction:SetEnchantAllocation(Item:CreateFromItemGUID(guid))
        transaction:CraftEnchant(info.recipeID, 1)
        return
    end
    local required = {}
    for _, allocation in ipairs(transaction:CreateCraftingReagentInfoTbl()) do
        local id = allocation.reagent and allocation.reagent.itemID or allocation.itemID
        if id and id > 0 then required[id] = (required[id] or 0) + allocation.quantity end
    end
    for id, quantity in pairs(required) do
        local onHand = ProfessionsUtil.GetReagentQuantityInPossession({ itemID = id }, transaction:ShouldUseCharacterInventoryOnly())
        if quantity * amount > onHand then
            status:SetText(T("Diese Menge ist gerade nicht herstellbar. Prüfe Vorrat und Voraussetzungen."))
            return
        end
    end
    craftAmount:ClearFocus()
    transaction:CraftRecipe(info.recipeID, amount, info.unlockedRecipeLevel)
end

local excludedCatalogIDs = {}
local function refresh(profession, ids)
    loadedProfession = profession.professionID
    cachedView = false
    craftable, missing = {}, {}
    trainerGoals = {}
    local professionID = profession.professionID
    local group = addon.GetProfessionLabel(professionID, profession.professionName)
    local recipes = catalog[professionID] or {}
    local seen, learned = {}, {}
    excludedCatalogIDs = {}
    local available = 0
    for _, id in ipairs(ids) do
        local info = trade.GetRecipeInfo(id)
        if info and (info.isDummyRecipe or info.isGatheringRecipe or info.isRecraft) then
            seen[id], excludedCatalogIDs[id] = true, true
        end
        if info and info.name and not (info.isRecraft or info.isDummyRecipe or info.isGatheringRecipe) then
            if info.learned then
                learned[id] = true
                if Professions and Professions.GetHighestLearnedRecipe then
                    info = Professions.GetHighestLearnedRecipe(info) or info
                end
                local recipeID = info.recipeID or id
                learned[recipeID] = true
                if not seen[recipeID] then
                    seen[recipeID] = true
                    local child = trade.GetProfessionInfoByRecipeID(recipeID)
                    if not child or not child.skillLevel or child.skillLevel == 0 then child = profession end
                    local schema = trade.GetRecipeSchematic(recipeID, false, info.unlockedRecipeLevel)
                    local data = recipes[recipeID]
                    local count = availableCount(info)
                    craftable[#craftable + 1] = {
                        id = recipeID, name = info.name, group = group, baseName = group,
                        baseProfession = professionID, tier = professionID, icon = info.icon, count = count,
                        requiredSkill = addon.trainerRanks[recipeID] or (data and not data.b and data.q),
                        recipeLevel = info.unlockedRecipeLevel, currentSkill = child.skillLevel,
                        skillCap = child.maxSkillLevel, trivial = info.maxTrivialLevel,
                        skill = info.canSkillUp and (skillChances[info.relativeDifficulty] or unknownSkillUp) or noSkillUp,
                        skillPoints = info.canSkillUp and (info.numSkillUps or 0) or 0,
                        isEnchant = info.isEnchantingRecipe
                            or schema and schema.recipeType == Enum.TradeskillRecipeType.Enchant,
                        outputItemID = schema and schema.outputItemID,
                        outputQuantity = schema and schema.quantityMin,
                        search = lower(info.name .. " " .. group),
                    }
                    if count > 0 then available = available + 1 end
                end
            elseif not recipes[id] and not seen[id] then
                seen[id] = true
                local entry = catalogEntry(professionID, group, id)
                if entry then missing[#missing + 1] = entry end
            end
        end
    end
    for id, data in pairs(recipes) do
        local info = trade.GetRecipeInfo(id)
        if not learned[id] and not (info and (info.learned or info.isDummyRecipe or info.isGatheringRecipe or info.isRecraft)) then
            local rank = addon.trainerRanks[id]
            if rank then
                local goal = trainerGoals[professionID]
                if profession.skillLevel and rank > profession.skillLevel and (not goal or rank < goal.rank) then
                    trainerGoals[professionID] = { rank = rank, name = C_Spell.GetSpellName(id) or data.n }
                end
            end
        end
    end
    for id in pairs(learned) do seen[id], excludedCatalogIDs[id] = true, true end
    appendCatalogRecipes(missing, professionID, group, seen, addon.guild.GetKnownRecipeCrafters(professionID))

    local function byName(a, b)
        if a.name == b.name then return a.id < b.id end
        return a.name < b.name
    end
    table.sort(missing, byName)
    table.sort(craftable, function(a, b)
        if a.skill.rank ~= b.skill.rank then return a.skill.rank > b.skill.rank end
        if a.skillPoints ~= b.skillPoints then return a.skillPoints > b.skillPoints end
        if a.count ~= b.count then return a.count > b.count end
        return byName(a, b)
    end)
    status:SetText(T("%s  ·  %d jetzt herstellbar  ·  %d fehlend"):format(profession.professionName or T("Beruf"), available, #missing))
    local settings = addon.GetSettings()
    settings.recipeSnapshots = settings.recipeSnapshots or {}
    settings.recipeSnapshots[loadedProfession] = {
        name = profession.professionName or T("Beruf"),
        craftable = craftable, missing = missing, trainerGoals = trainerGoals, updated = time(),
        excludedCatalogIDs = excludedCatalogIDs,
    }
    addon.guild.RecordLearnedRecipes(profession, learned)
    addon.guild.RecordProfession(profession)
    addon.cooldowns.ObserveRecipes(craftable)
    render()
end

addon.OnCraftCooldownReady = function()
    if window:IsShown() and (mode == "craft" or mode == "raid") then render() end
end

local showProfessionCatalog
local function refreshMissingSources()
    if not loadedProfession or catalogView then return end
    local known, seen = addon.guild.GetKnownRecipeCrafters(loadedProfession), {}
    for id in pairs(excludedCatalogIDs) do seen[id] = true end
    for _, entry in ipairs(craftable) do seen[entry.id] = true end
    for _, entry in ipairs(missing) do
        seen[entry.id] = true
        entry.source = recipeSource(entry.id, known[entry.id])
        entry.search = lower(table.concat({ entry.name, entry.group, entry.source }, " "))
    end
    local group = addon.GetProfessionLabel(loadedProfession)
    appendCatalogRecipes(missing, loadedProfession, group, seen, known)
    table.sort(missing, compareCatalogNames)
end

addon.OnGuildChanged = function()
    addon.RefreshRecipeWishes()
    if not window:IsShown() then return end
    if mode == "guild" or mode == "raid" then
        render()
    elseif catalogView and loadedProfession then
        showProfessionCatalog(loadedProfession)
    elseif loadedProfession then
        refreshMissingSources()
        if mode == "missing" or mode == "raid" then render() end
    end
end

addon.OnRecipeWishesChanged = function()
    if recipeWish:IsShown() then
        recipeWish:SetText(addon.guild.IsRecipeWanted(recipeWish.recipeID) and T("Vormerkung entfernen") or T("Rezept vormerken"))
    end
    addon.RefreshRecipeWishes()
end

addon.OnRecipeFindsChanged = function()
    if mode ~= "guild" and catalogView and loadedProfession then
        showProfessionCatalog(loadedProfession)
        return
    end
    refreshMissingSources()
    if window:IsShown() and mode ~= "guild" then render() end
end

local function readLiveProfession(skillLineID)
    local profession = not InCombatLockdown() and ownProfessionIsOpen()
        and not (trade.IsDataSourceChanging and trade.IsDataSourceChanging()) and trade.GetBaseProfessionInfo()
    if not profession or profession.professionID ~= skillLineID then return end
    local ids = trade.GetAllRecipeIDs and trade.GetAllRecipeIDs()
    if not ids or #ids == 0 then
        if not trade.GetFilteredRecipeIDs or not Professions or not Professions.IsUsingDefaultFilters
            or not Professions.IsUsingDefaultFilters(true)
            or (trade.GetRecipeItemNameFilter and (trade.GetRecipeItemNameFilter() or "") ~= "")
            or not trade.GetShowLearned() then return end
        ids = trade.GetFilteredRecipeIDs()
    end
    if not ids or (#ids == 0 and next(catalog[skillLineID] or {})) then return end
    return profession, ids
end

local function loadLiveProfession(skillLineID)
    local profession, ids = readLiveProfession(skillLineID)
    if not profession then return false end
    if enchantTarget.requestedSkill == skillLineID then
        concealEnchantingPanel()
        if enchantTarget.nativePanel then enchantTarget.nativePanel.skill = skillLineID end
        enchantTarget.requestedAt, enchantTarget.requestedSkill = nil, nil
    end
    catalogView = false
    refresh(profession, ids)
    local order = addon.pendingOrderRecipe
    if order and order.profession == skillLineID then
        addon.pendingOrderRecipe = nil
        openOrderRecipe(order)
    end
    return true
end

showProfessionCatalog = function(skillLineID)
    loadedProfession, catalogView = skillLineID, true
    if mode ~= "raid" then mode = "craft" end
    craftable, missing, trainerGoals = {}, {}, {}
    local group = addon.GetProfessionLabel(skillLineID)
    appendCatalogRecipes(craftable, skillLineID, group, {}, addon.guild.GetKnownRecipeCrafters(skillLineID))
    table.sort(craftable, compareCatalogNames)
    local message = learnedProfessions[skillLineID] and T("Katalogvorschau · Materialien ansehen") or T("Nicht gelernt · Materialien ansehen")
    if #craftable == 0 then message = T("Öffne diesen Beruf in WoW und klicke erneut auf sein Symbol.") end
    status:SetText(("%s · %s"):format(group, message))
    render()
end

local function showSnapshot(skillLineID)
    local snapshots = addon.GetSettings().recipeSnapshots
    local snapshot = snapshots and snapshots[skillLineID]
    if not snapshot then
        showProfessionCatalog(skillLineID)
        return
    end
    loadedProfession, cachedView, catalogView = skillLineID, true, false
    craftable, missing, trainerGoals = snapshot.craftable, {}, snapshot.trainerGoals
    local excluded, known = {}, addon.guild.GetKnownRecipeCrafters(skillLineID)
    excludedCatalogIDs = snapshot.excludedCatalogIDs or {}
    for id in pairs(excludedCatalogIDs) do excluded[id] = true end
    for _, entry in ipairs(craftable) do excluded[entry.id] = true end
    for _, entry in ipairs(snapshot.missing or {}) do
        if not excluded[entry.id] then
            excluded[entry.id] = true
            local data = catalog[skillLineID] and catalog[skillLineID][entry.id]
            missing[#missing + 1] = catalogEntry(skillLineID, snapshot.name, entry.id, data, known[entry.id])
        end
    end
    appendCatalogRecipes(missing, skillLineID, snapshot.name, excluded, known)
    table.sort(missing, compareCatalogNames)
    status:SetText((T("%s  ·  Gespeicherter Stand  ·  %d fehlende Rezepte")):format(addon.GetProfessionLabel(skillLineID, snapshot.name), #missing))
    render()
end

loadProfession = function(skillLineID, preserveSelection)
    if enchantTarget.requestedSkill ~= skillLineID then
        enchantTarget.requestedAt, enchantTarget.requestedSkill = nil, nil
    end
    if addon.pendingOrderRecipe and addon.pendingOrderRecipe.profession ~= skillLineID then
        addon.pendingOrderRecipe = nil
    end
    if requestedProfession ~= skillLineID then selectedTier = nil end
    requestedProfession, loadedProfession = skillLineID, nil
    if not preserveSelection then listStart, selected = 1, nil end
    cachedView, catalogView, craftable, missing, trainerGoals = false, false, {}, {}, {}
    if not learnedProfessions[skillLineID] then
        showProfessionCatalog(skillLineID)
        return
    end
    if loadLiveProfession(skillLineID) then return end
    showSnapshot(skillLineID)
end

addon.OpenOrderRecipe = function(order)
    window:Show()
    if not learnedProfessions[order.profession] or InCombatLockdown() then return false end
    if loadedProfession ~= order.profession or cachedView or catalogView then
        addon.pendingOrderRecipe = order
        loadProfession(order.profession, true)
    end
    if loadedProfession == order.profession and not catalogView and openOrderRecipe(order) then return true end
    addon.pendingOrderRecipe = nil
    return false
end

local function recordOpenProfession()
    if not ownProfessionIsOpen() or (trade.IsDataSourceChanging and trade.IsDataSourceChanging()) then return end
    local current = trade.GetBaseProfessionInfo()
    if not current then return end
    local profession, ids = readLiveProfession(current.professionID)
    if not profession then return end
    local learned = {}
    for _, id in ipairs(ids) do
        local info = trade.GetRecipeInfo(id)
        if not info or not info.name then return end
        if info.learned and not (info.isRecraft or info.isDummyRecipe or info.isGatheringRecipe) then
            learned[id] = true
            learned[info.recipeID or id] = true
        end
    end
    addon.guild.RecordLearnedRecipes(profession, learned)
    addon.guild.RecordProfession(profession)
end

local function refreshProfessionButtons()
    learnedProfessions = {}
    local indices = { GetProfessions() }
    for slot = 1, 7 do
        local index = indices[slot]
        if index then
            local name, icon, rank, cap, _, _, id = GetProfessionInfo(index)
            if id and name then learnedProfessions[id] = { name = name, icon = icon, rank = rank, cap = cap } end
        end
    end
    for _, control in ipairs(professionButtons) do
        local id = control.professionID
        local learned = learnedProfessions[id]
        local texture = trade.GetTradeSkillTexture and trade.GetTradeSkillTexture(id)
        control.professionName = addon.GetProfessionLabel(id, learned and learned.name)
        control.icon:SetTexture(learned and learned.icon or texture or 134400)
        control.icon:SetDesaturated(not learned)
        control.caption:SetText(wrappedProfessionNames[control.professionName] or control.professionName)
        local hasRank = learned and learned.rank and learned.cap and learned.cap > 0
        control.rankBackground:SetShown(not not hasRank)
        control.rankText:SetText(hasRank and ("%d/%d"):format(learned.rank, learned.cap) or "")
        control.rankText:SetShown(not not hasRank)
        control:Show()
    end
    if loadedProfession and not catalogView and not learnedProfessions[loadedProfession] then
        local snapshots = addon.GetSettings().recipeSnapshots
        if snapshots then snapshots[loadedProfession] = nil end
        loadProfession(loadedProfession)
    end
end

local professionEvents = CreateFrame("Frame")
professionEvents:RegisterEvent("TRADE_SKILL_SHOW")
professionEvents:RegisterEvent("TRADE_SKILL_CLOSE")
professionEvents:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
professionEvents:RegisterEvent("TRADE_SKILL_DATA_SOURCE_CHANGED")
professionEvents:RegisterEvent("SKILL_LINES_CHANGED")
professionEvents:RegisterEvent("CHAT_MSG_SKILL")
professionEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
professionEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
professionEvents:RegisterEvent("BAG_UPDATE_DELAYED")
professionEvents:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        disenchant:Disable()
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        disenchant:Enable()
        if not window:IsShown() then restoreEnchantingPanel(true) end
    end
    if event == "BAG_UPDATE_DELAYED" then
        addon.planner.RefreshMaterials()
        if window:IsShown() and (mode == "craft" or mode == "raid") and loadedProfession and not cachedView and not catalogView then
            render()
        end
        return
    end
    if event == "TRADE_SKILL_CLOSE" then
        restoreEnchantingPanel()
        if loadedProfession then
            cachedView = true
            if window:IsShown() then render() end
        end
        return
    end
    if event == "SKILL_LINES_CHANGED" or event == "CHAT_MSG_SKILL" then
        if window:IsShown() then
            refreshProfessionButtons()
            render()
        end
        return
    end
    if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE"
        or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        if event == "TRADE_SKILL_SHOW" and enchantTarget.requestedAt then concealEnchantingPanel() end
        if enchantTarget.nativePanel and not enchantTarget.requestedSkill and trade.GetBaseProfessionInfo then
            local profession = trade.GetBaseProfessionInfo()
            if profession and profession.professionID ~= enchantTarget.nativePanel.skill then restoreEnchantingPanel() end
        end
        if not (requestedProfession and window:IsShown() and loadLiveProfession(requestedProfession)) then
            recordOpenProfession()
        end
    end
end)

do
    local queued = false
    local function refreshPrices()
        if queued or not window:IsShown() then return end
        queued = true
        C_Timer.After(0, function()
            queued = false
            if window:IsShown() then render() end
        end)
    end
    craftAmount:SetScript("OnTextChanged", refreshPrices)
    addon.OnAuctionPricesChanged = function()
        refreshPrices()
        addon.planner.RefreshMaterials()
    end
end
search:SetScript("OnTextChanged", function() listStart, selected = 1, nil; render() end)
search:SetScript("OnEditFocusGained", function() searchHint:Hide() end)
search:SetScript("OnEditFocusLost", function() searchHint:SetShown(search:GetText() == "") end)
guildRecipeSearch:SetScript("OnTextChanged", function(self)
    guildRecipeHint:SetShown(self:GetText() == "" and not self:HasFocus())
    if activeMember then
        setExtraDetails(T("Gelernte Rezepte"), describeGuildRecipes(activeMember))
        materialTitle:Hide()
    end
end)
guildRecipeSearch:SetScript("OnEditFocusGained", function() guildRecipeHint:Hide() end)
guildRecipeSearch:SetScript("OnEditFocusLost", function(self) guildRecipeHint:SetShown(self:GetText() == "") end)
guildRecipeSearch:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
guildRecipeSearch:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

window:SetScript("OnShow", function()
    raid.roleChoice = nil
    window:SetScale(addon.GetWindowPercent() / 100)
    refreshProfessionButtons()
    addon.ApplyAccessibility()
    addon.guild.StartAutoRecipes()
    if requestedProfession and learnedProfessions[requestedProfession] then loadLiveProfession(requestedProfession) end
    recordOpenProfession()
    render()
end)

window:SetScript("OnHide", function()
    enchantTarget.requestedAt = nil
    enchantTarget.requestedSkill = nil
    enchantTarget.openMenuRequest = nil
    restoreEnchantingPanel(true)
    addon.planner.Hide()
    addon.planner.HideProfit()
    addon.guild.StopAutoRecipes()
    addon.pendingOrderRecipe = nil
    if loadedProfession then cachedView = true end
end)

do
    local steps = {
        { title = "Sprache auswählen", text = "Wähle die Sprache für den Berufskompass. Die Sprache des WoW-Clients ist vorausgewählt.",
            language = true, cardX = 220, cardY = 165 },
        { title = "Beruf auswählen", text = "Wähle oben einen Beruf. Farbige Symbole zeigen gelernte Berufe. Ausgegraute Berufe kannst du anklicken, um ihre Rezepte und Materialien nachzuschlagen.",
            x = 12, y = 49, width = 796, height = 75, cardX = 26, cardY = 201 },
        { title = "Zwischen Ansichten wechseln", text = "Herstellen zeigt deine gelernten Rezepte. Unter Fehlende Rezepte findest du Bezugsquellen und Beutehinweise. Beim Wechsel zu einem ungelernten Beruf öffnet sich der Rezeptkatalog.",
            x = 17, y = 128, width = 670, height = 35, cardX = 26, cardY = 204 },
        { title = "Rezepte finden",
            text = "Links siehst du die Rezepte für %s. Suche nach einem Namen oder wähle einen Skillbereich. Mit dem Mausrad oder der Scrollleiste gehst du durch die Liste.",
            noProfession = "Wähle oben einen Beruf aus, um seine Rezepte zu sehen. Auch ohne gelernten Beruf kannst du im Rezeptkatalog suchen und die Materialien nachschlagen.",
            example = true, view = "craft", x = 15, y = 165, width = 384, height = 443, cardX = 409, cardY = 215 },
        { title = "Materialien und Herstellung", text = "Rechts siehst du benötigte und vorhandene Materialien. Über das Produktbild prüfst du Werte und Effekte. Bei einem gelernten Rezept kannst du die Menge einstellen und es herstellen, wenn WoW es zulässt.",
            view = "craft", x = 406, y = 174, width = 402, height = 435, cardX = 23, cardY = 237 },
        { title = "Auktionspreise", text = "TGC speichert Preise bei Auktionshausbesuchen. Die Materialliste zeigt Stückpreise und schätzt den Einkauf für die fehlende Menge. Die letzten Preise bleiben unterwegs sichtbar.",
            view = "craft", x = 417, y = 342, width = 376, height = 194, cardX = 22, cardY = 228 },
        { title = "Verzauberungen prüfen", text = "Wähle das Rüstungsstück bei einer Verzauberung in TGC aus. Fahre vor dem Verzaubern über das Gegenstandssymbol, um Werte und vorhandene Verzauberungen zu prüfen.",
            view = "craft", x = 419, y = 543, width = 378, height = 38, cardX = 25, cardY = 289 },
        { title = "Stufen und Gewinn planen", text = "Unter Planer findest du den Levelplaner mit gespeichertem Skillziel und den Profitplaner. Der Profitplaner sortiert gelernte Rezepte nach geschätztem Gewinn vor Gebühren.",
            view = "craft", x = 572, y = 128, width = 116, height = 35, cardX = 408, cardY = 188 },
        { title = "Cooldowns im Blick behalten", text = "Unter Cooldowns siehst du, wann du Rezepte mit Wartezeit wieder herstellen kannst. Den Erinnerungston aktivierst du in den Add-on-Einstellungen.",
            x = 443, y = 128, width = 126, height = 35, cardX = 408, cardY = 188 },
        { title = "Mit der Gilde teilen", text = "Im Gildenreiter siehst du Charaktere deiner Gilde, die ihre Handwerksfertigkeiten teilen. Deine eigene Freigabe kannst du in den Add-on-Einstellungen einschalten.",
            view = "guild", x = 351, y = 128, width = 95, height = 35, cardX = 410, cardY = 183 },
        { title = "Gesuchte Rezepte", text = "Merke ungelernte Rezepte vor. Unter Gilde siehst du, wer welche Vorlage sucht. Hinweise erscheinen auch beim Looten sowie in den Tooltips in Taschen, Bank und Auktionshaus.",
            view = "guild", x = 412, y = 578, width = 384, height = 33, cardX = 25, cardY = 278 },
        { title = "Herstellungsanfragen", text = "Stelle am Rezept eine Gildenanfrage mit Stückzahl und Angebot. Unter Gilde übernimmt jemand den Auftrag. Bei normaler WoW-Post kann TGC Versand und Empfang automatisch zuordnen.",
            view = "guild", x = 592, y = 542, width = 203, height = 34, cardX = 25, cardY = 274 },
        { title = "Berufskompass anpassen", text = "Öffne die WoW-Optionen und wähle unter Add-ons den Berufskompass. Dort findest du Fenstergröße, Tastenkürzel, Kontrast, Vorlesen und diese Einführung. Im HUD-Bearbeitungsmodus kannst du die Fensterecke ziehen.",
            x = 11, y = 4, width = 798, height = 41, cardX = 414, cardY = 54 },
    }
    local outline = CreateFrame("Frame", nil, window, "BackdropTemplate")
    outline:SetFrameLevel(window:GetFrameLevel() + 20)
    outline:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    outline:SetBackdropBorderColor(1, 0.82, 0.32, 1)
    outline:EnableMouse(false)
    outline:Hide()

    local card = CreateFrame("Frame", nil, window, "BackdropTemplate")
    card:SetSize(398, 188)
    card:SetFrameLevel(window:GetFrameLevel() + 21)
    card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    card:EnableMouse(true)
    card:Hide()
    local heading = label(card, "GameFontNormalLarge", 14, -13, 370)
    local body = label(card, "GameFontHighlight", 14, -41, 370)
    body:SetJustifyV("TOP")
    body:SetHeight(97)
    local languageMenu = CreateFrame("DropdownButton", nil, card, "WowStyle1DropdownTemplate")
    languageMenu:SetPoint("TOPLEFT", 13, -100)
    languageMenu:SetWidth(370)
    addon.ConfigureLanguageMenu(languageMenu)
    local progress = label(card, "GameFontHighlightSmall", 14, -91, 350)
    progress:ClearAllPoints()
    progress:SetPoint("BOTTOMLEFT", 15, 47)

    local stepIndex, examplePrepared = 1, false
    local function prepareTutorialExample()
        if examplePrepared then return end
        examplePrepared = true
        local exampleID = learnedProfessions[loadedProfession] and loadedProfession
        if not exampleID then
            for _, id in ipairs(professionOrder) do
                if learnedProfessions[id] then
                    exampleID = id
                    break
                end
            end
        end
        exampleID = exampleID or 185
        mode, selectedTier, listStart, selected = "craft", nil, 1, nil
        if search:GetText() ~= "" then search:SetText("") end
        loadProfession(exampleID)
        if not loadedProfession then showProfessionCatalog(exampleID) end
    end
    local function finishTutorial()
        local settings = addon.GetAccountSettings()
        settings.language = settings.language or "auto"
        settings.tutorialSeen = true
        outline:Hide()
        card:Hide()
    end

    local function guideButton(caption, width, x, action)
        local control = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
        control:SetSize(width, 25)
        control:SetPoint("BOTTOMLEFT", x, 12)
        addon.BindText(control, "SetText", caption)
        control:SetScript("OnClick", action)
        return control
    end

    local showTutorialStep
    local skip = guideButton("Überspringen", 114, 12, finishTutorial)
    local back = guideButton("Zurück", 86, 176, function() showTutorialStep(stepIndex - 1) end)
    local advance = guideButton("Weiter", 92, 272, function()
        if steps[stepIndex].language and not addon.GetAccountSettings().language then addon.SetLanguage("auto") end
        if stepIndex == #steps then finishTutorial() else showTutorialStep(stepIndex + 1) end
    end)

    showTutorialStep = function(index)
        stepIndex = math.max(1, math.min(index, #steps))
        local step = steps[stepIndex]
        if step.example then prepareTutorialExample() end
        if step.view and mode ~= step.view then switchMode(step.view) end
        local text = T(step.text)
        if step.example then
            local profession = loadedProfession and learnedProfessions[loadedProfession]
            text = profession and text:format(profession.name) or T(step.noProfession)
        end
        if not step.language then
            outline:ClearAllPoints()
            outline:SetPoint("TOPLEFT", window, "TOPLEFT", step.x, -step.y)
            outline:SetSize(step.width, step.height)
        end
        languageMenu:SetShown(not not step.language)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", window, "TOPLEFT", step.cardX, -step.cardY)
        heading:SetText(T(step.title))
        body:SetText(text)
        progress:SetText((T("Einführung · %d / %d")):format(stepIndex, #steps))
        back:SetEnabled(stepIndex > 1)
        skip:SetShown(stepIndex < #steps)
        advance:SetText(stepIndex == #steps and T("Fertig") or step.language and T("Fortfahren") or T("Weiter"))
        local highContrast = addon.GetSettings().highContrast
        card:SetBackdropColor(highContrast and 0 or 0.09, highContrast and 0 or 0.067, highContrast and 0 or 0.047, 1)
        card:SetBackdropBorderColor(0.96, 0.77, 0.37, 1)
        outline:SetShown(not step.language)
        card:Show()
    end

    function addon.StartTutorial()
        window:Show()
        examplePrepared = false
        showTutorialStep(1)
    end

    addon.OnLanguageChanged(function()
        if card:IsShown() then showTutorialStep(stepIndex) end
    end)

    window:HookScript("OnShow", function()
        if not addon.GetAccountSettings().tutorialSeen or not addon.GetAccountSettings().language then
            examplePrepared = false
            showTutorialStep(1)
        end
    end)
    window:HookScript("OnHide", function()
        outline:Hide()
        card:Hide()
    end)
end

addon.OnLanguageChanged(function()
    status:SetText(loadedProfession and "" or T("Wähle zuerst einen Beruf."))
    if window:IsShown() then
        refreshProfessionButtons()
        render()
    end
end)

SLASH_TSUMIKARASGUILDCRAFTBOOK1 = "/tgc"
function BerufskompassForever_Toggle()
    window:SetShown(not window:IsShown())
end
SlashCmdList.TSUMIKARASGUILDCRAFTBOOK = BerufskompassForever_Toggle
