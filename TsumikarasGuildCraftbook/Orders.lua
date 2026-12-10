local _, addon = ...
local guild, theme, T = addon.guild, addon.theme, addon.Translate
local orders = {}
addon.orders = orders

local DAY = 86400
local scope, character, queue, ticker, announced
local board, refreshBoard
local applyReceipts

local function now()
    return GetServerTime and GetServerTime() or time()
end

local function data()
    local id, own = guild.OrderContext()
    if scope ~= id or character ~= own then
        if ticker then ticker:Cancel() end
        scope, character, queue, ticker, announced = id, own, {}, nil, false
    end
    if not id or not own then return end
    local settings = addon.GetSettings()
    if settings.orderGuild ~= id or settings.orderCharacter ~= own then
        settings.orderGuild, settings.orderCharacter = id, own
        settings.craftingOrders = { own = {}, remote = {}, sequence = 0 }
    end
    local state = settings.craftingOrders
    state.claims = state.claims or {}
    state.shipments = state.shipments or {}
    return state
end

local function redraw()
    if board and board:IsShown() then refreshBoard() end
end

local function enqueue(key, item)
    if not data() then return end
    queue[key] = item
    if ticker then return end
    local activeQueue = queue
    ticker = C_Timer.NewTicker(0.35, function()
        if not data() or queue ~= activeQueue then return end
        local id, current = next(queue)
        if not id then
            ticker:Cancel()
            ticker = nil
            return
        end
        queue[id] = nil
        if type(current) == "string" then
            guild.SendOrder(current)
        else
            guild.SendOrder(("S:%s:%d:%d:%d:%d:%d:%d:%s:%d:%d"):format(current.id, current.revision,
                current.recipe, current.profession, current.amount, current.gold, current.materials and 1 or 0,
                current.crafter or "", current.done and 1 or 0, current.output or 0))
        end
    end)
end

local function publish(order)
    enqueue(order.id, order)
end

local function claimKey(order)
    return order.owner .. ":" .. order.id
end

local function currentOrder(state, owner, id)
    local list = owner == character and state.own or state.remote[owner]
    return list and list[id]
end

local function currentClaim(state, order)
    local claim = state.claims[claimKey(order)]
    if claim and claim.revision == order.revision and not order.done then return claim end
end

local function assignee(order)
    local state = data()
    local claim = state and currentClaim(state, order)
    return order.crafter or claim and claim.crafter, order.assignedAt or claim and claim.stamp
end

local function quantitySent(order)
    local state = data()
    local shipment = state and state.shipments[claimKey(order)]
    if shipment and shipment.revision == order.revision and shipment.crafter == assignee(order) then
        return shipment.count
    end
    return 0
end

local function claimMessage(order, claim)
    return ("K:%s:%d:%d:%s"):format(claimKey(order), order.revision, claim.stamp, claim.crafter)
end

local function rememberClaim(state, order, crafter, stamp)
    local previous = currentClaim(state, order)
    if previous and (previous.stamp < stamp
        or (previous.stamp == stamp and previous.crafter <= crafter)) then return end
    local claim = { owner = order.owner, id = order.id, revision = order.revision, crafter = crafter, stamp = stamp }
    state.claims[claimKey(order)] = claim
    if order.owner == character and applyReceipts then applyReceipts(state, crafter) end
    redraw()
    return claim
end

local function recipeName(recipe, profession)
    local catalog = addon.recipes[profession]
    return C_Spell.GetSpellName(recipe) or (catalog and catalog[recipe] and catalog[recipe].n)
        or T("Rezept #%d"):format(recipe)
end

local function memberName(key, own)
    if key == own then return T("Du") end
    return guild.GetOrderMember(key) or T("Gildenmitglied")
end

local function caption(parent, text, x, y)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y)
    label:SetJustifyH("LEFT")
    if text then addon.BindText(label, "SetText", text) end
    return label
end

local function window(name, title, width, height)
    local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    local header = theme.ApplyWindow(frame)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    theme.AddTitle(header, title)
    tinsert(UISpecialFrames, name)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    frame:Hide()
    return frame
end

local function makeButton(parent, text, width, x, y, action)
    local control = theme.CreateButton(parent, text, action)
    control:SetSize(width, 25)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function paint(...)
    for index = 1, select("#", ...) do
        local control = select(index, ...)
        theme.PaintButton(control, false, addon.GetSettings().highContrast)
    end
end

