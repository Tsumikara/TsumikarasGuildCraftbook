local _, addon = ...
local T = addon.Translate
local guild = {}
addon.guild = guild
local prefix = "BerufskompassF"
local scope, roster, shared = nil, {}, {}
local recipeCache, recipeRequest = {}, nil
local ownWishes, guildWishes, wishTimer = {}, {}, nil
local wishLimit = 25
local lastRecipeRequest, lastRecipeReply = -60, -60
local lastQuery, lastReply, lastRoster = -60, -60, -60
local lastPublish = {}
local waitingForRoster = false
local prefixRegistered = C_ChatInfo.RegisterAddonMessagePrefix(prefix)
local primaryProfessions = {
    [164] = true, [165] = true, [171] = true, [182] = true, [186] = true, [197] = true,
    [202] = true, [333] = true, [393] = true,
}

function addon.GetSettings()
    if type(BerufskompassForeverCharacter) ~= "table" then BerufskompassForeverCharacter = {} end
    return BerufskompassForeverCharacter
end

local function syncScope()
    local ok, id
    if IsInGuild() then ok, id = pcall(C_Club.GetGuildClubId) end
    local character = UnitGUID("player")
    local current = ok and id and character and not (issecretvalue and (issecretvalue(id) or issecretvalue(character)))
        and { guild = tostring(id), character = character } or nil
    if (scope and scope.guild) ~= (current and current.guild)
        or (scope and scope.character) ~= (current and current.character) then
        scope, roster, shared = current, {}, {}
        recipeCache, recipeRequest = {}, nil
        ownWishes, guildWishes, wishTimer = {}, {}, nil
        lastRecipeRequest, lastRecipeReply = -60, -60
        if current then
            local settings = addon.GetSettings()
            if settings.shareGuild and settings.shareGuild ~= current.guild then
                settings.shareGuild, settings.shareCharacter, settings.skills = nil, nil, nil
            end
            if settings.sharedGuildID ~= current.guild then
                settings.sharedGuildID, settings.sharedGuildSkills = current.guild, {}
            end
            settings.sharedGuildSkills = settings.sharedGuildSkills or {}
            shared = settings.sharedGuildSkills
            if settings.recipeGuildID ~= current.guild then
                settings.recipeGuildID, settings.guildRecipes = current.guild, {}
            end
            settings.guildRecipes = settings.guildRecipes or {}
            recipeCache = settings.guildRecipes
            if settings.wishGuildID ~= current.guild or settings.wishCharacter ~= current.character then
                settings.wishGuildID, settings.wishCharacter = current.guild, current.character
                settings.ownWishes, settings.guildWishes = {}, {}
            end
            settings.ownWishes = settings.ownWishes or {}
            settings.guildWishes = settings.guildWishes or {}
            ownWishes, guildWishes = settings.ownWishes, settings.guildWishes
        elseif not IsInGuild() then
            local settings = addon.GetSettings()
            settings.sharedGuildID, settings.sharedGuildSkills = nil, nil
            settings.recipeGuildID, settings.guildRecipes = nil, nil
        end
        waitingForRoster = false
        lastQuery, lastReply, lastRoster = -60, -60, -60
        lastPublish = {}
    end
    return scope
end

local function identity(name)
    if not name or (issecretvalue and issecretvalue(name)) then return nil end
    local character = name:match("^([^-]+)")
    return character and (strlower or string.lower)(character)
end

local function ownIdentity()
    local first, surname = UnitName("player")
    local own = identity(first)
    if own and surname and not (issecretvalue and issecretvalue(surname))
        and surname ~= "" and not first:find(" ", 1, true) then
        return identity(first .. " " .. surname)
    end
    return own
end

local function currentPrimaryProfessions(info)
    local first, second = info.profession1ID, info.profession2ID
    if issecretvalue and (issecretvalue(first) or issecretvalue(second)) then return nil end
    if (first and first ~= 0 and not primaryProfessions[first]) or (second and second ~= 0 and not primaryProfessions[second]) then
        return nil
    end
    if not primaryProfessions[first] and not primaryProfessions[second] and not (first == 0 and second == 0) then
        return nil
    end
    local known = {}
    if primaryProfessions[first] then known[first] = true end
    if primaryProfessions[second] then known[second] = true end
    return known
