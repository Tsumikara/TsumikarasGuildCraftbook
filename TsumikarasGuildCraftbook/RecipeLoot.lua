local _, addon = ...
local T = addon.Translate
local theme = addon.theme
local container = C_Container
local recipeItems = addon.recipeItems
local recipeItemClass = Enum.ItemClass and Enum.ItemClass.Recipe or 9
local bankOpen, bankScanQueued = false, false
local recipesBySpell
local lootSources = {}
local lootClosed = false
local sourceRefreshQueued = false
local findsBySpell
local pendingItemData = {}

local function isRecipeItem(id)
    if recipeItems[id] then return true end
    local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(id)
    return not (issecretvalue and issecretvalue(classID)) and classID == recipeItemClass
end

local function resolveRecipe(id)
    if recipeItems[id] then return recipeItems[id] end
    if not isRecipeItem(id) or not C_Item.GetItemSpell then return nil end
    local _, spellID = C_Item.GetItemSpell(id)
    if not spellID or (issecretvalue and issecretvalue(spellID)) then return nil end
    if not recipesBySpell then
        recipesBySpell = {}
        for profession, recipes in pairs(addon.recipes) do
            for recipe in pairs(recipes) do
                recipesBySpell[recipe] = recipesBySpell[recipe] == nil and profession or false
            end
        end
    end
    local profession = recipesBySpell[spellID]
    if profession then return { profession, spellID } end
end

local function cleanSourceName(name)
    if type(name) == "string" and #name <= 120 and not name:find("[|;%c]") then return name end
    return ""
end

local function indexFinds()
    if findsBySpell then return end
    findsBySpell = {}
    for id, entry in pairs(addon.GetAccountSettings().recipeFinds or {}) do
        if entry.spell then
            findsBySpell[entry.spell] = findsBySpell[entry.spell] or {}
            findsBySpell[entry.spell][id] = entry
        end
    end
end

local function notifyRecipeSourcesChanged()
    if sourceRefreshQueued then return end
    sourceRefreshQueued = true
    C_Timer.After(0, function()
        sourceRefreshQueued = false
        if addon.OnRecipeFindsChanged then addon.OnRecipeFindsChanged() end
    end)
end

local function recordFind(id, recipe, npc, name)
    indexFinds()
    local settings = addon.GetAccountSettings()
    settings.recipeFinds = settings.recipeFinds or {}
    local entry = settings.recipeFinds[id]
    if not entry then
        entry = { sources = {} }
        settings.recipeFinds[id] = entry
    end
    if recipe then entry.profession = recipe[1] end
    local changed = recipe and entry.spell ~= recipe[2]
    if changed then
        if entry.spell then findsBySpell[entry.spell][id] = nil end
        entry.spell = recipe[2]
        findsBySpell[entry.spell] = findsBySpell[entry.spell] or {}
        findsBySpell[entry.spell][id] = entry
    end
    if npc and (entry.sources[npc] == nil or (entry.sources[npc] == "" and name ~= "")) then
        entry.sources[npc] = name
        changed = true
    end
    if changed then notifyRecipeSourcesChanged() end
    return changed
end

function addon.GetObservedProfessionRecipes(profession)
    local ids = {}
    for itemID, entry in pairs(addon.GetAccountSettings().recipeFinds or {}) do
        local known = recipeItems[itemID]
        if entry.spell and (entry.profession or (known and known[1])) == profession then ids[entry.spell] = true end
    end
    return ids
end

