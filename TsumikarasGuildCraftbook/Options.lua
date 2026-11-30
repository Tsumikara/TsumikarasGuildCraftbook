local _, addon = ...
local T = addon.Translate
local command = "BERUFSKOMPASSFOREVER_TOGGLE"
BINDING_HEADER_BERUFSKOMPASSFOREVER = T("Berufskompass")
BINDING_NAME_BERUFSKOMPASSFOREVER_TOGGLE = T("Berufskompass öffnen oder schließen")

local options = CreateFrame("Frame")
local title = options:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
addon.BindText(title, "SetText", "Berufskompass")
local current = options:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
current:SetPoint("TOPLEFT", 16, -86)
local feedback = options:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
feedback:SetPoint("TOPLEFT", 16, -157)
feedback:SetPoint("RIGHT", options, "RIGHT", -18, 0)
feedback:SetJustifyH("LEFT")

local function refreshBinding()
    local names = {}
    for _, key in ipairs({ GetBindingKey(command) }) do
        names[#names + 1] = GetBindingText(key, "KEY_", true)
    end
    current:SetText(T("Fenster öffnen oder schließen: ") .. (#names > 0 and table.concat(names, ", ") or T("Keine Taste belegt")))
end

local function stopCapture()
    options:EnableKeyboard(false)
    options:SetScript("OnKeyDown", nil)
end

local assign = CreateFrame("Button", nil, options, "UIPanelButtonTemplate")
assign:SetPoint("TOPLEFT", 16, -114)
assign:SetSize(155, 26)
addon.BindText(assign, "SetText", "Taste festlegen")
assign:SetScript("OnClick", function()
    if InCombatLockdown() then
        feedback:SetText(T("Tasten lassen sich außerhalb des Kampfes ändern."))
        return
    end
    feedback:SetText(T("Drücke eine Taste oder Tastenkombination. Esc bricht ab."))
    options:SetPropagateKeyboardInput(false)
    options:EnableKeyboard(true)
    options:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then
            stopCapture()
            feedback:SetText(T("Tastenzuweisung abgebrochen."))
            return
        end
        if key:match("^[LR]SHIFT$") or key:match("^[LR]CTRL$") or key:match("^[LR]ALT$") then return end
        stopCapture()
        if InCombatLockdown() then
            feedback:SetText(T("Tasten lassen sich außerhalb des Kampfes ändern."))
            return
        end
        local binding = (IsAltKeyDown() and "ALT-" or "")
            .. (IsControlKeyDown() and "CTRL-" or "")
            .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
        local action = GetBindingAction(binding)
        if action and action ~= "" and action ~= command then
            feedback:SetText(T("Diese Taste ist bereits belegt. Die vorhandene Belegung wurde beibehalten."))
            return
        end
        local oldKeys = { GetBindingKey(command) }
        if not SetBinding(binding, command) then
            feedback:SetText(T("WoW konnte diese Taste nicht zuweisen."))
            return
        end
        for _, oldKey in ipairs(oldKeys) do
            if oldKey ~= binding then SetBinding(oldKey) end
        end
        SaveBindings(GetCurrentBindingSet())
        feedback:SetText(T("Taste gespeichert."))
        refreshBinding()
    end)
end)

local clear = CreateFrame("Button", nil, options, "UIPanelButtonTemplate")
clear:SetPoint("LEFT", assign, "RIGHT", 8, 0)
clear:SetSize(155, 26)
addon.BindText(clear, "SetText", "Taste entfernen")
clear:SetScript("OnClick", function()
    stopCapture()
    if InCombatLockdown() then
        feedback:SetText(T("Tasten lassen sich außerhalb des Kampfes ändern."))
        return
    end
    for _, key in ipairs({ GetBindingKey(command) }) do SetBinding(key) end
    SaveBindings(GetCurrentBindingSet())
    feedback:SetText(T("Tastenbelegung entfernt."))
    refreshBinding()
end)

local function checkbox(text, y, onClick)
    local control = CreateFrame("CheckButton", nil, options, "UICheckButtonTemplate")
    control:SetPoint("TOPLEFT", 16, y)
    control:SetScript("OnClick", onClick)
    local caption = options:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    caption:SetPoint("LEFT", control, "RIGHT", 3, 0)
    addon.BindText(caption, "SetText", text)
    return control
end

local share = checkbox("Handwerksfertigkeiten mit Gilden teilen (kontoweit)", -202, function(self)
    local enabled = addon.guild.SetSharing(self:GetChecked())
    self:SetChecked(enabled)
    feedback:SetText(enabled and T("Lade deine Berufe im Berufskompass, um die Fertigkeitsstufen zu teilen.")
        or T("Die Freigabe ist für das Spielkonto aus."))
end)
share:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(T("Jeder Charakter teilt nur mit seiner eigenen Gilde."), 1, 1, 1, 1, true)
    GameTooltip:AddLine(T("Teilt beobachtete Rezeptquellen mit deiner Gilde."), 1, 1, 1, true)
    GameTooltip:Show()
end)
share:SetScript("OnLeave", function(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)
local contrast = checkbox("Hohen Kontrast aktivieren", -240, function(self)
    addon.GetSettings().highContrast = not not self:GetChecked()
    addon.ApplyAccessibility()
end)
local speech = checkbox("Vorlesen in Berufskompass aktivieren (Text-zu-Sprache)", -278, function(self)
    addon.GetSettings().readAloud = not not self:GetChecked()
    addon.ApplyAccessibility()
end)
local voiceMenu = CreateFrame("DropdownButton", nil, options, "WowStyle1DropdownTemplate")
voiceMenu:SetPoint("TOPLEFT", 16, -326)
voiceMenu:SetWidth(295)
addon.BindText(voiceMenu, "SetDefaultText", "WoW-Standardstimme")
voiceMenu:SetupMenu(function(_, root)
    local settings = addon.GetSettings()
    root:CreateRadio(T("WoW-Standardstimme"), function() return settings.voiceID == nil end,
        function() settings.voiceID = nil end)
    local voices = C_VoiceChat and C_VoiceChat.GetTtsVoices and C_VoiceChat.GetTtsVoices()
    for _, voice in ipairs(voices or {}) do
        root:CreateRadio(voice.name, function(id) return settings.voiceID == id end,
            function(id) settings.voiceID = id end, voice.voiceID)
    end
end)

local sizeLabel = options:CreateFontString(nil, "ARTWORK", "GameFontNormal")
sizeLabel:SetPoint("TOPLEFT", 16, -377)
addon.BindText(sizeLabel, "SetText", "Fenstergröße in Prozent (50–150)")

local sizeInput = CreateFrame("EditBox", nil, options, "InputBoxTemplate")
sizeInput:SetPoint("TOPLEFT", 21, -402)
sizeInput:SetSize(72, 26)
sizeInput:SetAutoFocus(false)
sizeInput:SetNumeric(true)
sizeInput:SetMaxLetters(3)

local function applyWindowSize()
    local value = tonumber(sizeInput:GetText())
    local percent = value and addon.SetWindowPercent(value) or addon.GetWindowPercent()
    sizeInput:SetNumber(percent)
    sizeInput:ClearFocus()
end
sizeInput:SetScript("OnEnterPressed", applyWindowSize)
sizeInput:SetScript("OnEscapePressed", function(self)
    self:SetNumber(addon.GetWindowPercent())
    self:ClearFocus()
end)

local applySize = CreateFrame("Button", nil, options, "UIPanelButtonTemplate")
applySize:SetPoint("LEFT", sizeInput, "RIGHT", 9, 0)
applySize:SetSize(104, 26)
addon.BindText(applySize, "SetText", "Übernehmen")
applySize:SetScript("OnClick", applyWindowSize)

local tutorial = CreateFrame("Button", nil, options, "UIPanelButtonTemplate")
tutorial:SetPoint("TOPLEFT", 16, -45)
tutorial:SetSize(156, 26)
addon.BindText(tutorial, "SetText", "Einführung starten")
tutorial:SetScript("OnClick", function()
    if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    addon.StartTutorial()
end)

local languageMenu = CreateFrame("DropdownButton", nil, options, "WowStyle1DropdownTemplate")
languageMenu:SetPoint("LEFT", tutorial, "RIGHT", 10, 0)
languageMenu:SetWidth(195)
addon.ConfigureLanguageMenu(languageMenu)

local sizeHint = options:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
sizeHint:SetPoint("TOPLEFT", 16, -441)
sizeHint:SetWidth(460)
sizeHint:SetJustifyH("LEFT")
addon.BindText(sizeHint, "SetText", "Im WoW-Bearbeitungsmodus kannst du die untere rechte Ecke des geöffneten Fensters ziehen.")

local cooldownSound = checkbox("Ton bei abgelaufenem Handwerks-Cooldown", -476, function(self)
    addon.GetSettings().craftCooldownSound = not not self:GetChecked()
end)
local previewCooldownSound = CreateFrame("Button", nil, options, "UIPanelButtonTemplate")
previewCooldownSound:SetPoint("TOPLEFT", 16, -509)
previewCooldownSound:SetSize(140, 26)
addon.BindText(previewCooldownSound, "SetText", "Ton anhören")
previewCooldownSound:SetScript("OnClick", addon.cooldowns.PlayReadySound)

options:SetScript("OnShow", function()
    feedback:SetText("")
    refreshBinding()
    local settings = addon.GetSettings()
    share:SetEnabled(addon.guild.CanShare())
    share:SetChecked(addon.guild.IsSharingEnabled())
    contrast:SetChecked(settings.highContrast)
    speech:SetChecked(settings.readAloud)
    cooldownSound:SetChecked(settings.craftCooldownSound ~= false)
    voiceMenu:GenerateMenu()
    sizeInput:SetNumber(addon.GetWindowPercent())
    languageMenu:GenerateMenu()
end)
options:SetScript("OnHide", stopCapture)
addon.OnLanguageChanged(function()
    BINDING_HEADER_BERUFSKOMPASSFOREVER = T("Berufskompass")
    BINDING_NAME_BERUFSKOMPASSFOREVER_TOGGLE = T("Berufskompass öffnen oder schließen")
    if options:IsShown() then
        feedback:SetText("")
        refreshBinding()
        voiceMenu:GenerateMenu()
    end
end)
local category = Settings.RegisterCanvasLayoutCategory(options, T("Berufskompass"))
Settings.RegisterAddOnCategory(category)