end

local function send(kind, payload)
    local current = syncScope()
    if not current or not prefixRegistered then return end
    local message = kind .. ";" .. current.guild .. ";" .. (payload or "")
    if #message <= 255 then C_ChatInfo.SendAddonMessage(prefix, message, "GUILD") end
end

function guild.OrderContext()
    local current = syncScope()
    return current and prefixRegistered and current.guild or nil, ownIdentity()
end

guild.OrderCharacter = identity

function guild.GetOrderMember(key)
    if not syncScope() then return end
    local member = roster[key]
    if not member then return end
    local index = member.index
    local offline
    if index and GetGuildRosterLastOnline then
        local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(index)
        if identity(name) == key and not (issecretvalue and issecretvalue(online)) then
            if online then return member.name, true end
            local ok, years, months, days, hours = pcall(GetGuildRosterLastOnline, index)
            if ok and not (issecretvalue and (issecretvalue(years) or issecretvalue(months)
                or issecretvalue(days) or issecretvalue(hours))) and type(days) == "number" then
                offline = ((years or 0) * 365 + (months or 0) * 28 + days) * 86400 + (hours or 0) * 3600
            end
        end
    end
    return member.name, member.online, offline
end

function guild.SendOrder(payload)
    send("O", payload)
end

local findQueue, findScope, findTimer = {}, nil, nil