function addon.GetObservedMerchantNames(spell)
    local names, seen = {}, {}
    indexFinds()
    for _, entry in pairs(findsBySpell[spell] or {}) do
        for name in pairs(entry.merchants or {}) do
            if not seen[name] then names[#names + 1], seen[name] = name, true end
        end
    end
    table.sort(names)
    return names
end

-- Seed examples observed in Forever. Additional merchants are learned in game.
-- https://foreverdb.net/npc/8934-christopher-hewen
-- https://foreverdb.net/item/3371-empty-vial
-- https://foreverdb.net/item/2678-mild-spices
-- https://foreverdb.net/vendors?tab=zones
-- https://foreverdb.net/npc/2393-christoph-jeffcoat
-- https://foreverdb.net/npc/9179-jazzrik
-- https://foreverdb.net/npc/5128-bombus-finespindle
local commonMaterialVendors = {
    { name = "Christopher Hewen", map = 52, x = 0.523, y = 0.529, faction = "Alliance", items = { 2678, 3371 } },
    { name = "Vendor-Tron 1000", map = 66, x = 0.603, y = 0.381, items = { 2320, 2678, 3371, 8343 } },
    { name = "Keena", map = 14, x = 0.740, y = 0.328, faction = "Horde",
        items = { 2320, 2321, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4399, 4400, 8343, 8925 } },
    { name = "Christoph Jeffcoat", map = 25, x = 0.623, y = 0.191, faction = "Horde",
        items = { 2320, 2321, 2324, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857, 4289, 4291, 4399, 4400 } },
    { name = "Jazzrik", map = 48, x = 0.423, y = 0.526, items = { 2880, 3466, 3857 } },
    { name = "Bombus Finespindle", map = 87, x = 0.395, y = 0.341, faction = "Alliance", items = { 2320, 8343 } },
    { name = "Androd Fadran", map = 14, x = 0.451, y = 0.469, faction = "Alliance",
        items = { 2320, 2321, 4289, 4291, 8343, 14341 } },
    { name = "Deneb Walker", map = 14, x = 0.270, y = 0.588, faction = "Alliance", items = { 3371, 3372, 8925 } },
}
local materialVendorZones = {
    [14] = "Arathihochland",
    [25] = "Vorgebirge des Hügellands",
    [48] = "Ödland",
    [52] = "Westfall",
    [66] = "Desolace",
    [87] = "Eisenschmiede",
}

function addon.GetMaterialVendors(itemID)
    local settings = addon.GetAccountSettings()
    local saved = settings.materialVendors and settings.materialVendors[itemID]
    local vendors = {}
    local faction = UnitFactionGroup("player")
    for _, vendor in ipairs(commonMaterialVendors) do
        if not vendor.faction or vendor.faction == faction then
            for _, id in ipairs(vendor.items) do
                if id == itemID then
                    vendors[vendor.name] = { map = vendor.map, x = vendor.x, y = vendor.y }
                    break
                end
            end
        end
    end
    for name, entry in pairs(saved or {}) do
        local known = vendors[name]
        vendors[name] = { map = known and known.map or entry.map, zone = entry.zone,
            x = known and known.x, y = known and known.y }
    end
    local lines = {}
    local current = GetZoneText and GetZoneText()
    if issecretvalue and issecretvalue(current) then current = nil end
    for name, entry in pairs(vendors) do
        local map = entry.map and C_Map.GetMapInfo(entry.map)
        local mapName = map and map.name
        local fallback = materialVendorZones[entry.map]
        local zone = fallback and T(fallback) or mapName or (entry.zone ~= "" and entry.zone or nil)
        lines[#lines + 1] = { name = name, zone = zone, map = entry.map, x = entry.x, y = entry.y,
            nearby = current ~= nil and (zone == current or mapName == current or entry.zone == current) }
    end
    table.sort(lines, function(a, b)
        if a.nearby ~= b.nearby then return a.nearby end
        if a.zone ~= b.zone then return (a.zone or "") < (b.zone or "") end
        return a.name < b.name
    end)
    return lines
end

local function showVendorMap(vendor)
    if not vendor.map then return end
    local openMap = OpenWorldMap or C_Map.OpenWorldMap
    if not openMap then return end
    openMap(vendor.map)
    if vendor.x and vendor.y and UiMapPoint and UiMapPoint.CreateFromCoordinates and C_Map.SetUserWaypoint
        and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(vendor.map)) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(vendor.map, vendor.x, vendor.y))
    end
end

