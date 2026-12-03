local _, addon = ...
local ah, T = C_AuctionHouse, addon.Translate
local prices = {}
addon.auctionPrices = prices
local open, scanning, generation = false, false, 0
local scanStatus
local browse, lastReplicateAttempt
local gaps
local scanStarted

local function market(create)
    local region = GetCurrentRegion and GetCurrentRegion() or ""
    local realm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName()
    local faction = UnitFactionGroup("player")
    if not realm or not faction then return end
    local settings = addon.GetAccountSettings()
    if create then settings.auctionPrices = settings.auctionPrices or {} end
    local markets = settings.auctionPrices
    if not markets then return end
    local key = table.concat({region, realm, faction}, ":")
    if create then markets[key] = markets[key] or {} end
    return markets[key]
end

local function usable(value)
    return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value > 0
end

local function add(found, id, price, count)
    if not usable(id) or not usable(price) or not usable(count) then return end
    local unit = price / count
    if not found[id] or unit < found[id] then found[id] = unit end
end

local function changed()
    if addon.OnAuctionPricesChanged then addon.OnAuctionPricesChanged() end
end

local function save(found, stamp)
    if not next(found) then return end
    local records = market(true)
    if not records then return end
    for id, price in pairs(found) do
        if not records[id] or records[id].stamp <= stamp then
            records[id] = { price = price, stamp = stamp }
        end
    end
    changed()
end

function prices.Get(id)
    local records = market()
    return records and records[id]
end

function prices.Money(copper)
    copper = math.ceil(copper)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(copper)
    end
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

function prices.CanScan()
    return open and ah and (ah.SendBrowseQuery
        or (ah.ReplicateItems and ah.GetNumReplicateItems and ah.GetReplicateItemInfo))
end

function prices.IsScanning()
    return scanning or browse ~= nil or gaps ~= nil
end

function prices.ScanStatus()
    return scanStatus
end

local function canSend()
    return not ah.IsThrottledMessageSystemReady or ah.IsThrottledMessageSystemReady()
end

