local _, addon = ...
local T = addon.Translate
local theme = addon.theme
local trade = C_TradeSkillUI
local cooldowns = {}
addon.cooldowns = cooldowns
local timer, scheduledFor
local frame, list
local catalogSpells

local function records()
    local settings = addon.GetSettings()
    settings.craftCooldowns = settings.craftCooldowns or {}
    return settings.craftCooldowns
end

local function clock()
    return GetServerTime and GetServerTime() or time()
end

local function isSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function spellRemaining(id)
    local data = C_Spell.GetSpellCooldown(id)
    if isSecret(data) or not data then return nil end
    local start, duration, onGCD = data.startTime, data.duration, data.isOnGCD
    if isSecret(start) or isSecret(duration) or isSecret(onGCD) then return nil end
    if not start or not duration or duration <= 2 or onGCD then return 0 end
    return math.max(0, start + duration - GetTime())
end

function cooldowns.GetRemaining(id, readTrade)
    local usableCharges
    if readTrade and trade.GetRecipeCooldown then
        local remaining, _, charges, maximum = trade.GetRecipeCooldown(id)
        if not (isSecret(remaining) or isSecret(charges) or isSecret(maximum)) then
            usableCharges = maximum and maximum > 0 and charges or nil
            if usableCharges and usableCharges > 0 then return 0, usableCharges end
            if remaining and remaining > 0 then return remaining, usableCharges end
        end
    end
    return spellRemaining(id), usableCharges
end

function cooldowns.PlayReadySound()
    if PlaySound and PlaySound(6199, "SFX") then return end
    if PlaySoundFile then PlaySoundFile(558132, "SFX") end
end

local function recipeName(id)
    return C_Spell.GetSpellName(id) or ("#%d"):format(id)
end

local function refreshList()
    if not frame or not frame:IsShown() then return end
    local rows, now = {}, clock()
    for id, record in pairs(records()) do
        rows[#rows + 1] = { name = recipeName(id), left = math.max(0, record.endsAt - now), endsAt = record.endsAt }
    end
    table.sort(rows, function(a, b)
        if a.left == b.left then return a.name < b.name end
        return a.left < b.left
    end)
    list:Clear()
    for _, row in ipairs(rows) do
        local status = row.left == 0 and T("Bereit") or (T("Bereit am %s")):format(date("%d.%m.%Y %H:%M", row.endsAt))
        list:AddMessage(row.name .. " · " .. status, row.left == 0 and 0.55 or 1, 0.90, 0.58)
    end
    if #rows == 0 then list:AddMessage(T("Noch kein Handwerks-Cooldown erfasst. Öffne einen gelernten Beruf im Berufskompass.")) end
    list:ScrollToTop()
end

local scheduleNext
local function notifyDue()
    local now, ready = clock(), {}
    for id, record in pairs(records()) do
        if not record.notified and record.endsAt <= now then
            local remaining = spellRemaining(id)
            if remaining and remaining > 0 then
                record.endsAt = now + math.max(1, math.ceil(remaining))
            else
                record.notified = true
                ready[#ready + 1] = recipeName(id)
            end
        end
    end
    if #ready > 0 then
        table.sort(ready)
        DEFAULT_CHAT_FRAME:AddMessage(T("Berufskompass") .. ": "
            .. (T("Handwerks-Cooldown abgelaufen: %s")):format(table.concat(ready, ", ")), 1, 0.82, 0.32)
        if addon.GetSettings().craftCooldownSound ~= false then cooldowns.PlayReadySound() end
        if addon.OnCraftCooldownReady then addon.OnCraftCooldownReady() end
    end
    refreshList()
    scheduleNext()
end

scheduleNext = function()
    local soonest
    for _, record in pairs(records()) do
        if not record.notified and (not soonest or record.endsAt < soonest) then soonest = record.endsAt end
    end
    if soonest == scheduledFor then return end
    if timer then timer:Cancel() end
    timer, scheduledFor = nil, soonest
    if soonest then
        timer = C_Timer.NewTimer(math.max(0, soonest - clock()) + 0.1, function()
            timer, scheduledFor = nil, nil
            notifyDue()
        end)
    end
end

local function observe(id, now, readTrade)
    local remaining = cooldowns.GetRemaining(id, readTrade)
    if not remaining or remaining <= 0 then return end
    local endsAt = now + math.ceil(remaining)
    local saved = records()
    local previous = saved[id]
    if not previous or previous.notified or math.abs(previous.endsAt - endsAt) > 2 then
        saved[id] = { endsAt = endsAt, notified = false }
    end
end

function cooldowns.ObserveRecipes(recipes)
    local now = clock()
    for _, recipe in ipairs(recipes) do observe(recipe.id, now, true) end
    scheduleNext()
    refreshList()
end

function cooldowns.ToggleWindow()
    if frame then
        frame:SetShown(not frame:IsShown())
        return
    end
    frame = CreateFrame("Frame", "BerufskompassForeverCraftCooldowns", UIParent, "BackdropTemplate")
    frame:SetSize(410, 250)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    local header = theme.ApplyWindow(frame)
    tinsert(UISpecialFrames, frame:GetName())
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    theme.AddTitle(header, "Handwerks-Cooldowns")
    list = CreateFrame("ScrollingMessageFrame", nil, frame)
    list:SetPoint("TOPLEFT", 16, -51)
    list:SetPoint("BOTTOMRIGHT", -16, 16)
    list:SetFontObject(GameFontHighlight)
    list:SetJustifyH("LEFT")
    list:SetJustifyV("TOP")
    list:SetInsertMode("TOP")
    list:SetFading(false)
    list:SetMaxLines(300)
    list:EnableMouse(true)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        if delta > 0 then self:ScrollUp() else self:ScrollDown() end
    end)
    frame:SetScript("OnShow", function(self)
        self:Raise()
        refreshList()
    end)
    frame:Raise()
    refreshList()
end

local function isCatalogSpell(id)
    if not catalogSpells then
        catalogSpells = {}
        for _, recipes in pairs(addon.recipes) do
            for recipeID in pairs(recipes) do catalogSpells[recipeID] = true end
        end
    end
    return catalogSpells[id] or records()[id] ~= nil
end

local activeCraft
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("TRADE_SKILL_CRAFT_BEGIN")
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
events:SetScript("OnEvent", function(_, event, first, _, id)
    if event == "PLAYER_ENTERING_WORLD" then
        scheduleNext()
    elseif event == "TRADE_SKILL_CRAFT_BEGIN" then
        activeCraft = first
    elseif id and not isSecret(id) and (id == activeCraft or isCatalogSpell(id)) then
        activeCraft = nil
        C_Timer.After(0.3, function()
            observe(id, clock(), true)
            scheduleNext()
            refreshList()
        end)
    end
end)
