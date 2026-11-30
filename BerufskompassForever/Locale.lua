local _, addon = ...
local names = {
    deDE = "Deutsch", enUS = "English", esES = "Español (España)", esMX = "Español (Latinoamérica)",
    frFR = "Français", itIT = "Italiano", ptBR = "Português (Brasil)", ruRU = "Русский",
    koKR = "한국어", zhCN = "简体中文", zhTW = "繁體中文",
}
local order = { "deDE", "enUS", "esES", "esMX", "frFR", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local displayNames = {
    deDE = "Handwerksbuch",
    enUS = "Craftbook",
    esES = "Libro de artesanía",
    esMX = "Libro de artesanía",
    frFR = "Carnet d'artisanat",
    itIT = "Libro dell'artigianato",
    ptBR = "Livro de Profissões",
    ruRU = "Книга ремёсел",
    koKR = "제작 수첩",
    zhCN = "制作手册",
    zhTW = "製作手冊",
}
local callbacks = {}

function addon.GetAccountSettings()
    if type(BerufskompassForeverAccount) ~= "table" then BerufskompassForeverAccount = {} end
    return BerufskompassForeverAccount
end

function addon.GetLanguageChoice()
    local choice = addon.GetAccountSettings().language
    return names[choice] and choice or "auto"
end

function addon.GetLanguage()
    local choice = addon.GetLanguageChoice()
    if choice ~= "auto" then return choice end
    local locale = GetLocale()
    return names[locale] and locale or "enUS"
end

function addon.Translate(text)
    if text == nil then return nil end
    local locale = addon.GetLanguage()
    local dict = addon.translations[locale]
    local localized = dict and dict[text] or text
    return (localized:gsub("Berufskompass", displayNames[locale] .. " Forever"))
end

function addon.OnLanguageChanged(callback)
    callbacks[#callbacks + 1] = callback
end

function addon.BindText(control, method, text)
    local function update()
        control[method](control, addon.Translate(text))
    end
    addon.OnLanguageChanged(update)
    update()
end

function addon.SetLanguage(choice)
    if choice ~= "auto" and not names[choice] then return end
    local settings = addon.GetAccountSettings()
    if settings.language == choice then return end
    settings.language = choice
    for _, update in ipairs(callbacks) do update() end
end

function addon.ConfigureLanguageMenu(menu)
    local function updateCaption()
        menu:SetDefaultText(addon.Translate("Sprache auswählen"))
    end
    addon.OnLanguageChanged(updateCaption)
    updateCaption()
    menu:SetupMenu(function(_, root)
        local function isSelected(choice) return addon.GetLanguageChoice() == choice end
        local autoLabel = ("%s (%s)"):format(addon.Translate("WoW-Clientsprache verwenden"),
            names[GetLocale()] or names.enUS)
        root:CreateRadio(autoLabel, isSelected, addon.SetLanguage, "auto")
        for _, locale in ipairs(order) do
            root:CreateRadio(names[locale], isSelected, addon.SetLanguage, locale)
        end
    end)
    menu:HookScript("OnShow", function(self) self:GenerateMenu() end)
end
