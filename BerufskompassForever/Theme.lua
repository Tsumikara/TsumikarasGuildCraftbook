local _, addon = ...
local theme = {}
addon.theme = theme
local windows = {}
local backdrop = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }

function theme.ApplyWindow(frame)
    frame:SetBackdrop(backdrop)
    local frameOrnaments = CreateFrame("Frame", nil, frame)
    frameOrnaments:SetAllPoints(frame)
    frameOrnaments:SetFrameLevel(frame:GetFrameLevel() + 8)
    local inset = CreateFrame("Frame", nil, frameOrnaments, "BackdropTemplate")
    inset:SetPoint("TOPLEFT", 4, -4)
    inset:SetPoint("BOTTOMRIGHT", -4, 4)
    inset:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    local ornaments = {}
    for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local x = corner:find("LEFT", 1, true) and 1 or -1
        local y = corner:find("TOP", 1, true) and -1 or 1
        local function ornament(dx, dy, width, height, bright)
            local piece = frameOrnaments:CreateTexture(nil, "ARTWORK")
            piece:SetPoint(corner, x * dx, y * dy)
            piece:SetSize(width, height)
            ornaments[#ornaments + 1] = { texture = piece, bright = bright }
        end
        ornament(1, 1, 24, 2, true)
        ornament(1, 1, 2, 24, true)
        ornament(5, 5, 15, 2, false)
        ornament(5, 5, 2, 15, false)
        ornament(8, 8, 5, 5, true)
    end

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 5, -5)
    header:SetPoint("TOPRIGHT", -5, -5)
    header:SetHeight(39)
    local background = header:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    local rule = header:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("BOTTOMLEFT", 2, 0)
    rule:SetPoint("BOTTOMRIGHT", -2, 0)
    rule:SetHeight(1)
    local function apply(highContrast)
        if highContrast then
            frame:SetBackdropColor(0, 0, 0, 1)
            frame:SetBackdropBorderColor(1, 1, 1, 1)
            inset:SetBackdropBorderColor(1, 1, 1, 1)
            background:SetColorTexture(0, 0, 0, 1)
            rule:SetColorTexture(1, 1, 1, 1)
        else
            frame:SetBackdropColor(0.095, 0.091, 0.069, 1)
            frame:SetBackdropBorderColor(0.83, 0.66, 0.36, 1)
            inset:SetBackdropBorderColor(0.52, 0.41, 0.24, 1)
            background:SetColorTexture(0.18, 0.16, 0.105, 1)
            rule:SetColorTexture(0.64, 0.50, 0.28, 1)
        end
        for _, ornament in ipairs(ornaments) do
            if highContrast then
                ornament.texture:SetColorTexture(1, 1, 1, 1)
            elseif ornament.bright then
                ornament.texture:SetColorTexture(0.94, 0.76, 0.43, 1)
            else
                ornament.texture:SetColorTexture(0.66, 0.50, 0.27, 1)
            end
        end
    end
    windows[#windows + 1] = apply
    apply(addon.GetSettings().highContrast)
    return header
end

function theme.Refresh()
    local highContrast = addon.GetSettings().highContrast
    for _, apply in ipairs(windows) do apply(highContrast) end
end

function theme.AddTitle(header, caption)
    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 30, -8)
    title:SetPoint("TOPRIGHT", -30, -8)
    title:SetJustifyH("CENTER")
    title:SetShadowColor(0.95, 0.72, 0.21, 0.85)
    title:SetShadowOffset(0.65, 0)
    addon.BindText(title, "SetText", caption)
end

function theme.PaintButton(control, selected, highContrast)
    if highContrast then
        control:SetBackdropColor(0.10, 0.10, 0.10, 1)
        if selected then control:SetBackdropBorderColor(1, 0.79, 0.44, 1)
        else control:SetBackdropBorderColor(0.85, 0.85, 0.85, 1) end
    elseif selected then
        control:SetBackdropColor(0.30, 0.23, 0.12, 1)
        control:SetBackdropBorderColor(0.98, 0.77, 0.40, 1)
    else
        control:SetBackdropColor(0.18, 0.16, 0.11, 1)
        control:SetBackdropBorderColor(0.62, 0.48, 0.27, 1)
    end
end

function theme.CreateButton(parent, caption, action)
    local control = CreateFrame("Button", nil, parent, "BackdropTemplate")
    control:SetBackdrop(backdrop)
    theme.PaintButton(control, false, addon.GetSettings().highContrast)
    control:SetNormalFontObject(GameFontHighlight)
    control:SetHighlightFontObject(GameFontNormal)
    control:SetDisabledFontObject(GameFontDisable)
    addon.BindText(control, "SetText", caption)
    control:SetScript("OnClick", action)
    return control
end