local function searchGaps()
    if not open or not (ah.MakeItemKey and ah.SendSearchQuery and addon.recipes) then return end
    local frequency, ids = {}, {}
    local records = market(true)
    if not records then return end
    records.checked = records.checked or {}
    local checked = records.checked
    for _, recipes in pairs(addon.recipes) do
        for _, recipe in pairs(recipes) do
            for id in pairs(recipe.r or {}) do
                frequency[id] = (frequency[id] or 0) + 1
            end
        end
    end
    for id in pairs(frequency) do
        local known = prices.Get(id)
        if not known or known.stamp < scanStarted then ids[#ids + 1] = id end
    end
    if #ids == 0 then return end
    table.sort(ids, function(a, b)
        local aKnown, bKnown = records[a] ~= nil, records[b] ~= nil
        if aKnown ~= bKnown then return not aKnown end
        local aChecked, bChecked = checked[a] or 0, checked[b] or 0
        if aChecked ~= bChecked then return aChecked < bChecked end
        if frequency[a] == frequency[b] then return a < b end
        return frequency[a] > frequency[b]
    end)
    local request = { index = 1 }
    gaps = request
    local function step()
        if gaps ~= request or not open then return end
        local id = ids[request.index]
        if not id then gaps = nil; changed(); return end
        local known = prices.Get(id)
        if known and known.stamp >= scanStarted then
            request.index = request.index + 1
            step()
            return
        end
        if not canSend() then C_Timer.After(0.15, step); return end
        request.id = id
        local function advance()
            if gaps ~= request or request.id ~= id then return end
            checked[id] = time()
            request.id = nil
            request.index = request.index + 1
            C_Timer.After(0.1, step)
        end
        local function send(loaded, retry)
            if gaps ~= request or request.id ~= id or not open then return end
            if not canSend() then C_Timer.After(0.15, function() send(loaded, retry) end); return end
            local key = ah.MakeItemKey(id)
            if not loaded and ah.GetItemKeyInfo and not ah.GetItemKeyInfo(key) then
                C_Timer.After(0.4, function() send(true, retry) end)
                return
            end
            request.packet = (request.packet or 0) + 1
            local packet = request.packet
            local function resolve(received)
                if gaps ~= request or request.id ~= id or request.packet ~= packet then return end
                request.packet = packet + 1
                if not received and not retry then
                    C_Timer.After(0.7, function() send(true, true) end)
                else
                    advance()
                end
            end
            request.resolve = resolve
            local ok, sent = pcall(ah.SendSearchQuery, key, {}, false)
            if not ok or sent == false then resolve(false); return end
            C_Timer.After(3, function() resolve(false) end)
        end
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        send(false, false)
    end
    C_Timer.After(0.1, step)
    changed()
end

local function finishBrowse(request, complete)
    if browse ~= request then return end
    browse = nil
    searchGaps()
    scanStatus = not complete and not gaps and "Warte auf Angebote" or nil
    changed()
end

local function watchBrowse(request)
    request.response = (request.response or 0) + 1
    local response = request.response
    C_Timer.After(8, function()
        if browse == request and request.response == response then finishBrowse(request, false) end
    end)
end

local function startBrowse()
    if not open or not ah.SendBrowseQuery then
        searchGaps()
        scanStatus = not gaps and "Warte auf Angebote" or nil
        changed()
        return
    end
    local request = {}
    browse = request
    local filters = {}
    local itemClass = Enum and Enum.ItemClass
    if itemClass then
        for _, name in ipairs({ "Tradegoods", "Reagent", "Consumable", "Miscellaneous" }) do
            if itemClass[name] then filters[#filters + 1] = { classID = itemClass[name] } end
        end
    end
    local function send()
        if browse ~= request or not open then return end
        if not canSend() then C_Timer.After(0.15, send); return end
        local ok, sent = pcall(ah.SendBrowseQuery, { searchString = "", sorts = {}, filters = {}, itemClassFilters = filters })
        if (not ok or sent == false) and #filters > 0 then
            filters = {}
            C_Timer.After(0.1, send)
            return
        end
        if not ok or sent == false then finishBrowse(request, false) end
    end
    watchBrowse(request)
    send()
    changed()
end

local function nextBrowsePage(request)
    if not ah.HasFullBrowseResults or not ah.RequestMoreBrowseResults or ah.HasFullBrowseResults() then
        finishBrowse(request, true)
        return
    end
    if request.pageQueued then return end
    request.pageQueued = true
    watchBrowse(request)
    local function send()
        if browse ~= request or not open then return end
        if not canSend() then C_Timer.After(0.15, send); return end
        request.pageQueued = false
        local ok, sent = pcall(ah.RequestMoreBrowseResults)
        if not ok or sent == false then finishBrowse(request, false) end
    end
    C_Timer.After(0.1, send)
end

function prices.Scan()
    if not prices.CanScan() or prices.IsScanning() then return end
    scanStatus = nil
    local stamp = time()
    scanStarted = stamp
    if ah.SendBrowseQuery then
        startBrowse()
        return
    end
    if not (ah.ReplicateItems and ah.GetNumReplicateItems and ah.GetReplicateItemInfo) or not canSend()
        or (lastReplicateAttempt and stamp - lastReplicateAttempt < 900) then
        startBrowse()
        return
    end
    lastReplicateAttempt = stamp
    scanning = true
    generation = generation + 1
    local current = generation
    local ok, started = pcall(ah.ReplicateItems)
    if not ok or started == false then
        scanning = false
        startBrowse()
    else
        C_Timer.After(6, function()
            if generation ~= current or not scanning then return end
            scanning = false
            startBrowse()
        end)
    end
    changed()
end

local function readReplicate()
    if not open or not (ah and ah.GetNumReplicateItems and ah.GetReplicateItemInfo) then return end
    browse, gaps, scanning = nil, nil, true
    generation = generation + 1
    local current, stamp = generation, time()
    local found, index, count = {}, 0, ah.GetNumReplicateItems()
    local function step()
        if not open or generation ~= current then return end
        local last = math.min(index + 399, count - 1)
        for i = index, last do
            local _, _, quantity, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = ah.GetReplicateItemInfo(i)
            add(found, id, buyout, quantity)
        end
        index = last + 1
        if index < count then
            C_Timer.After(0, step)
        else
            scanning = false
            if next(found) then
                local records = market(true)
                if records then records.lastFullScan = stamp end
                save(found, stamp)
                scanStarted = scanStarted or stamp
                searchGaps()
            else
                startBrowse()
            end
        end
    end
    step()
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE",
    "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, key)
    if event == "AUCTION_HOUSE_SHOW" then
        open = true
        scanStatus, scanStarted = nil, nil
        changed()
        local current = generation
        C_Timer.After(0.1, function()
            if open and generation == current then prices.Scan() end
        end)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        open, scanning = false, false
        browse, gaps = nil, nil
        scanStatus = nil
        generation = generation + 1
        changed()
    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
        readReplicate()
    elseif open and ah then
        local found = {}
        local browseEvent, resultID
        if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
            browseEvent = true
            local results = event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" and key
                or ah.GetBrowseResults and ah.GetBrowseResults()
            if type(results) == "table" and not (issecretvalue and issecretvalue(results)) then
                for _, offer in ipairs(results) do
                    if offer.itemKey then add(found, offer.itemKey.itemID, offer.minPrice, 1) end
                end
            end
        elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" and usable(key)
            and ah.GetNumCommoditySearchResults and ah.GetCommoditySearchResultInfo then
            resultID = key
            for i = 1, ah.GetNumCommoditySearchResults(key) do
                local offer = ah.GetCommoditySearchResultInfo(key, i)
                if offer then add(found, key, offer.unitPrice, 1) end
            end
        elseif event == "ITEM_SEARCH_RESULTS_UPDATED" and type(key) == "table"
            and not (issecretvalue and issecretvalue(key)) and usable(key.itemID)
            and ah.GetNumItemSearchResults and ah.GetItemSearchResultInfo then
            resultID = key.itemID
            for i = 1, ah.GetNumItemSearchResults(key) do
                local offer = ah.GetItemSearchResultInfo(key, i)
                if offer then add(found, key.itemID, offer.buyoutAmount, offer.quantity) end
            end
        end
        if next(found) then
            scanStatus = nil
            save(found, time())
        end
        if browse and browseEvent then nextBrowsePage(browse) end
        if gaps and gaps.id and gaps.id == resultID and gaps.resolve then
            local complete = next(found) ~= nil
            if not complete and ah.HasSearchResults then
                local keyForSearch = type(key) == "table" and key or ah.MakeItemKey(resultID)
                local full = type(key) == "table" and ah.HasFullItemSearchResults or ah.HasFullCommoditySearchResults
                if full then complete = ah.HasSearchResults(keyForSearch) and full(key) end
            end
            gaps.resolve(complete)
        end
    end
end)