function addon.CreateMaterialIcon(row, size, inset)
    local frame = CreateFrame("Button", nil, row)
    frame:SetPoint("LEFT", inset, 0)
    frame:SetSize(size, size)
    frame:EnableMouse(true)
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    local expanded
    local function show(self)
        if not row.itemID then return end
        expanded = IsShiftKeyDown()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(row.itemID)
        local vendors = addon.GetMaterialVendors(row.itemID)
        if #vendors > 0 then
            GameTooltip:AddLine(T("Händler"), 1, 0.82, 0.32)
            if expanded and #vendors > 1 then
                local previousZone
                for _, vendor in ipairs(vendors) do
                    local zone = vendor.zone or T("Gebiet unbekannt")
                    if previousZone ~= zone then
                        GameTooltip:AddLine(zone, 0.88, 0.78, 0.58, true)
                        previousZone = zone
                    end
                    GameTooltip:AddLine(vendor.name, 1, 1, 1, true)
                end
            else
                local first = vendors[1]
                GameTooltip:AddLine(first.zone and ("%s · %s"):format(first.name, first.zone) or first.name, 1, 1, 1, true)
                if #vendors > 1 then
                    GameTooltip:AddLine(T("+ %d weitere · Umschalt halten"):format(#vendors - 1), 0.72, 0.72, 0.72, true)
                end
            end
            GameTooltip:AddLine(T("Klicken für Händlerkarte"), 0.72, 0.72, 0.72, true)
        end
        if addon.planner then addon.planner.AddStockTooltip(GameTooltip, row.itemID) end
        GameTooltip:Show()
    end
    local function hide(self)
        self:SetScript("OnUpdate", nil)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    frame:SetScript("OnEnter", function(self)
        show(self)
        self:SetScript("OnUpdate", function(owner)
            if GameTooltip:IsOwned(owner) and expanded ~= IsShiftKeyDown() then show(owner) end
        end)
    end)
    frame:SetScript("OnLeave", hide)
    frame:SetScript("OnHide", hide)
    frame:SetScript("OnClick", function(self)
        if not row.itemID or not MenuUtil or not MenuUtil.CreateContextMenu then return end
        local vendors = addon.GetMaterialVendors(row.itemID)
        if #vendors == 0 then return end
        hide(self)
        MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateTitle(T("Händler auf der Karte"))
            for _, vendor in ipairs(vendors) do
                local label = vendor.zone and ("%s · %s"):format(vendor.name, vendor.zone) or vendor.name
                local entry = root:CreateButton(label, showVendorMap, vendor)
                entry:SetEnabled(vendor.map ~= nil)
            end
        end)
    end)
    return icon
end

local function scanMerchantRecipes()
    if not GetNumMerchantItems or not GetMerchantItemLink then return end
    local guid = UnitGUID("npc")
    if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) or not guid:match("^Creature%-") then return end
    local name = UnitName("npc")
    if issecretvalue and issecretvalue(name) then return end
    name = cleanSourceName(name)
    if name == "" then return end
    local settings = addon.GetAccountSettings()
    settings.materialVendors = settings.materialVendors or {}
    local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local zone = GetZoneText and GetZoneText()
    if issecretvalue and issecretvalue(map) then map = nil end
    if issecretvalue and issecretvalue(zone) then zone = nil end
    for slot = 1, GetNumMerchantItems() do
        local link = GetMerchantItemLink(slot)
        if type(link) == "string" and not (issecretvalue and issecretvalue(link)) then
            local itemID = tonumber(link:match("|Hitem:(%d+)"))
            if itemID and C_Item.GetItemInfoInstant then
                local _, _, _, _, _, class = C_Item.GetItemInfoInstant(itemID)
                if class and not (issecretvalue and issecretvalue(class))
                    and (class == Enum.ItemClass.Tradegoods or class == Enum.ItemClass.Reagent
                        or class == Enum.ItemClass.Consumable or class == Enum.ItemClass.Miscellaneous) then
                    local known = settings.materialVendors[itemID] or {}
                    known[name] = { map = map, zone = zone }
                    settings.materialVendors[itemID] = known
                end
            end
            local recipe = itemID and resolveRecipe(itemID)
            if recipe then
                recordFind(itemID, recipe)
                local entry = addon.GetAccountSettings().recipeFinds[itemID]
                entry.merchants = entry.merchants or {}
                if not entry.merchants[name] then
                    entry.merchants[name] = true
                    notifyRecipeSourcesChanged()
                end
            end
        end
    end
end