local function numberField(parent, x, y, width, maxLetters)
    local field = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    field:SetPoint("TOPLEFT", x, y)
    field:SetSize(width, 24)
    field:SetNumeric(true)
    field:SetMaxLetters(maxLetters)
    field:SetAutoFocus(false)
    field:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    field:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return field
end

local form, formRecipe, formAmount, formGold, formMaterials, formFeedback, sendRequest
function orders.Compose(recipe, profession, output)
    if not guild.OrderContext() then return end
    if not form then
        form = window("TsumikarasGuildCraftbookOrderForm", "Herstellungsanfrage erstellen", 425, 252)
        formRecipe = caption(form, nil, 18, -56)
        formRecipe:SetWidth(384)
        caption(form, "Anzahl gewünschter Gegenstände", 18, -98)
        caption(form, "Gold insgesamt", 18, -130)
        formAmount = numberField(form, 278, -92, 110, 4)
        formGold = numberField(form, 278, -124, 110, 6)
        formMaterials = CreateFrame("CheckButton", nil, form, "UICheckButtonTemplate")
        formMaterials:SetPoint("TOPLEFT", 13, -150)
        caption(form, "Ich kann die Materialien liefern", 44, -160)
        formFeedback = caption(form, nil, 18, -191)
        formFeedback:SetWidth(389)
        sendRequest = makeButton(form, "Anfrage teilen", 170, 234, -215, function()
            local ok, reason = orders.Create(form.recipe, form.profession, formAmount:GetNumber(),
                formGold:GetNumber(), not not formMaterials:GetChecked(), form.output)
            if not ok then
                formFeedback:SetText(reason)
                return
            end
            form:Hide()
            orders.Show(true)
        end)
    end
    form.recipe, form.profession, form.output = recipe, profession, output
    formRecipe:SetText(recipeName(recipe, profession))
    formAmount:SetNumber(1)
    formGold:SetNumber(0)
    formMaterials:SetChecked(false)
    formFeedback:SetText("")
    paint(sendRequest)
    form:Show()
    form:Raise()
end

local scroll, body, empty, feedback
local rows = {}
local ownTab, guildTab
local ownOnly = false

local function selectTab(showOwn)
    if ownOnly == showOwn then return end
    ownOnly = showOwn
    feedback:SetText("")
    scroll:SetVerticalScroll(0)
    refreshBoard()
end

local function rowAction(row, action)
    local sent = orders.Act(row.order, action)
    if sent then feedback:SetText(T("Änderung gesendet. Warte auf die Aktualisierung.")) end
end

function orders.Show(showOwn)
    if not board then
        board = window("TsumikarasGuildCraftbookOrders", "Herstellungsanfragen", 582, 428)
        ownTab = makeButton(board, "Eigene Anfragen", 172, 18, -51, function() selectTab(true) end)
        guildTab = makeButton(board, "Gildenanfragen", 172, 198, -51, function() selectTab(false) end)
        local hint = caption(board, "Eine Anfrage erstellst du direkt beim Rezept.", 18, -84)
        hint:SetWidth(542)
        feedback = caption(board, nil, 18, -104)
        feedback:SetWidth(542)
        scroll = CreateFrame("ScrollFrame", nil, board, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 18, -126)
        scroll:SetPoint("BOTTOMRIGHT", -34, 15)
        body = CreateFrame("Frame", nil, scroll)
        body:SetSize(526, 1)
        scroll:SetScrollChild(body)
        empty = caption(board, nil, 18, -135)
        addon.OnLanguageChanged(redraw)
    end
    feedback:SetText("")
    if showOwn == true then selectTab(true) end
    board:Show()
    board:Raise()
    guild.Refresh()
    orders.Sync()
    refreshBoard()
end