local function sendWishes()
    local ids = {}
    for id in pairs(ownWishes) do ids[#ids + 1] = id end
    table.sort(ids)
    send("W", table.concat(ids, ","))
end

local function wishesChanged()
    local current = scope
    if not wishTimer then
        wishTimer = C_Timer.NewTimer(0.6, function()
            if syncScope() ~= current then return end
            wishTimer = nil
            sendWishes()
        end)
    end
    if addon.OnRecipeWishesChanged then addon.OnRecipeWishesChanged() end
end

local function validWishID(id)
    return type(id) == "number" and id >= 1 and id <= 9999999 and id == math.floor(id)
end

function guild.IsRecipeWanted(id)
    return syncScope() ~= nil and ownWishes[id] == true
end

function guild.SetRecipeWanted(id, wanted)
    if not syncScope() or not prefixRegistered or not validWishID(id) then return end
    if wanted and not ownWishes[id] then
        local count = 0
        for _ in pairs(ownWishes) do count = count + 1 end
        if count >= wishLimit then return false, wishLimit end
    end
    ownWishes[id] = wanted and true or nil
    wishesChanged()
    return true
end

function guild.GetRecipeWishes()
    if not syncScope() then return {}, {} end
    local wanted = {}
    local own = ownIdentity()
    for key, ids in pairs(guildWishes) do
        if key ~= own and roster[key] then
            for id in pairs(ids) do
                wanted[id] = wanted[id] or {}
                table.insert(wanted[id], roster[key].name)
            end
        end
    end
    for _, names in pairs(wanted) do table.sort(names) end
    return wanted, ownWishes
end

function guild.GetRecipeWishers(id)
    local names = {}
    if not syncScope() then return names end
    local own = ownIdentity()
    for key, ids in pairs(guildWishes) do
        if key ~= own and roster[key] and ids[id] then
            names[#names + 1] = roster[key].name
        end
    end
    table.sort(names)
    return names
end

function guild.ShareRecipeFind(payload)
    if not guild.IsSharing() or not prefixRegistered then return end
    if findScope ~= scope then findQueue, findScope = {}, scope end
    findQueue[#findQueue + 1] = payload
    if findTimer then return end
    findTimer = C_Timer.NewTicker(0.4, function()
        if guild.IsSharing() and findScope == scope and #findQueue > 0 then
            send("F", table.remove(findQueue, 1))
        else
            findTimer:Cancel()
            findQueue, findScope, findTimer = {}, nil, nil
        end
    end)
end

function guild.IsSharingEnabled()
    return addon.GetAccountSettings().shareGuildProfessions == true
end

function guild.IsSharing()
    local current = syncScope()
    if not current then return false end
    local preference = addon.GetAccountSettings().shareGuildProfessions
    if preference ~= nil then return preference == true end
    local settings = addon.GetSettings()
    return settings.shareGuild == current.guild and settings.shareCharacter == current.character
end

local function validSkill(id, rank, cap)
    return id and id > 0 and id <= 65535 and rank and cap and rank >= 0 and rank <= cap and cap > 0 and cap <= 1000
end

local function publish(base, skills)
    if not guild.IsSharing() then return end
    local settings = addon.GetSettings()
    settings.shareGuild, settings.shareCharacter = scope.guild, scope.character
    local parts = { tostring(base) }
    for _, skill in ipairs(skills) do
        if #parts > 14 then break end
        parts[#parts + 1] = ("%d:%d:%d"):format(skill.id, skill.rank, skill.cap)
    end
    send("S", table.concat(parts, ","))
end

local function reconcileProfessions()
    if not guild.IsSharing() then return end
    local indices = { GetProfessions() }
    local learned = {}
    for slot = 1, 7 do
        if indices[slot] then
            local _, _, _, _, _, _, id = GetProfessionInfo(indices[slot])
            if not id then return end
            learned[id] = true
        end
    end
    local removed
    local saved = addon.GetSettings().skills or {}
    for base in pairs(saved) do
        if not learned[base] then
            saved[base], lastPublish[base] = nil, nil
            local snapshots = addon.GetSettings().sharedOwnRecipeLists
            if snapshots then snapshots[base] = nil end
            publish(base, {})
            removed = true
        end
    end
    if removed and addon.OnGuildChanged then addon.OnGuildChanged() end
    return learned
end

function guild.SetSharing(enabled)
    local current = syncScope()
    local settings = addon.GetSettings()
    if enabled and prefixRegistered then
        addon.GetAccountSettings().shareGuildProfessions = true
        if current then
            if settings.shareGuild ~= current.guild then settings.skills = {} end
            settings.shareGuild, settings.shareCharacter = current.guild, current.character
            settings.skills = settings.skills or {}
            local indices = { GetProfessions() }
            for slot = 1, 7 do
                local index = indices[slot]
                if index then
                    local _, _, rank, cap, _, _, base = GetProfessionInfo(index)
                    if validSkill(base, rank, cap) and rank > 0 then
                        local skills = settings.skills[base]
                        if not skills or #skills == 0 then skills = { { id = base, rank = rank, cap = cap } } end
                        settings.skills[base] = skills
                        publish(base, skills)
                    end
                end
            end
        end
        return true
    end
    if current and (guild.IsSharing() or settings.shareGuild == current.guild) then send("X") end
    addon.GetAccountSettings().shareGuildProfessions = false
    settings.shareGuild, settings.shareCharacter, settings.skills = nil, nil, nil
    if addon.OnGuildChanged then addon.OnGuildChanged() end
    return false
end

local function refreshSharedProfessions()
    local current = syncScope()
    if not current then return end
    if guild.IsSharing() then
        reconcileProfessions()
        return
    end
    local settings = addon.GetSettings()
    if settings.shareGuild == current.guild and settings.shareCharacter == current.character then
        send("X")
        settings.shareGuild, settings.shareCharacter, settings.skills = nil, nil, nil
    end
end

function guild.CanShare()
    return prefixRegistered
end

function guild.RecordProfession(profession)
    if not guild.IsSharing() then return end
    local skills = {}
    for _, tier in ipairs(C_TradeSkillUI.GetChildProfessionInfos() or {}) do
        if validSkill(tier.professionID, tier.skillLevel, tier.maxSkillLevel) and tier.skillLevel > 0 then
            skills[#skills + 1] = { id = tier.professionID, rank = tier.skillLevel, cap = tier.maxSkillLevel }
        end
    end
    if #skills == 0 and validSkill(profession.professionID, profession.skillLevel, profession.maxSkillLevel) then
        skills[1] = { id = profession.professionID, rank = profession.skillLevel, cap = profession.maxSkillLevel }
    end
    local settings = addon.GetSettings()
    settings.skills = settings.skills or {}
    settings.skills[profession.professionID] = skills
    local now = GetTime()
    if now - (lastPublish[profession.professionID] or -60) >= 15 then
        lastPublish[profession.professionID] = now
        publish(profession.professionID, skills)
    end
end

local function queryMembers()
    local now = GetTime()
    if now - lastQuery < 15 then return end
    lastQuery = now
    send("Q")
end

function guild.Refresh()
    if not syncScope() then return end
    if not next(roster) then waitingForRoster = true end
    if GetTime() - lastRoster >= 10 then
        lastRoster = GetTime()
        waitingForRoster = true
        C_GuildInfo.GuildRoster()
    end
    if next(roster) then queryMembers() end
end

function guild.RequestRecipes(member)
    local current = syncScope()
    local now = GetTime()
    if not current or not member.online or member.id == ownIdentity() or not roster[member.id]
        or now - lastRecipeRequest < 5 then return end
    lastRecipeRequest = now
    local token = ("%d%d"):format(time(), math.random(100000, 999999))
    recipeRequest = { member = member.id, token = token, expires = now + 60, quietUntil = now + 10, transfers = {} }
    send("R", token .. ":" .. member.id)
    return true
end

function guild.RecordLearnedRecipes(profession, learned)
    local settings = addon.GetSettings()
    settings.sharedOwnRecipeLists = settings.sharedOwnRecipeLists or {}
    local ids = {}
    for id in pairs(learned) do ids[#ids + 1] = id end
    table.sort(ids)
    settings.sharedOwnRecipeLists[profession.professionID] = { ids = ids, updated = time() }
    if syncScope() then
        local removed = false
        for id in pairs(learned) do
            if ownWishes[id] then
                ownWishes[id], removed = nil, true
            end
        end
        if removed then wishesChanged() end
    end
end

local function ownRecipes()
    local settings = addon.GetSettings()
    local recipes = {}
    for base, snapshot in pairs(settings.recipeSnapshots or {}) do
        if settings.skills and settings.skills[base] then
            local ids = {}
            for _, entry in ipairs(snapshot.craftable or {}) do ids[#ids + 1] = entry.id end
            recipes[base] = { ids = ids, updated = snapshot.updated }
        end
    end
    for base, snapshot in pairs(settings.sharedOwnRecipeLists or {}) do
        if settings.skills and settings.skills[base] then recipes[base] = snapshot end
    end
    return recipes
end

local function replyWithRecipes(current, token, requester)
    if not guild.IsSharing() or GetTime() - lastRecipeReply < 6 then return end
    lastRecipeReply = GetTime()
    local learned = reconcileProfessions()
    if not learned then return end
    local packets = {}
    for base, snapshot in pairs(ownRecipes()) do
        local ids = snapshot.ids
        local total = math.max(1, math.ceil(#ids / 20))
        if learned[base] and total <= 64 then
            for part = 1, total do
                local values = table.concat(ids, ",", (part - 1) * 20 + 1, math.min(part * 20, #ids))
                packets[#packets + 1] = ("%s:%d:%d:%d:%d:%s"):format(token, base, part, total, snapshot.updated or 0, values)
            end
        end
    end
    local function sendNext(index)
        if syncScope() ~= current or not guild.IsSharing() or not roster[requester] or not packets[index] then return end
        send("D", packets[index])
        if packets[index + 1] then C_Timer.After(0.35, function() sendNext(index + 1) end) end
    end
    sendNext(1)
end

local function receiveRecipes(key, payload)
    local request = recipeRequest
    if not request or request.member ~= key or GetTime() > request.expires then return end
    local token, base, part, total, updated, values = payload:match("^(%d+):(%d+):(%d+):(%d+):(%d+):([%d,]*)$")
    if token ~= request.token then return end
    base, part, total, updated = tonumber(base), tonumber(part), tonumber(total), tonumber(updated)
    if base < 1 or base > 65535 or part < 1 or part > total or total > 64 then return end
    if not shared[key] or not shared[key][base] then return end
    local transfer = request.transfers[base]
    if not transfer then
        transfer = { total = total, updated = updated, count = 0, parts = {} }
        request.transfers[base] = transfer
    end
    if transfer.total ~= total or transfer.updated ~= updated or transfer.parts[part] then return end
    local ids = {}
    for value in values:gmatch("%d+") do
        local id = tonumber(value)
        if #ids == 20 or id < 1 or id > 99999999 then return end
        ids[#ids + 1] = id
    end
    transfer.parts[part], transfer.count = ids, transfer.count + 1
    request.quietUntil = GetTime() + 4
    if transfer.count ~= total then return end
    local combined, seen = {}, {}
    for _, block in ipairs(transfer.parts) do
        for _, id in ipairs(block) do
            if not seen[id] then
                seen[id] = true
                combined[#combined + 1] = id
            end
        end
    end
    recipeCache[key] = recipeCache[key] or {}
    recipeCache[key][base] = { ids = combined, updated = updated > 0 and math.min(updated, time()) or nil }
    if addon.OnGuildChanged then addon.OnGuildChanged() end
end

local autoRecipes
function guild.StopAutoRecipes()
    if not autoRecipes then return end
    autoRecipes:Cancel()
    autoRecipes = nil
end

function guild.StartAutoRecipes()
    guild.StopAutoRecipes()
    if not syncScope() then return end
    guild.Refresh()
    local requested = {}
    local idleSince = GetTime()
    autoRecipes = C_Timer.NewTicker(2, function()
        local now = GetTime()
        if recipeRequest and now < recipeRequest.expires and now < recipeRequest.quietUntil then
            idleSince = now
            return
        end
        local own = ownIdentity()
        for _, member in ipairs(guild.GetMembers()) do
            if member.online and member.id ~= own and not requested[member.id] then
                if guild.RequestRecipes(member) then
                    requested[member.id], idleSince = true, now
                end
                return
            end
        end
        if now - idleSince >= 15 then guild.StopAutoRecipes() end
    end)
end

function guild.GetMembers()
    local current = syncScope()
    local members = {}
    if not current then
        return members, T("Für den Gildenreiter musst du mit diesem Charakter in einer Gilde sein.")
    end
    local own = ownIdentity()
    for key, member in pairs(roster) do
        local byProfession = shared[key]
        if key == own then
            byProfession = guild.IsSharing() and addon.GetSettings().skills or nil
        end
        local skills, overview, recipes = {}, {}, {}
        local memberRecipes = key == own and ownRecipes() or recipeCache[key]
        local currentProfessions = key ~= own and member.primaryProfessions
        for base, tiers in pairs(byProfession or {}) do
            if not currentProfessions or not primaryProfessions[base] or currentProfessions[base] then
                local representative
                for _, tier in ipairs(tiers) do
                    local title = addon.GetProfessionLabel(tier.id)
                    skills[#skills + 1] = ("%s %d/%d"):format(title or (T("Beruf #%d")):format(tier.id), tier.rank, tier.cap)
                    if tier.id == base or not representative or (representative.id ~= base
                        and (tier.cap > representative.cap or (tier.cap == representative.cap and tier.rank > representative.rank))) then
                        representative = tier
                    end
                end
                if representative then
                    local name = addon.GetProfessionLabel(base)
                    overview[#overview + 1] = ("%s %d/%d"):format(name, representative.rank, representative.cap)
                    if memberRecipes and memberRecipes[base] then recipes[base] = memberRecipes[base] end
                end
            end
        end
        if #skills > 0 then
            table.sort(skills)
            table.sort(overview)
            members[#members + 1] = { id = key, name = member.name, online = member.online, skills = skills, overview = overview, recipes = recipes,
                search = string.lower(member.name .. " " .. table.concat(overview, " ") .. " " .. table.concat(skills, " ")) }
        end
    end
    table.sort(members, function(a, b)
        if a.online ~= b.online then return a.online end
        return a.name < b.name
    end)
    if #members == 0 then
        return members, waitingForRoster and T("Gildenliste wird geladen …") or T("Noch keine Handwerksfertigkeiten aus deiner Gilde geteilt.")
    end
    return members, (T("%d Gildencharaktere mit geteilten Handwerksfertigkeiten")):format(#members)
end

function guild.GetKnownRecipeCrafters(professionID, members)
    local own, known = ownIdentity(), {}
    for _, member in ipairs(members or guild.GetMembers()) do
        local snapshot = member.recipes[professionID]
        if member.id ~= own and snapshot and snapshot.updated then
            for _, recipeID in ipairs(snapshot.ids) do
                local names = known[recipeID]
                if not names then
                    names = {}
                    known[recipeID] = names
                end
                names[#names + 1] = member.name
            end
        end
    end
    return known
end

function guild.GetRecipeNeeds(professionID, recipeID, members)
    local own = ownIdentity()
    local candidates, checked, knownBy = {}, 0, {}
    for _, member in ipairs(members or guild.GetMembers()) do
        local snapshot = member.recipes[professionID]
        if member.id ~= own and snapshot and snapshot.updated then
            checked = checked + 1
            local known = false
            for _, id in ipairs(snapshot.ids) do
                if id == recipeID then
                    known = true
                    break
                end
            end
            if known then
                knownBy[#knownBy + 1] = member.name
            else
                candidates[#candidates + 1] = { name = member.name, updated = snapshot.updated }
            end
        end
    end
    return candidates, checked, knownBy
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("INITIAL_CLUBS_LOADED")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:RegisterEvent("CLUB_MEMBER_UPDATED")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("SKILL_LINES_CHANGED")
events:SetScript("OnEvent", function(_, event, tag, message, channel, sender)
    local current = syncScope()
    if event == "SKILL_LINES_CHANGED" then
        if current then C_Timer.After(0, reconcileProfessions) end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_GUILD_UPDATE" or event == "INITIAL_CLUBS_LOADED" then
        if current then C_Timer.After(0, refreshSharedProfessions) end
        if event == "PLAYER_GUILD_UPDATE" then roster, lastRoster = {}, -60 end
        if current then guild.Refresh() end
        if addon.OnGuildChanged then addon.OnGuildChanged() end
        return
    end
    if event == "GUILD_ROSTER_UPDATE" or event == "CLUB_MEMBER_UPDATED" then
        if event == "CLUB_MEMBER_UPDATED" and (not current or tostring(tag) ~= current.guild) then return end
        if current then
            local fresh = {}
            for index = 1, GetNumGuildMembers() do
                local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(index)
                local key = identity(name)
                if key and not (issecretvalue and issecretvalue(online)) then
                    fresh[key] = { name = name, online = not not online, index = index }
                end
            end
            local clubID = tonumber(current.guild)
            local ok, clubMembers = pcall(C_Club.GetClubMembers, clubID)
            if not ok then clubMembers = nil end
            local complete = clubMembers and #clubMembers > 0
            for _, memberID in ipairs(clubMembers or {}) do
                local readable, info = pcall(C_Club.GetMemberInfo, clubID, memberID)
                if not readable then info = nil end
                local key = info and identity(info.name)
                if key then
                    if not fresh[key] then fresh[key] = { name = info.name, online = false } end
                    fresh[key].primaryProfessions = currentPrimaryProfessions(info)
                else
                    complete = false
                end
            end
            roster = fresh
            if complete then
                for key in pairs(shared) do
                    if not roster[key] then shared[key] = nil end
                end
                for key in pairs(recipeCache) do
                    if not roster[key] then recipeCache[key] = nil end
                end
                for key in pairs(guildWishes) do
                    if not roster[key] then guildWishes[key] = nil end
                end
            end
            if waitingForRoster then
                waitingForRoster = false
                queryMembers()
            end
        end
        if addon.orders then addon.orders.RosterChanged() end
        if addon.OnGuildChanged then addon.OnGuildChanged() end
        return
    end
    if not current or not message or (issecretvalue and
        (issecretvalue(tag) or issecretvalue(message) or issecretvalue(channel) or issecretvalue(sender))) then return end
    if tag ~= prefix or channel ~= "GUILD" then return end
    local key = identity(sender)
    if not key or not roster[key] then return end
    local kind, guildID, payload = message:match("^([QSPXRDFWO]);([^;]+);(.*)$")
    if guildID ~= current.guild then return end
    if kind == "O" then
        if addon.orders then addon.orders.Receive(key, payload) end
        return
    end
    if kind == "W" then
        if key == ownIdentity() or not payload:match("^[%d,]*$") then return end
        if payload:find(",,", 1, true) or payload:sub(1, 1) == "," or payload:sub(-1) == "," then return end
        local ids, count = {}, 0
        for value in payload:gmatch("%d+") do
            local id = tonumber(value)
            count = count + 1
            if count > wishLimit or not validWishID(id) then return end
            ids[id] = true
        end
        guildWishes[key] = next(ids) and ids or nil
        if addon.OnRecipeWishesChanged then addon.OnRecipeWishesChanged() end
        return
    end
    if kind == "F" then
        if addon.ReceiveRecipeFind then addon.ReceiveRecipeFind(payload) end
        return
    end
    if kind == "R" then
        local token, target = payload:match("^(%d+):(.+)$")
        if token and #token <= 20 and key ~= target and target == ownIdentity() then
            replyWithRecipes(current, token, key)
        end
        return
    elseif kind == "D" then
        receiveRecipes(key, payload)
        return
    end
    if kind == "Q" then
        local now = GetTime()
        if now - lastReply < 15 then return end
        lastReply = now
        C_Timer.After(0.2 + math.random(), function()
            if syncScope() ~= current then return end
            sendWishes()
            if addon.orders then addon.orders.Sync() end
            if not guild.IsSharing() then return end
            local learned = reconcileProfessions()
            if not learned then return end
            local ids = {}
            for id in pairs(learned) do ids[#ids + 1] = id end
            table.sort(ids)
            send("P", table.concat(ids, ","))
            for base, skills in pairs(addon.GetSettings().skills or {}) do publish(base, skills) end
        end)
        return
    end
    if kind == "X" then
        shared[key] = nil
        recipeCache[key] = nil
        if recipeRequest and recipeRequest.member == key then recipeRequest = nil end
    elseif kind == "P" then
        if not payload:match("^[%d,]*$") then return end
        local learned = {}
        for id in payload:gmatch("%d+") do learned[tonumber(id)] = true end
        for base in pairs(shared[key] or {}) do
            if not learned[base] then shared[key][base] = nil end
        end
        for base in pairs(recipeCache[key] or {}) do
            if not learned[base] then recipeCache[key][base] = nil end
        end
    elseif kind == "S" then
        local base, encoded = payload:match("^(%d+)(.*)$")
        base = tonumber(base)
        if not base or base < 1 or base > 65535 then return end
        local skills = {}
        for id, rank, cap in encoded:gmatch(",(%d+):(%d+):(%d+)") do
            id, rank, cap = tonumber(id), tonumber(rank), tonumber(cap)
            if validSkill(id, rank, cap) and #skills < 16 then
                skills[#skills + 1] = { id = id, rank = rank, cap = cap }
            end
        end
        shared[key] = shared[key] or {}
        shared[key][base] = #skills > 0 and skills or nil
        if #skills == 0 and recipeCache[key] then recipeCache[key][base] = nil end
    else
        return
    end
    if addon.OnGuildChanged then addon.OnGuildChanged() end
end)