function addon.GetObservedRecipeSource(spell)
    indexFinds()
    local entries = findsBySpell[spell]
    if not entries or not next(entries) then return end
    local names, seen = {}, {}
    for _, entry in pairs(entries) do
        for npc, name in pairs(entry.sources) do
            if not seen[npc] or seen[npc] == "" then seen[npc] = name end
        end
    end
    for npc, name in pairs(seen) do
        names[#names + 1] = name ~= "" and name or ("NPC #%d"):format(npc)
    end
    table.sort(names)
    if #names > 0 then return T("In Forever beobachtet · Beute von %s"):format(table.concat(names, ", ")), true end
    return T("In Forever gefunden · Quelle unbekannt")
end

function addon.ReceiveRecipeFind(payload)
    local id, profession, spell, npc, name = payload:match("^(%d+):(%d+):(%d+):(%d+):(.*)$")
    id, profession, spell, npc = tonumber(id), tonumber(profession), tonumber(spell), tonumber(npc)
    if not id or id < 1 or id > 2147483647 or npc > 2147483647 or #payload > 220 then return end
    local recipes = addon.recipes[profession]
    if not recipes or not recipes[spell] then return end
    local known = recipeItems[id]
    if known and (known[1] ~= profession or known[2] ~= spell) then return end
    local settings = addon.GetAccountSettings()
    local entry = settings.recipeFinds and settings.recipeFinds[id]
    if entry and entry.spell and entry.spell ~= spell then return end
    recordFind(id, { profession, spell }, npc > 0 and npc or nil, cleanSourceName(name))
end

local function observeItem(id, recipe, npc, name)
    if not recipe and not isRecipeItem(id) then return end
    name = cleanSourceName(name)
    if recordFind(id, recipe, npc, name) and recipe then
        local wire = ("%d:%d:%d:"):format(id, recipe[1], recipe[2])
        local sources = addon.GetAccountSettings().recipeFinds[id].sources
        if npc or not next(sources) then
            addon.guild.ShareRecipeFind(wire .. (npc or 0) .. ":" .. name)
        else
            for sourceID, sourceLabel in pairs(sources) do
                addon.guild.ShareRecipeFind(wire .. sourceID .. ":" .. sourceLabel)
            end
        end
    end
    if not recipe and not pendingItemData[id] and C_Item.RequestLoadItemDataByID
        and C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(id) then
        pendingItemData[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
end

local function sourceName(guid)
    for _, unit in ipairs({ "target", "mouseover", "focus", "softinteract", "softenemy" }) do
        local unitGUID = UnitGUID(unit)
        if not (issecretvalue and issecretvalue(unitGUID)) and unitGUID == guid then
            local name, surname = UnitName(unit)
            if not (issecretvalue and (issecretvalue(name) or issecretvalue(surname))) and name then
                return surname and surname ~= "" and (name .. " " .. surname) or name
            end
        end
    end
end

local function captureLootSources()
    if not (GetLootSourceInfo and GetLootSlotLink and GetNumLootItems) then return end
    if lootClosed then lootSources, lootClosed = {}, false end
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        local id = type(link) == "string" and not (issecretvalue and issecretvalue(link))
            and tonumber(link:match("|Hitem:(%d+)"))
        local sources = id and { GetLootSourceInfo(slot) }
        if sources and #sources > 0 then
            local guid = sources[1]
            local npc = #sources == 2 and type(guid) == "string" and not (issecretvalue and issecretvalue(guid))
                and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
            local previous = lootSources[id]
            if not npc or npc == 0 or previous == false or (previous and previous.guid ~= guid) then
                lootSources[id] = false
            else
                lootSources[id] = { guid = guid, npc = npc, name = sourceName(guid) or (previous and previous.name) }
            end
        end
    end
end

local function scanContainers(bags)
    local items = {}
    for _, bag in ipairs(bags) do
        local slots = container.GetContainerNumSlots(bag)
        for slot = 1, slots or 0 do
            local info = container.GetContainerItemInfo(bag, slot)
            if info and not (issecretvalue and (issecretvalue(info.itemID) or issecretvalue(info.stackCount)))
                and info.itemID and isRecipeItem(info.itemID) then
                items[info.itemID] = (items[info.itemID] or 0) + (info.stackCount or 1)
            end
        end
    end
    return items
end

local function scanBank()
    if not bankOpen or not C_Bank or not C_Bank.CanViewBank(Enum.BankType.Character) then return end
    local tabs = C_Bank.FetchPurchasedBankTabIDs(Enum.BankType.Character)
    if not tabs or #tabs == 0 or #tabs ~= C_Bank.FetchNumPurchasedBankTabs(Enum.BankType.Character) then return end
    for _, bag in ipairs(tabs) do
        if (container.GetContainerNumSlots(bag) or 0) == 0 then return end
    end
    addon.GetSettings().recipeBank = { items = scanContainers(tabs), updated = time() }
end

local function queueBankScan()
    if not bankOpen or bankScanQueued then return end
    bankScanQueued = true
    C_Timer.After(0, function()
        bankScanQueued = false
        scanBank()
    end)
end

local function dateLabel(stamp)
    return date("%d.%m.%Y %H:%M", stamp)
end

local function candidateNames(candidates)
    local names = {}
    for _, candidate in ipairs(candidates) do names[#names + 1] = candidate.name end
    return table.concat(names, ", ")
end

local function isCarriedItem(owner, itemID)
    if not owner or not owner.GetBagID or not owner.GetID then return false end
    local bag, slot = owner:GetBagID(), owner:GetID()
    if issecretvalue and (issecretvalue(bag) or issecretvalue(slot)) then return false end
    if type(bag) ~= "number" or type(slot) ~= "number" or slot < 1
        or bag < 0 or bag > (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) then return false end
    local info = container.GetContainerItemInfo(bag, slot)
    return info and not (issecretvalue and (issecretvalue(info) or issecretvalue(info.itemID)))
        and info.itemID == itemID
end

if TooltipDataProcessor and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip ~= GameTooltip or tooltip:IsForbidden() or not IsInGuild() then return end
        local auction = AuctionHouseFrame or AuctionFrame
        local bank = BankFrame
        local itemOwner = tooltip:GetOwner()
        local owner = itemOwner
        while owner and owner ~= auction and owner ~= bank do owner = owner:GetParent() end
        if owner and not owner:IsShown() then return end
        if not data or (issecretvalue and issecretvalue(data)) then return end
        local id = data.id
        if type(id) ~= "number" or (issecretvalue and issecretvalue(id)) or id <= 0 then return end
        if not owner and not isCarriedItem(itemOwner, id) then return end
        local recipe = resolveRecipe(id)
        if not recipe then return end
        local wishers = addon.guild.GetRecipeWishers(recipe[2])
        if #wishers > 0 then
            tooltip:AddLine(T("Gilde · Gesucht von: %s"):format(table.concat(wishers, ", ")), 1, 0.85, 0.55, true)
        end
        local needs, checked, names = addon.guild.GetRecipeNeeds(recipe[1], recipe[2])
        if checked == 0 then
            tooltip:AddLine(T("Gilde · Keine geteilte Rezeptliste für diesen Beruf."), 0.8, 0.8, 0.8, true)
        elseif not owner or owner == bank then
            if #needs > 0 then
                tooltip:AddLine(T("Gilde · Fehlt laut geteiltem Stand: %s"):format(candidateNames(needs)), 1, 0.85, 0.55, true)
            else
                tooltip:AddLine(T("Gilde · Kein Bedarf in den geteilten Rezeptlisten."), 0.8, 0.8, 0.8, true)
            end
        elseif #names > 0 then
            tooltip:AddLine(T("Gilde · Bereits gelernt: %s"):format(table.concat(names, ", ")), 0.65, 1, 0.65, true)
        else
            tooltip:AddLine(T("Gilde · In den geteilten Rezeptlisten nicht gelernt."), 0.8, 0.8, 0.8, true)
        end
    end)
end

local function lootPattern(template)
    if type(template) ~= "string" or template == "" then return nil end
    local pattern, itemFields = template:gsub("%%[%d]*%$?s", "\001")
    if itemFields ~= 1 then return nil end
    pattern = pattern:gsub("%%[%d]*%$?d", "\002")
    pattern = pattern:gsub("([^%w\001\002])", "%%%1")
    return "^" .. pattern:gsub("\001", ".+"):gsub("\002", "%%d+") .. "$"
end

local selfLoot = lootPattern(LOOT_ITEM_SELF)
local selfLootMultiple = lootPattern(LOOT_ITEM_SELF_MULTIPLE)

local function showLootNeed(message)
    if type(message) ~= "string" or (issecretvalue and issecretvalue(message)) then return end
    if not ((selfLoot and message:match(selfLoot)) or (selfLootMultiple and message:match(selfLootMultiple))) then return end
    local link, id = message:match("(|c%x%x%x%x%x%x%x%x|Hitem:(%d+)[^|]*|h.-|h|r)")
    if not link then link, id = message:match("(|Hitem:(%d+)[^|]*|h.-|h)") end
    id = tonumber(id)
    if not id then return end
    local recipe = resolveRecipe(id)
    local source = lootSources[id]
    lootSources[id] = nil
    observeItem(id, recipe, source and source.npc, source and source.name)
    if not recipe then return end
    local wishers = addon.guild.GetRecipeWishers(recipe[2])
    if #wishers > 0 then
        DEFAULT_CHAT_FRAME:AddMessage(T("Gilde · %s gesucht von: %s"):format(link, table.concat(wishers, ", ")), 1, 0.82, 0.32)
        return
    end
    local candidates = addon.guild.GetRecipeNeeds(recipe[1], recipe[2])
    if #candidates > 0 then
        DEFAULT_CHAT_FRAME:AddMessage(T("Berufskompass") .. ": "
            .. (T("%s fehlt laut zuletzt geteiltem Stand bei %s.")):format(link, candidateNames(candidates)), 1, 0.82, 0.32)
    end
end

local wishWindow, wishScroll, wishBody, wishEmpty
local wishRows = {}

function addon.RefreshRecipeWishes()
    if not wishWindow or not wishWindow:IsShown() then return end
    local wanted, own = addon.guild.GetRecipeWishes()
    local rows = {}
    for id in pairs(own) do wanted[id] = wanted[id] or {} end
    for id, names in pairs(wanted) do
        local name = C_Spell.GetSpellName(id)
        if not name then
            for _, recipes in pairs(addon.recipes) do
                if recipes[id] and recipes[id].n then
                    name = recipes[id].n
                    break
                end
            end
        end
        rows[#rows + 1] = { id = id, name = name or T("Rezept #%d"):format(id), names = names, own = own[id] }
    end
    table.sort(rows, function(a, b)
        if a.own ~= b.own then return a.own == true end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)

    local height = 0
    for index, entry in ipairs(rows) do
        local row = wishRows[index]
        if not row then
            row = CreateFrame("Frame", nil, wishBody)
            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.label:SetPoint("TOPLEFT", 0, -4)
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(true)
            row.remove = theme.CreateButton(row, "Entfernen", function()
                addon.guild.SetRecipeWanted(row.recipeID, false)
            end)
            row.remove:SetSize(98, 24)
            row.remove:SetPoint("TOPRIGHT")
            wishRows[index] = row
        end
        row.recipeID = entry.id
        local names = table.concat(entry.names, ", ")
        if entry.own then names = T("Du") .. (names ~= "" and ", " .. names or "") end
        row.label:SetWidth(entry.own and 310 or 419)
        row.label:SetText(entry.name .. "\n" .. T("Gesucht von: %s"):format(names))
        row.remove:SetShown(not not entry.own)
        theme.PaintButton(row.remove, false, addon.GetSettings().highContrast)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -height)
        local rowHeight = math.max(30, math.ceil(row.label:GetStringHeight()) + 12)
        row:SetSize(419, rowHeight)
        row:Show()
        height = height + rowHeight
    end
    for index = #rows + 1, #wishRows do wishRows[index]:Hide() end
    wishBody:SetHeight(math.max(1, height))
    wishScroll:UpdateScrollChildRect()
    wishScroll:SetVerticalScroll(math.min(wishScroll:GetVerticalScroll(), wishScroll:GetVerticalScrollRange()))
    wishEmpty:SetShown(#rows == 0)
end

function addon.ShowRecipeWishes()
    if not wishWindow then
        wishWindow = CreateFrame("Frame", "BerufskompassForeverRecipeWishes", UIParent, "BackdropTemplate")
        wishWindow:SetSize(474, 340)
        wishWindow:SetPoint("CENTER")
        wishWindow:SetFrameStrata("FULLSCREEN_DIALOG")
        wishWindow:SetToplevel(true)
        wishWindow:SetClampedToScreen(true)
        wishWindow:SetMovable(true)
        local header = theme.ApplyWindow(wishWindow)
        header:EnableMouse(true)
        header:RegisterForDrag("LeftButton")
        header:SetScript("OnDragStart", function() wishWindow:StartMoving() end)
        header:SetScript("OnDragStop", function() wishWindow:StopMovingOrSizing() end)
        tinsert(UISpecialFrames, wishWindow:GetName())
        local close = CreateFrame("Button", nil, wishWindow, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        theme.AddTitle(header, "Gesuchte Rezepte")
        wishScroll = CreateFrame("ScrollFrame", nil, wishWindow, "UIPanelScrollFrameTemplate")
        wishScroll:SetPoint("TOPLEFT", 16, -58)
        wishScroll:SetPoint("BOTTOMRIGHT", -37, 16)
        wishBody = CreateFrame("Frame", nil, wishScroll)
        wishBody:SetSize(421, 1)
        wishScroll:SetScrollChild(wishBody)
        wishEmpty = wishWindow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        wishEmpty:SetPoint("TOPLEFT", 16, -58)
        addon.BindText(wishEmpty, "SetText", "Noch keine Vormerkungen in deiner Gilde.")
        addon.OnLanguageChanged(addon.RefreshRecipeWishes)
    end
    wishWindow:Show()
    theme.Refresh()
    addon.guild.Refresh()
    addon.RefreshRecipeWishes()
end

local report, results, resultBody, bankStatus
local resultRows = {}
local function createReport()
    addon.OnLanguageChanged(function()
        if report:IsShown() then addon.ShowRecipeStock() end
    end)
    report = CreateFrame("Frame", "BerufskompassForeverRecipeStock", UIParent, "BackdropTemplate")
    report:SetSize(470, 310)
    report:SetPoint("CENTER")
    report:SetFrameStrata("FULLSCREEN_DIALOG")
    report:SetToplevel(true)
    report:SetClampedToScreen(true)
    report:SetMovable(true)
    report:EnableMouse(true)
    report:RegisterForDrag("LeftButton")
    report:SetScript("OnDragStart", report.StartMoving)
    report:SetScript("OnDragStop", report.StopMovingOrSizing)
    local header = theme.ApplyWindow(report)
    tinsert(UISpecialFrames, report:GetName())
    local close = CreateFrame("Button", nil, report, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    theme.AddTitle(header, "Rezeptvorlagen in Taschen und Bank")
    bankStatus = report:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bankStatus:SetPoint("TOPLEFT", 16, -48)
    bankStatus:SetPoint("RIGHT", report, "RIGHT", -16, 0)
    bankStatus:SetJustifyH("LEFT")
    results = CreateFrame("ScrollFrame", nil, report, "UIPanelScrollFrameTemplate")
    results:SetPoint("TOPLEFT", 16, -85)
    results:SetPoint("BOTTOMRIGHT", -37, 48)
    resultBody = CreateFrame("Frame", nil, results)
    resultBody:SetSize(417, 1)
    results:SetScrollChild(resultBody)
    local refresh = theme.CreateButton(report, "Erneut prüfen", addon.ShowRecipeStock)
    refresh:SetSize(145, 25)
    refresh:SetPoint("BOTTOMRIGHT", -14, 12)
    report:HookScript("OnShow", function()
        theme.PaintButton(refresh, false, addon.GetSettings().highContrast)
    end)
end

local function showRows(rows)
    if #rows == 0 then rows[1] = { line = T("Keine Rezeptvorlagen gefunden.") } end
    local height = 0
    for index, entry in ipairs(rows) do
        local row = resultRows[index]
        if not row then
            row = CreateFrame("Button", nil, resultBody)
            row:SetWidth(417)
            row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            row.text:SetPoint("TOPLEFT")
            row.text:SetWidth(411)
            row.text:SetJustifyH("LEFT")
            row.text:SetJustifyV("TOP")
            row.text:SetWordWrap(true)
            row:SetScript("OnEnter", function(self)
                if not self.itemLink then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(self.itemLink)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function(self)
                if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            end)
            resultRows[index] = row
        end
        row.itemLink = entry.itemLink
        row.text:SetText(entry.line)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -height)
        local rowHeight = math.max(17, row.text:GetStringHeight()) + 9
        row:SetHeight(rowHeight)
        height = height + rowHeight
        row:Show()
    end
    for index = #rows + 1, #resultRows do resultRows[index]:Hide() end
    resultBody:SetHeight(math.max(1, height))
    results:UpdateScrollChildRect()
    results:SetVerticalScroll(0)
end

function addon.ShowRecipeStock()
    if not report then createReport() end
    if bankOpen then scanBank() end
    local bags = {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do bags[#bags + 1] = bag end
    local carried = scanContainers(bags)
    local bank = addon.GetSettings().recipeBank
    local stored = bank and bank.items or {}
    local all = {}
    for id in pairs(carried) do all[id] = true end
    for id in pairs(stored) do all[id] = true end
    local bankLabel = bank and (T("Bank zuletzt erfasst am %s")):format(dateLabel(bank.updated))
        or T("Bank noch nicht erfasst. Öffne deine Bank für den ersten Abgleich.")
    bankStatus:SetText(T("Taschen aktuell") .. " · " .. bankLabel)
    local rows = {}
    local members = addon.guild.GetMembers()
    for id in pairs(all) do
        local recipe = resolveRecipe(id)
        observeItem(id, recipe)
        local name, link = C_Item.GetItemInfo(id)
        name = name or (recipe and C_Spell.GetSpellName(recipe[2])) or T("Gegenstand #%d"):format(id)
        local candidates, checked = {}, 0
        local status = T("Vorlage erkannt. Zuordnung zum Rezept fehlt.")
        if recipe then
            candidates, checked = addon.guild.GetRecipeNeeds(recipe[1], recipe[2], members)
            status = checked > 0 and T("Unter den geprüften Mitgliedern ist kein Bedarf bekannt.")
                or T("Kein geteilter Rezeptstand eines anderen Gildenmitglieds für diesen Beruf.")
        end
        if #candidates > 0 then
            local names = {}
            for _, candidate in ipairs(candidates) do
                names[#names + 1] = ("%s (%s)"):format(candidate.name, dateLabel(candidate.updated))
            end
            status = (T("Fehlt laut geteiltem Stand bei %s.")):format(table.concat(names, ", "))
        end
        rows[#rows + 1] = { name = name, itemLink = link or ("item:%d"):format(id), line = ("%s · %s\n%s"):format(link or name,
            (T("Taschen: %d · Bank: %s")):format(carried[id] or 0, bank and tostring(stored[id] or 0) or "?"), status),
            needs = #candidates > 0 }
    end
    table.sort(rows, function(a, b)
        if a.needs ~= b.needs then return a.needs end
        if a.name == b.name then return a.line < b.line end
        return a.name < b.name
    end)
    report:Show()
    showRows(rows)
    report:Raise()
end

local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_LOOT")
events:RegisterEvent("LOOT_READY")
events:RegisterEvent("LOOT_OPENED")
events:RegisterEvent("LOOT_CLOSED")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("BANKFRAME_OPENED")
events:RegisterEvent("BANKFRAME_CLOSED")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("MERCHANT_SHOW")
events:RegisterEvent("MERCHANT_UPDATE")
events:SetScript("OnEvent", function(_, event, message, success)
    if event == "CHAT_MSG_LOOT" then
        showLootNeed(message)
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        captureLootSources()
    elseif event == "LOOT_CLOSED" then
        lootClosed = true
        local closed = lootSources
        C_Timer.After(0, function()
            if lootSources == closed then lootSources = {} end
        end)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        local id = message
        if (issecretvalue and issecretvalue(id)) or not pendingItemData[id] then return end
        pendingItemData[id] = nil
        local recipe = success and resolveRecipe(id)
        if recipe then observeItem(id, recipe) end
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
        scanMerchantRecipes()
    elseif event == "BANKFRAME_OPENED" then
        bankOpen = true
        queueBankScan()
    elseif event == "BANKFRAME_CLOSED" then
        bankOpen = false
    else
        queueBankScan()
    end
end)