refreshBoard = function()
    local list, own = orders.List(ownOnly)
    local highContrast = addon.GetSettings().highContrast
    theme.PaintButton(ownTab, ownOnly, highContrast)
    theme.PaintButton(guildTab, not ownOnly, highContrast)
    for index, order in ipairs(list) do
        local row = rows[index]
        if not row then
            row = CreateFrame("Frame", nil, body)
            row:SetSize(526, 82)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * 86)
            row.line = caption(row, nil, 0, -3)
            row.line:SetWidth(526)
            row.line:SetMaxLines(1)
            row.desc = caption(row, nil, 0, -23)
            row.desc:SetWidth(526)
            row.claim = makeButton(row, "Übernehme ich", 150, 0, -48, function() rowAction(row, "claim") end)
            row.release = makeButton(row, "Freigeben", 136, 0, -48, function() rowAction(row, "release") end)
            row.done = makeButton(row, "Erledigt", 109, 145, -48, function() rowAction(row, "done") end)
            row.recipe = makeButton(row, "Zum Rezept", 146, 263, -48, function()
                if addon.OpenOrderRecipe(row.order) then
                    board:Hide()
                else
                    feedback:SetText(T("Das Rezept ist in deiner Herstellliste gerade nicht verfügbar."))
                end
            end)
            rows[index] = row
        end
        row.order = order
        local gold = order.gold > 0 and T("%d Gold insgesamt"):format(order.gold)
        local offer = order.materials and (gold and T("Materialien oder %s"):format(gold) or T("Materialien")) or gold
        local crafter = assignee(order)
        local sent = quantitySent(order)
        local status = order.done and T("Erledigt") or crafter
            and T("Übernommen von %s"):format(memberName(crafter, own)) or T("Offen")
        if not order.done and sent >= order.amount then
            status = T("Verschickt")
        elseif not order.done and sent > 0 then
            status = T("%d/%d verschickt"):format(sent, order.amount)
        end
        if not order.done and order.received and order.received > 0 then
            status = T("%d/%d erhalten"):format(order.received, order.amount)
        end
        row.line:SetText(T("%s sucht %d× %s"):format(memberName(order.owner, own), order.amount,
            recipeName(order.recipe, order.profession)))
        row.desc:SetText(offer .. "  ·  " .. status)
        local mine, crafting = own == order.owner, own == crafter
        local _, ownerOnline = guild.GetOrderMember(order.owner)
        row.claim:SetShown(not mine and not crafter and not order.done)
        row.release:SetShown(not order.done and sent == 0 and not order.received and crafter ~= nil and (mine or crafting))
        row.release:SetEnabled(mine or ownerOnline == true)
        row.done:SetShown(mine and not order.done)
        row.recipe:SetShown(crafting and not order.done)
        paint(row.claim, row.release, row.done, row.recipe)
        row:Show()
    end
    for index = #list + 1, #rows do rows[index]:Hide() end
    body:SetHeight(math.max(1, #list * 86))
    scroll:UpdateScrollChildRect()
    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange()))
    empty:SetText(T(ownOnly and "Du hast keine Herstellungsanfragen erstellt." or "Keine Herstellungsanfragen von Gildenmitgliedern."))
    empty:SetShown(#list == 0)
end

local function update(order, crafter, done)
    local key = claimKey(order)
    data().claims[key] = nil
    queue["claim:" .. key] = nil
    order.crafter, order.done = crafter, done
    order.revision = order.revision + 1
    order.assignedAt = crafter and not done and now() or nil
    publish(order)
    redraw()
end

local function expire(order)
    local crafter, assignedAt = assignee(order)
    if order.done or quantitySent(order) > 0 or order.received or not assignedAt or now() - assignedAt < 3 * DAY then return end
    local _, online, offline = guild.GetOrderMember(crafter)
    if online == false and offline and offline >= 3 * DAY then update(order, nil, false) end
end

local function sendShipment(order, shipment)
    local key = claimKey(order)
    enqueue("mail:" .. key, ("M:%s:%d:%d"):format(key, order.revision, shipment.count))
end

function orders.RosterChanged()
    local state = data()
    if state then
        for _, order in pairs(state.own) do expire(order) end
        if not announced then orders.Sync() end
    end
    redraw()
end

function orders.Sync()
    local state = data()
    if not state then return end
    announced = true
    for _, order in pairs(state.own) do
        expire(order)
        publish(order)
    end
    for key, claim in pairs(state.claims) do
        local order = currentOrder(state, claim.owner, claim.id)
        if order and currentClaim(state, order) == claim and guild.GetOrderMember(claim.crafter) then
            enqueue("claim:" .. key, claimMessage(order, claim))
        else
            state.claims[key] = nil
        end
    end
    for _, shipment in pairs(state.shipments) do
        local order = currentOrder(state, shipment.owner, shipment.id)
        if order and not order.done and shipment.crafter == character
            and shipment.revision == order.revision and assignee(order) == character then
            sendShipment(order, shipment)
        end
    end
end

local function integer(value, min, max)
    return type(value) == "number" and value >= min and value <= max and value == math.floor(value)
end

function orders.Create(recipe, profession, amount, gold, materials, output)
    local state = data()
    if not state or not integer(recipe, 1, 9999999) or not integer(profession, 1, 65535)
        or not integer(amount, 1, 9999) or not integer(gold, 0, 999999) or (gold == 0 and not materials) then
        return false, T("Gib eine Menge und ein Angebot an.")
    end
    local active = 0
    for _, order in pairs(state.own) do
        if not order.done then active = active + 1 end
    end
    if active >= 10 then return false, T("Du kannst bis zu zehn offene oder übernommene Anfragen haben.") end
    state.sequence = state.sequence + 1
    local id = ("%d-%d"):format(now(), state.sequence)
    local order = { id = id, owner = character, revision = 1, recipe = recipe, profession = profession,
        amount = amount, gold = gold, materials = materials, output = integer(output, 1, 9999999) and output or nil }
    state.own[id] = order
    publish(order)
    redraw()
    return true
end

function orders.Act(order, action)
    local state = data()
    if not state or order.done or currentOrder(state, order.owner, order.id) ~= order then return end
    local crafter = assignee(order)
    if order.owner == character then
        if action == "done" then update(order, crafter, true) end
        if action == "release" and crafter and quantitySent(order) == 0 and not order.received then update(order, nil, false) end
        return
    end
    if action == "claim" and not crafter then
        local claim = rememberClaim(state, order, character, now())
        if claim then guild.SendOrder(claimMessage(order, claim)) end
    elseif action == "release" and crafter == character and quantitySent(order) == 0 then
        guild.SendOrder(("R:%s:%d:%s"):format(order.id, order.revision, order.owner))
        return true
    end
end

local function validID(id)
    return id and #id <= 25 and id:match("^%d+%-%d+$")
end

local function product(order)
    if order.output then return order.output end
    local trade = C_TradeSkillUI
    if not trade then return end
    if trade.GetRecipeItemLink then
        local link = trade.GetRecipeItemLink(order.recipe)
        if type(link) == "string" and not (issecretvalue and issecretvalue(link)) then
            local id = tonumber(link:match("item:(%d+)"))
            if id then return id end
        end
    end
    if trade.GetRecipeSchematic then
        local info = trade.GetRecipeSchematic(order.recipe, false)
        return info and info.outputItemID
    end
end

local function matchingOrders(list, crafter, item, stamp)
    local candidates = {}
    for _, order in pairs(list or {}) do
        local who, assignedAt = assignee(order)
        if not order.done and who == crafter and product(order) == item
            and (not stamp or not assignedAt or assignedAt <= stamp) then
            candidates[#candidates + 1] = order
        end
    end
    table.sort(candidates, function(a, b) return a.id < b.id end)
    return candidates
end

local function receiveItems(state, sender, item, count, stamp)
    for _, order in ipairs(matchingOrders(state.own, sender, item, stamp)) do
        local used = math.min(count, order.amount - (order.received or 0))
        order.received = (order.received or 0) + used
        count = count - used
        if order.received >= order.amount then update(order, sender, true) end
        if count == 0 then break end
    end
    return count
end

applyReceipts = function(state, sender)
    for index = #(state.mailReceipts or {}), 1, -1 do
        local receipt = state.mailReceipts[index]
        if now() - receipt.stamp > 30 * DAY then
            table.remove(state.mailReceipts, index)
        elseif receipt.sender == sender then
            receipt.count = receiveItems(state, sender, receipt.item, receipt.count, receipt.stamp)
            if receipt.count == 0 then table.remove(state.mailReceipts, index) end
        end
    end
end

function orders.RecordMail(peer, items, outgoing)
    local state = data()
    peer = guild.OrderCharacter(peer)
    if not state or not peer or peer == character or not guild.GetOrderMember(peer) then return end
    for item, count in pairs(items) do
        if outgoing then
            for _, order in ipairs(matchingOrders(state.remote[peer], character, item)) do
                local used = math.min(count, order.amount - quantitySent(order))
                if used > 0 then
                    local shipment = { owner = peer, id = order.id, revision = order.revision,
                        crafter = character, count = quantitySent(order) + used }
                    state.shipments[claimKey(order)] = shipment
                    sendShipment(order, shipment)
                    count = count - used
                end
                if count == 0 then break end
            end
        else
            local stamp = now()
            local left = receiveItems(state, peer, item, count, stamp)
            if left > 0 then
                for _, order in pairs(state.own) do
                    if not order.done and not assignee(order) and product(order) == item then
                        state.mailReceipts = state.mailReceipts or {}
                        if #state.mailReceipts >= 100 then table.remove(state.mailReceipts, 1) end
                        table.insert(state.mailReceipts, { sender = peer, item = item, count = left, stamp = stamp })
                        break
                    end
                end
            end
        end
    end
    redraw()
end

function orders.Receive(sender, message)
    local state = data()
    if not state or sender == character then return end
    local kind = message:sub(1, 1)
    if kind == "M" then
        local owner, id, revision, count = message:match("^M:([^:]+):([^:]+):(%d+):(%d+)$")
        if not validID(id) or owner == sender then return end
        local order = currentOrder(state, owner, id)
        count = tonumber(count)
        if not order or order.done or order.revision ~= tonumber(revision) or not integer(count, 1, order.amount) then return end
        local crafter = assignee(order)
        if crafter and crafter ~= sender then return end
        local key = claimKey(order)
        local old = state.shipments[key]
        if old and old.crafter == sender and old.revision == order.revision and old.count >= count then return end
        state.shipments[key] = { owner = owner, id = id, revision = order.revision, crafter = sender, count = count }
        redraw()
        return
    end
    if kind == "K" then
        local owner, id, revision, stamp, crafter = message:match("^K:([^:]+):([^:]+):(%d+):(%d+):([^:]+)$")
        stamp = tonumber(stamp)
        if not validID(id) or not integer(stamp, 1, now() + 5)
            or owner == crafter or not guild.GetOrderMember(crafter) then return end
        local order = currentOrder(state, owner, id)
        if not order or order.done or order.crafter or tonumber(revision) ~= order.revision then return end
        local created = tonumber(id:match("^(%d+)"))
        if stamp < created then return end
        rememberClaim(state, order, crafter, stamp)
        return
    end
    if kind == "S" then
        local id, rev, recipe, profession, amount, gold, materials, crafter, done, output =
            message:match("^S:([^:]+):(%d+):(%d+):(%d+):(%d+):(%d+):([01]):([^:]*):([01]):(%d+)$")
        if not id then
            id, rev, recipe, profession, amount, gold, materials, crafter, done =
                message:match("^S:([^:]+):(%d+):(%d+):(%d+):(%d+):(%d+):([01]):([^:]*):([01])$")
        end
        rev, recipe, profession, amount, gold = tonumber(rev), tonumber(recipe), tonumber(profession), tonumber(amount), tonumber(gold)
        if not validID(id) or not integer(rev, 1, 999999) or not integer(recipe, 1, 9999999)
            or not integer(profession, 1, 65535) or not integer(amount, 1, 9999)
            or not integer(gold, 0, 999999) or (gold == 0 and materials ~= "1")
            or #crafter > 80 then return end
        local list = state.remote[sender] or {}
        local previous = list[id]
        if previous and previous.revision >= rev then return end
        state.remote[sender] = list
        list[id] = { id = id, owner = sender, revision = rev, recipe = recipe, profession = profession,
            amount = amount, gold = gold, materials = materials == "1", crafter = crafter ~= "" and crafter or nil, done = done == "1" }
        output = tonumber(output)
        if integer(output, 1, 9999999) then list[id].output = output end
        local key = claimKey(list[id])
        state.claims[key] = nil
        queue["claim:" .. key] = nil
        redraw()
        return
    end
    local id, revision, owner = message:match("^R:([^:]+):(%d+):(.+)$")
    if owner ~= character or not validID(id) then return end
    local order = state.own[id]
    if not order then return end
    expire(order)
    if tonumber(revision) == order.revision and not order.done then
        if assignee(order) == sender and quantitySent(order) == 0 and not order.received then
            update(order, nil, false)
            return
        end
    end
    publish(order)
end

function orders.List(ownOnly)
    local state = data()
    local result = {}
    if not state then return result end
    if ownOnly ~= false then
        for _, order in pairs(state.own) do result[#result + 1] = order end
    end
    if ownOnly ~= true then
        for owner, list in pairs(state.remote) do
            if guild.GetOrderMember(owner) then
                for _, order in pairs(list) do result[#result + 1] = order end
            end
        end
    end
    table.sort(result, function(a, b)
        if not not a.done ~= not not b.done then return not a.done end
        if a.id ~= b.id then return a.id > b.id end
        return a.owner < b.owner
    end)
    return result, character
end
