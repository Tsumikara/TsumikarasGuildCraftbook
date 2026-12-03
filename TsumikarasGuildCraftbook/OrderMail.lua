local _, addon = ...
local orders = addon.orders
local open, outgoing, pending = false, nil, {}

local function readable(value, kind)
    return type(value) == kind and not (issecretvalue and issecretvalue(value))
end

local function add(items, id, count)
    if readable(id, "number") and readable(count, "number") and id > 0 and count > 0 then
        items[id] = (items[id] or 0) + count
    end
end

local function attachments(index, onlySlot)
    local items = {}
    local first, last = onlySlot or 1, onlySlot or (ATTACHMENTS_MAX_RECEIVE or 16)
    for slot = first, last do
        local _, id, _, count, _, _, currency = GetInboxItem(index, slot)
        if not (issecretvalue and issecretvalue(currency)) and not currency then add(items, id, count) end
    end
    return items
end

local function mailHeader(index)
    local _, _, sender, subject, _, _, _, _, _, returned, _, _, gm = GetInboxHeaderInfo(index)
    if issecretvalue and (issecretvalue(returned) or issecretvalue(gm)) then return end
    if not returned and not gm and readable(sender, "string") and readable(subject, "string") then return sender, subject end
end

local function matchingInbox(sender, subject)
    local combined = {}
    for index = 1, GetInboxNumItems() do
        local from, title = mailHeader(index)
        if from == sender and title == subject then
            for id, count in pairs(attachments(index)) do add(combined, id, count) end
        end
    end
    return combined
end

local function reconcile()
    if not open then return end
    for key, request in pairs(pending) do
        local current = matchingInbox(request.sender, request.subject)
        local removed = {}
        for id, expected in pairs(request.expected) do
            local taken = math.min(expected, math.max(0, (request.previous[id] or 0) - (current[id] or 0)))
            if taken > 0 then
                removed[id] = taken
                request.previous[id] = request.previous[id] - taken
                request.expected[id] = expected > taken and expected - taken or nil
            end
        end
        if not next(request.expected) then pending[key] = nil end
        if next(removed) then orders.RecordMail(request.sender, removed, false) end
    end
end

local function trackTake(index, slot)
    if not open or not (GetInboxHeaderInfo and GetInboxItem and GetInboxNumItems) then return end
    local sender, subject = mailHeader(index)
    if not sender then return end
    local items = attachments(index, slot)
    if not next(items) then return end
    reconcile()
    local key = sender .. "\001" .. subject
    local request = pending[key]
    if not request then
        request = { sender = sender, subject = subject, previous = matchingInbox(sender, subject), expected = {} }
        pending[key] = request
    end
    for id, count in pairs(items) do
        request.expected[id] = math.min(request.previous[id] or 0, (request.expected[id] or 0) + count)
    end
    request.serial = (request.serial or 0) + 1
    local serial = request.serial
    C_Timer.After(15, function()
        if pending[key] == request and request.serial == serial then pending[key] = nil end
    end)
end

local hookedSend, hookedTake, hookedAutoLoot
local function setupHooks()
    if not hooksecurefunc then return end
    if not hookedSend and SendMail and GetSendMailItem then
        hooksecurefunc("SendMail", function(recipient)
            if not open or not readable(recipient, "string") then return end
            local items = {}
            for slot = 1, ATTACHMENTS_MAX_SEND or 12 do
                local _, id, _, count = GetSendMailItem(slot)
                add(items, id, count)
            end
            outgoing = next(items) and { recipient = recipient, items = items } or nil
        end)
        hookedSend = true
    end
    if not hookedTake and TakeInboxItem then
        hooksecurefunc("TakeInboxItem", trackTake)
        hookedTake = true
    end
    if not hookedAutoLoot and AutoLootMailItem then
        hooksecurefunc("AutoLootMailItem", function(index) trackTake(index) end)
        hookedAutoLoot = true
    end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "MAIL_INBOX_UPDATE", "MAIL_SUCCESS" }) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then
        open = true
        setupHooks()
    elseif event == "MAIL_SEND_SUCCESS" then
        local shipment = outgoing
        outgoing = nil
        if shipment then orders.RecordMail(shipment.recipient, shipment.items, true) end
    elseif event == "MAIL_FAILED" then
        outgoing, pending = nil, {}
    elseif event == "MAIL_CLOSED" then
        reconcile()
        open, pending = false, {}
    elseif next(pending) then
        C_Timer.After(0, reconcile)
    end
end)
