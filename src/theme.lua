local Util = require("src.util")

local Theme = {}

Theme.BASE_W = 1280
Theme.BASE_H = 720
Theme.fontMissing = false

local function hex(value)
    return {
        tonumber(value:sub(2, 3), 16) / 255,
        tonumber(value:sub(4, 5), 16) / 255,
        tonumber(value:sub(6, 7), 16) / 255,
        1,
    }
end

Theme.dark = false

-- UI palettes. Artwork is never recoloured; only surfaces, text, icons and
-- controls that use Theme.colors switch with the theme.
local LIGHT_COLORS = {
    ink = hex("#111111"),
    inkSoft = hex("#3D3D3D"),
    inkFaint = hex("#737373"),
    cream = hex("#FFFFFF"),
    creamDeep = hex("#F5F5F5"),
    creamDark = hex("#E6E6E6"),
    teal = hex("#111111"),
    tealDark = hex("#000000"),
    tealDeep = hex("#1A1A1A"),
    mint = hex("#EDEDED"),
    sage = hex("#D6D6D6"),
    sageDark = hex("#767676"),
    coral = hex("#555555"),
    coralDark = hex("#1A1A1A"),
    peach = hex("#F2F2F2"),
    gold = hex("#444444"),
    soil = hex("#8A8A8A"),
    soilDark = hex("#4A4A4A"),
    brown = hex("#8A8A8A"),
    brownDark = hex("#333333"),
    white = hex("#FFFFFF"),
    black = hex("#000000"),
}

local DARK_COLORS = {
    ink = hex("#F5F5F5"),
    inkSoft = hex("#BDBDBD"),
    inkFaint = hex("#808080"),
    cream = hex("#0B0B0B"),
    creamDeep = hex("#141414"),
    creamDark = hex("#1F1F1F"),
    teal = hex("#F5F5F5"),
    tealDark = hex("#E0E0E0"),
    tealDeep = hex("#050505"),
    mint = hex("#191919"),
    sage = hex("#242424"),
    sageDark = hex("#8C8C8C"),
    coral = hex("#E5E5E5"),
    coralDark = hex("#FFFFFF"),
    peach = hex("#1C1C1C"),
    gold = hex("#CFCFCF"),
    soil = hex("#555555"),
    soilDark = hex("#262626"),
    brown = hex("#777777"),
    brownDark = hex("#D8D8D8"),
    white = hex("#FFFFFF"),
    black = hex("#000000"),
}

Theme.colors = {}
for key, color in pairs(LIGHT_COLORS) do
    Theme.colors[key] = { color[1], color[2], color[3], color[4] }
end

local function copyPalette(source)
    for key, color in pairs(source) do
        local target = Theme.colors[key]
        if not target then
            target = {}
            Theme.colors[key] = target
        end
        target[1], target[2], target[3], target[4] = color[1], color[2], color[3], color[4]
    end
end

-- Every module keeps a reference to Theme.colors tables, so palettes are
-- copied in place. This makes a theme change apply everywhere immediately.
function Theme.setMode(mode)
    Theme.dark = mode == "dark"
    copyPalette(Theme.dark and DARK_COLORS or LIGHT_COLORS)
    return Theme.dark and "dark" or "light"
end

function Theme.mode()
    return Theme.dark and "dark" or "light"
end

local FONT_PATH = "assets/fonts/NotoSansJP-Regular.ttf"
local FONT_FALLBACK_PATH = "assets/fonts/NotoSansJP.ttf"
local BOLD_FONT_PATH = "assets/fonts/NotoSansJP-Bold.ttf"
local BARGE_FONT_PATH = "assets/fonts/Barge-Black.otf"
local fontCache = {}
local boldFontCache = {}
local customFontCache = {}
local bargeFontCache = {}

Theme.FONT_PATH = FONT_PATH
Theme.BOLD_FONT_PATH = BOLD_FONT_PATH

function Theme.bargeFont(size)
    size = math.floor(size)
    if not bargeFontCache[size] then
        local ok, font = pcall(love.graphics.newFont, BARGE_FONT_PATH, size)
        if not ok or not font then
            font = Theme.font(size)
        end
        font:setFilter("linear", "linear")
        bargeFontCache[size] = font
    end
    return bargeFontCache[size]
end

function Theme.font(size)
    size = math.floor(size)
    if not fontCache[size] then
        local ok, font = pcall(love.graphics.newFont, FONT_PATH, size)
        if not ok or not font then
            ok, font = pcall(love.graphics.newFont, FONT_FALLBACK_PATH, size)
        end
        if not ok or not font then
            Theme.fontMissing = true
            font = love.graphics.newFont(size)
        end
        font:setFilter("linear", "linear")
        fontCache[size] = font
    end
    return fontCache[size]
end

function Theme.boldFont(size)
    size = math.floor(size)
    if not boldFontCache[size] then
        local ok, font = pcall(love.graphics.newFont, BOLD_FONT_PATH, size)
        if not ok or not font then
            font = Theme.font(size)
        else
            font:setFilter("linear", "linear")
        end
        boldFontCache[size] = font
    end
    return boldFontCache[size]
end

function Theme.customFont(path, size)
    if not path then
        return Theme.boldFont(size)
    end
    size = math.floor(size)
    local key = path .. ":" .. tostring(size)
    if not customFontCache[key] then
        local ok, font = pcall(love.graphics.newFont, path, size)
        if not ok or not font then
            font = Theme.boldFont(size)
        else
            font:setFilter("linear", "linear")
            -- Japanese practice fonts may not include every kanji used by the
            -- game. Fall back to Noto Sans JP per missing glyph instead of
            -- showing tofu, without changing the English UI font.
            if path ~= FONT_PATH and path ~= BOLD_FONT_PATH then
                pcall(function()
                    font:setFallbacks(Theme.boldFont(size))
                end)
            end
        end
        customFontCache[key] = font
    end
    return customFontCache[key]
end

function Theme.setFont(size)
    local font = Theme.font(size)
    love.graphics.setFont(font)
    return font
end

function Theme.setColor(color, alpha)
    love.graphics.setColor(color[1], color[2], color[3], alpha or color[4] or 1)
end

function Theme.withAlpha(color, alpha)
    return { color[1], color[2], color[3], alpha }
end

function Theme.mix(colorA, colorB, t)
    return {
        Util.lerp(colorA[1], colorB[1], t),
        Util.lerp(colorA[2], colorB[2], t),
        Util.lerp(colorA[3], colorB[3], t),
        1,
    }
end

function Theme.text(text, x, y, size, color, width, align)
    Theme.setFont(size)
    Theme.setColor(color)
    if width then
        love.graphics.printf(text, x, y, width, align or "left")
    else
        love.graphics.print(text, x, y)
    end
end

function Theme.shadowText(text, x, y, size, color, shadowColor, shadowOffset)
    shadowOffset = shadowOffset or 2
    Theme.text(text, x + shadowOffset, y + shadowOffset, size, shadowColor or Theme.withAlpha(Theme.colors.ink, 0.18))
    Theme.text(text, x, y, size, color)
end

function Theme.measure(text, size)
    return Theme.font(size):getWidth(text)
end

function Theme.textWithFont(text, path, x, y, size, color, width, align)
    love.graphics.setFont(Theme.customFont(path, size))
    Theme.setColor(color)
    if width then
        love.graphics.printf(text, x, y, width, align or "left")
    else
        love.graphics.print(text, x, y)
    end
end

function Theme.measureWithFont(text, path, size)
    return Theme.customFont(path, size):getWidth(text)
end

-- Draws a word with small kana above it. When a width is provided, both the
-- base word and the ruby reading are centered inside that width, which is the
-- layout used by the watering quiz. The reading shrinks if it would overflow.
function Theme.furigana(text, reading, path, x, y, size, color, width, align)
    path = path or Theme.BOLD_FONT_PATH
    size = math.floor(size or 48)
    local rubySize = math.max(10, math.floor(size * 0.28))

    if width then
        while rubySize > 10 and Theme.measureWithFont(reading, path, rubySize) > width do
            rubySize = rubySize - 1
        end
        Theme.textWithFont(reading, path, x, y - rubySize - 3, rubySize, color, width, align or "center")
        Theme.textWithFont(text, path, x, y, size, color, width, align or "center")
    else
        local baseWidth = Theme.measureWithFont(text, path, size)
        local rubyWidth = Theme.measureWithFont(reading, path, rubySize)
        Theme.textWithFont(reading, path, x + (baseWidth - rubyWidth) / 2, y - rubySize - 3, rubySize, color)
        Theme.textWithFont(text, path, x, y, size, color)
    end

    return size + rubySize + 3
end

function Theme.gradientRect(x, y, w, h, topColor, bottomColor, bands)
    bands = bands or 72
    local bandHeight = h / bands
    for i = 0, bands - 1 do
        local t = i / (bands - 1)
        Theme.setColor(Theme.mix(topColor, bottomColor, t))
        love.graphics.rectangle("fill", x, y + i * bandHeight, w, bandHeight + 1)
    end
end

function Theme.panel(x, y, w, h, radius, fill, shadowAlpha, borderColor)
    if shadowAlpha and shadowAlpha > 0 then
        love.graphics.setColor(0, 0, 0, shadowAlpha)
        love.graphics.rectangle("fill", x + 2, y + 5, w, h, radius, radius)
    end
    Theme.setColor(fill)
    love.graphics.rectangle("fill", x, y, w, h, radius, radius)
    if borderColor then
        Theme.setColor(borderColor)
        love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", x + 0.75, y + 0.75, w - 1.5, h - 1.5, radius, radius)
    end
end

function Theme.drawMasteryDots(x, y, filled, total, color, emptyColor)
    total = total or 5
    local radius = 3.2
    local gap = 11
    for i = 1, total do
        if i <= filled then
            Theme.setColor(color or Theme.colors.teal)
        else
            Theme.setColor(emptyColor or Theme.withAlpha(Theme.colors.ink, 0.16))
        end
        love.graphics.circle("fill", x + (i - 1) * gap, y, radius)
    end
end

function Theme.drawProgressBar(x, y, w, h, progress, fillColor, backgroundColor)
    progress = Util.clamp(progress or 0, 0, 1)
    Theme.setColor(backgroundColor or Theme.withAlpha(Theme.colors.tealDark, 0.14))
    love.graphics.rectangle("fill", x, y, w, h, h / 2, h / 2)
    if progress > 0 then
        Theme.setColor(fillColor or Theme.colors.teal)
        love.graphics.rectangle("fill", x, y, math.max(h, w * progress), h, h / 2, h / 2)
    end
end

function Theme.drawScrollbar(x, y, height, offset, ratio, thumbColor)
    Theme.setColor(Theme.withAlpha(Theme.colors.tealDark, 0.10))
    love.graphics.rectangle("fill", x, y, 6, height, 3, 3)
    local thumbHeight = math.max(32, height * ratio)
    local travel = height - thumbHeight
    local thumbY = y
    if ratio < 1 then
        thumbY = y + travel * offset
    end
    Theme.setColor(thumbColor or Theme.withAlpha(Theme.colors.teal, 0.55))
    love.graphics.rectangle("fill", x, thumbY, 6, thumbHeight, 3, 3)
end

function Theme.drawSparkle(x, y, size, color, alpha)
    Theme.setColor(color or Theme.colors.gold, alpha)
    love.graphics.polygon(
        "fill",
        x, y - size,
        x + size * 0.22, y - size * 0.22,
        x + size, y,
        x + size * 0.22, y + size * 0.22,
        x, y + size,
        x - size * 0.22, y + size * 0.22,
        x - size, y,
        x - size * 0.22, y - size * 0.22
    )
end

function Theme.star(x, y, radius, color)
    Theme.setColor(color or Theme.colors.gold)
    local points = {}
    for i = 0, 9 do
        local angle = -math.pi / 2 + i * math.pi / 5
        local r = radius
        if i % 2 == 1 then
            r = radius * 0.45
        end
        points[#points + 1] = x + math.cos(angle) * r
        points[#points + 1] = y + math.sin(angle) * r
    end
    love.graphics.polygon("fill", points)
end

function Theme.iconBook(x, y, size, color)
    Theme.setColor(color or Theme.colors.ink)
    love.graphics.polygon(
        "fill",
        x + size * 0.06, y + size * 0.20,
        x + size * 0.48, y + size * 0.27,
        x + size * 0.48, y + size * 0.86,
        x + size * 0.06, y + size * 0.76
    )
    love.graphics.polygon(
        "fill",
        x + size * 0.52, y + size * 0.27,
        x + size * 0.94, y + size * 0.20,
        x + size * 0.94, y + size * 0.76,
        x + size * 0.52, y + size * 0.86
    )
    Theme.setColor(Theme.colors.cream)
    love.graphics.setLineWidth(math.max(1, size * 0.035))
    love.graphics.line(x + size * 0.5, y + size * 0.29, x + size * 0.5, y + size * 0.84)
    love.graphics.setLineWidth(math.max(1, size * 0.022))
    love.graphics.line(x + size * 0.15, y + size * 0.38, x + size * 0.39, y + size * 0.41)
    love.graphics.line(x + size * 0.61, y + size * 0.41, x + size * 0.85, y + size * 0.38)
    love.graphics.line(x + size * 0.15, y + size * 0.51, x + size * 0.39, y + size * 0.54)
    love.graphics.line(x + size * 0.61, y + size * 0.54, x + size * 0.85, y + size * 0.51)
end

function Theme.iconFlame(x, y, size, color)
    local cx = x + size * 0.5
    Theme.setColor(color or Theme.colors.coral)
    love.graphics.polygon(
        "fill",
        cx, y + size * 0.04,
        x + size * 0.84, y + size * 0.50,
        x + size * 0.72, y + size * 0.88,
        x + size * 0.28, y + size * 0.88,
        x + size * 0.16, y + size * 0.50
    )
    love.graphics.circle("fill", cx, y + size * 0.66, size * 0.24)
    Theme.setColor(Theme.colors.gold)
    love.graphics.circle("fill", cx, y + size * 0.70, size * 0.11)
end

function Theme.iconLeaf(x, y, size, color, angle)
    love.graphics.push()
    love.graphics.translate(x + size * 0.5, y + size * 0.5)
    love.graphics.rotate(angle or -0.55)
    Theme.setColor(color or Theme.colors.sageDark)
    love.graphics.ellipse("fill", 0, 0, size * 0.44, size * 0.22)
    Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.45))
    love.graphics.setLineWidth(math.max(1, size * 0.035))
    love.graphics.line(-size * 0.30, 0, size * 0.33, 0)
    love.graphics.pop()
end

function Theme.iconCalendar(x, y, size, color)
    Theme.setColor(color or Theme.colors.tealDark)
    love.graphics.rectangle("fill", x + size * 0.10, y + size * 0.16, size * 0.80, size * 0.74, size * 0.09, size * 0.09)
    Theme.setColor(Theme.colors.cream)
    love.graphics.rectangle("fill", x + size * 0.18, y + size * 0.35, size * 0.64, size * 0.47, size * 0.04, size * 0.04)
    Theme.setColor(color or Theme.colors.tealDark)
    for row = 0, 2 do
        for col = 0, 2 do
            love.graphics.circle(
                "fill",
                x + size * (0.27 + col * 0.23),
                y + size * (0.46 + row * 0.14),
                size * 0.035
            )
        end
    end
    love.graphics.rectangle("fill", x + size * 0.23, y + size * 0.08, size * 0.10, size * 0.16, size * 0.04, size * 0.04)
    love.graphics.rectangle("fill", x + size * 0.67, y + size * 0.08, size * 0.10, size * 0.16, size * 0.04, size * 0.04)
end

function Theme.iconGear(x, y, size, color)
    local cx = x + size * 0.5
    local cy = y + size * 0.5
    Theme.setColor(color or Theme.colors.ink)
    for i = 0, 7 do
        love.graphics.push()
        love.graphics.translate(cx, cy)
        love.graphics.rotate(i * math.pi / 4)
        love.graphics.rectangle("fill", -size * 0.09, -size * 0.46, size * 0.18, size * 0.20, size * 0.04, size * 0.04)
        love.graphics.pop()
    end
    love.graphics.circle("fill", cx, cy, size * 0.31)
    Theme.setColor(Theme.colors.cream)
    love.graphics.circle("fill", cx, cy, size * 0.13)
end

function Theme.iconSpeech(x, y, size, color)
    Theme.setColor(color or Theme.colors.teal)
    love.graphics.rectangle("fill", x + size * 0.10, y + size * 0.16, size * 0.80, size * 0.56, size * 0.16, size * 0.16)
    love.graphics.polygon(
        "fill",
        x + size * 0.30, y + size * 0.66,
        x + size * 0.24, y + size * 0.90,
        x + size * 0.52, y + size * 0.68
    )
    Theme.setColor(Theme.colors.cream)
    for i = 0, 2 do
        love.graphics.circle("fill", x + size * (0.32 + i * 0.18), y + size * 0.44, size * 0.045)
    end
end

function Theme.iconWater(x, y, size, color)
    local cx = x + size * 0.5
    Theme.setColor(color or Theme.colors.teal)
    love.graphics.circle("fill", cx, y + size * 0.66, size * 0.26)
    love.graphics.polygon(
        "fill",
        cx, y + size * 0.06,
        x + size * 0.74, y + size * 0.62,
        x + size * 0.26, y + size * 0.62
    )
    Theme.setColor(Theme.withAlpha(Theme.colors.white, 0.45))
    love.graphics.circle("fill", cx - size * 0.08, y + size * 0.66, size * 0.07)
end

function Theme.iconSun(x, y, size, color)
    local cx = x + size * 0.5
    local cy = y + size * 0.5
    Theme.setColor(color or Theme.colors.gold)
    love.graphics.circle("fill", cx, cy, size * 0.26)
    love.graphics.setLineWidth(math.max(1.5, size * 0.06))
    for index = 0, 7 do
        local angle = index * math.pi / 4
        local inner = size * 0.34
        local outer = size * 0.46
        love.graphics.line(
            cx + math.cos(angle) * inner, cy + math.sin(angle) * inner,
            cx + math.cos(angle) * outer, cy + math.sin(angle) * outer
        )
    end
end

function Theme.iconCard(x, y, size, color)
    Theme.setColor(color or Theme.colors.tealDark)
    love.graphics.rectangle("fill", x + size * 0.14, y + size * 0.08, size * 0.72, size * 0.84, size * 0.10, size * 0.10)
    Theme.setColor(Theme.colors.cream)
    love.graphics.rectangle("fill", x + size * 0.22, y + size * 0.20, size * 0.56, size * 0.60, size * 0.05, size * 0.05)
    Theme.setColor(color or Theme.colors.tealDark)
    love.graphics.rectangle("fill", x + size * 0.30, y + size * 0.30, size * 0.40, size * 0.05, size * 0.02, size * 0.02)
    love.graphics.rectangle("fill", x + size * 0.30, y + size * 0.43, size * 0.28, size * 0.05, size * 0.02, size * 0.02)
    love.graphics.rectangle("fill", x + size * 0.30, y + size * 0.62, size * 0.18, size * 0.05, size * 0.02, size * 0.02)
end

function Theme.iconBag(x, y, size, color)
    Theme.setColor(color or Theme.colors.brown)
    love.graphics.rectangle("fill", x + size * 0.16, y + size * 0.30, size * 0.68, size * 0.58, size * 0.10, size * 0.10)
    Theme.setColor(Theme.colors.cream)
    love.graphics.setLineWidth(math.max(1.5, size * 0.055))
    love.graphics.arc("line", "open", x + size * 0.5, y + size * 0.32, size * 0.18, math.pi, math.pi * 2)
    Theme.setColor(Theme.colors.cream)
    love.graphics.circle("fill", x + size * 0.5, y + size * 0.58, size * 0.07)
end

function Theme.iconReview(x, y, size, color)
    Theme.setColor(color or Theme.colors.tealDark)
    love.graphics.setLineWidth(math.max(1.5, size * 0.09))
    love.graphics.circle("line", x + size * 0.42, y + size * 0.40, size * 0.24)
    love.graphics.line(x + size * 0.60, y + size * 0.60, x + size * 0.84, y + size * 0.84)
    Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.55))
    love.graphics.circle("fill", x + size * 0.35, y + size * 0.33, size * 0.06)
end

function Theme.iconCheck(x, y, size, color)
    Theme.setColor(color or Theme.colors.white)
    love.graphics.setLineWidth(math.max(2, size * 0.14))
    love.graphics.line(
        x + size * 0.16, y + size * 0.52,
        x + size * 0.40, y + size * 0.76,
        x + size * 0.84, y + size * 0.24
    )
end

function Theme.iconClose(x, y, size, color)
    Theme.setColor(color or Theme.colors.ink)
    love.graphics.setLineWidth(math.max(2, size * 0.12))
    love.graphics.line(x + size * 0.25, y + size * 0.25, x + size * 0.75, y + size * 0.75)
    love.graphics.line(x + size * 0.75, y + size * 0.25, x + size * 0.25, y + size * 0.75)
end

function Theme.iconArrow(x, y, size, color, direction)
    Theme.setColor(color or Theme.colors.ink)
    love.graphics.setLineWidth(math.max(2, size * 0.10))
    if direction == "right" then
        love.graphics.line(x + size * 0.22, y + size * 0.5, x + size * 0.78, y + size * 0.5)
        love.graphics.line(x + size * 0.56, y + size * 0.28, x + size * 0.78, y + size * 0.5, x + size * 0.56,
            y + size * 0.72)
    else
        love.graphics.line(x + size * 0.78, y + size * 0.5, x + size * 0.22, y + size * 0.5)
        love.graphics.line(x + size * 0.44, y + size * 0.28, x + size * 0.22, y + size * 0.5, x + size * 0.44,
            y + size * 0.72)
    end
end

function Theme.categoryColor(category)
    local map = {
        greetings = Theme.colors.coral,
        numbers = Theme.colors.gold,
        food = Theme.colors.peach,
        family = Theme.colors.sage,
        time = Theme.colors.mint,
        places = Theme.colors.teal,
        verbs = Theme.colors.coralDark,
        adjectives = Theme.colors.sageDark,
        colors = Theme.colors.gold,
        nature = Theme.colors.mint,
        body = Theme.colors.peach,
    }
    return map[category] or Theme.colors.teal
end

function Theme.stageName(stage)
    local names = { "Seed", "Sprout", "Leafy", "Budding", "Blooming" }
    return names[stage + 1] or "Seed"
end

local function drawLeaf(cx, cy, size, angle, color)
    love.graphics.push()
    love.graphics.translate(cx, cy)
    love.graphics.rotate(angle)
    Theme.setColor(color)
    love.graphics.ellipse("fill", 0, 0, size * 0.62, size * 0.26)
    Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.30))
    love.graphics.setLineWidth(math.max(1, size * 0.05))
    love.graphics.line(-size * 0.42, 0, size * 0.45, 0)
    love.graphics.pop()
end

function Theme.drawPlant(stage, x, y, scale, seed, time, petalColor)
    scale = scale or 1
    seed = seed or 1
    time = time or 0
    petalColor = petalColor or Theme.colors.coral
    local sway = math.sin(time * 1.25 + seed * 1.7) * 2.4 * scale
    local stemColor = Theme.colors.sageDark
    local leafColor = Theme.colors.sage

    if stage <= 0 then
        Theme.setColor(Theme.colors.soilDark)
        love.graphics.ellipse("fill", x, y + 1, 14 * scale, 5 * scale)
        Theme.setColor(Theme.colors.brownDark)
        love.graphics.ellipse("fill", x, y - 4 * scale, 6.5 * scale, 8 * scale)
        Theme.setColor(Theme.colors.creamDark)
        love.graphics.ellipse("fill", x - 1.5 * scale, y - 6 * scale, 1.5 * scale, 2.2 * scale)
        return
    end

    local stemHeight = ({ 0, 22, 38, 50, 58 })[stage + 1] * scale
    local segments = 10
    Theme.setColor(stemColor)
    love.graphics.setLineWidth(math.max(1.5, 3.2 * scale))
    local previousX = x
    local previousY = y
    for i = 1, segments do
        local t = i / segments
        local px = x + sway * t * t
        local py = y - stemHeight * t
        love.graphics.line(previousX, previousY, px, py)
        previousX = px
        previousY = py
    end

    local topX = x + sway
    local topY = y - stemHeight

    if stage >= 1 then
        drawLeaf(x - 10 * scale, y - stemHeight * 0.35, 14 * scale, -0.55, leafColor)
        drawLeaf(x + 10 * scale, y - stemHeight * 0.48, 14 * scale, 0.55, leafColor)
    end
    if stage >= 2 then
        drawLeaf(x - 13 * scale, y - stemHeight * 0.62, 17 * scale, -0.35, leafColor)
        drawLeaf(x + 13 * scale, y - stemHeight * 0.74, 17 * scale, 0.35, leafColor)
    end
    if stage == 3 then
        Theme.setColor(petalColor)
        love.graphics.ellipse("fill", topX, topY - 4 * scale, 8 * scale, 13 * scale)
        Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.50))
        love.graphics.ellipse("fill", topX - 2 * scale, topY - 6 * scale, 2.4 * scale, 4 * scale)
        Theme.setColor(Theme.colors.sageDark)
        love.graphics.ellipse("fill", topX - 5 * scale, topY + 2 * scale, 5 * scale, 2.5 * scale)
        love.graphics.ellipse("fill", topX + 5 * scale, topY + 2 * scale, 5 * scale, 2.5 * scale)
    elseif stage >= 4 then
        for i = 1, 6 do
            local angle = (i - 1) * math.pi / 3 + math.sin(time * 1.2 + seed) * 0.04
            local px = topX + math.cos(angle) * 12 * scale
            local py = topY + math.sin(angle) * 12 * scale
            love.graphics.push()
            love.graphics.translate(px, py)
            love.graphics.rotate(angle)
            Theme.setColor(petalColor)
            love.graphics.ellipse("fill", 0, 0, 10 * scale, 7 * scale)
            Theme.setColor(Theme.withAlpha(Theme.colors.white, 0.32))
            love.graphics.ellipse("fill", -2 * scale, -1.5 * scale, 3 * scale, 2 * scale)
            love.graphics.pop()
        end
        Theme.setColor(Theme.colors.gold)
        love.graphics.circle("fill", topX, topY, 6.5 * scale)
        Theme.setColor(Theme.colors.cream)
        love.graphics.circle("fill", topX - 1.5 * scale, topY - 1.5 * scale, 2 * scale)
    end
end

function Theme.drawTree(stage, x, y, scale, seed, time, canopyColor)
    scale = scale or 1
    seed = seed or 1
    time = time or 0
    canopyColor = canopyColor or Theme.colors.sage

    local sway = math.sin(time * 1.1 + seed * 1.9) * 2.2 * scale

    if stage <= 0 then
        Theme.setColor(Theme.colors.soilDark)
        love.graphics.ellipse("fill", x, y + 1, 14 * scale, 5 * scale)
        Theme.setColor(Theme.colors.brownDark)
        love.graphics.ellipse("fill", x, y - 4 * scale, 6.5 * scale, 8 * scale)
        Theme.setColor(Theme.colors.creamDark)
        love.graphics.ellipse("fill", x - 1.5 * scale, y - 6 * scale, 1.5 * scale, 2.2 * scale)
        return
    end

    if stage == 1 then
        Theme.setColor(Theme.colors.sageDark)
        love.graphics.setLineWidth(math.max(1.5, 3 * scale))
        love.graphics.line(x, y, x + sway, y - 24 * scale)
        Theme.drawPlant(1, x + sway, y - 18 * scale, 0.72, seed, time, canopyColor)
        return
    end

    local trunkHeight = ({ 0, 0, 34, 48, 60 })[stage + 1] * scale
    local trunkWidth = ({ 0, 0, 4, 6, 8 })[stage + 1] * scale
    local topX = x + sway
    local topY = y - trunkHeight

    Theme.setColor(Theme.colors.brown)
    if stage >= 3 then
        love.graphics.rectangle("fill", x - trunkWidth / 2, topY, trunkWidth, trunkHeight, trunkWidth / 2, trunkWidth / 2)
        Theme.setColor(Theme.colors.brownDark)
        love.graphics.setLineWidth(math.max(1, 1.5 * scale))
        love.graphics.line(x, topY + 4 * scale, topX - 16 * scale, topY - 12 * scale)
        love.graphics.line(x, topY + 10 * scale, topX + 16 * scale, topY - 8 * scale)
    else
        Theme.setColor(Theme.colors.sageDark)
        love.graphics.setLineWidth(math.max(1.5, 3.2 * scale))
        love.graphics.line(x, y, topX, topY)
    end

    local canopyRadius = ({ 0, 0, 14, 21, 29 })[stage + 1] * scale
    local canopyY = topY - canopyRadius * 0.45
    Theme.setColor(Theme.mix(canopyColor, Theme.colors.sageDark, 0.28))
    love.graphics.circle("fill", topX, canopyY, canopyRadius)
    love.graphics.circle("fill", topX - canopyRadius * 0.62, canopyY + canopyRadius * 0.20, canopyRadius * 0.68)
    love.graphics.circle("fill", topX + canopyRadius * 0.62, canopyY + canopyRadius * 0.20, canopyRadius * 0.68)

    if stage >= 4 then
        love.graphics.circle("fill", topX - canopyRadius * 0.30, canopyY - canopyRadius * 0.55, canopyRadius * 0.66)
        love.graphics.circle("fill", topX + canopyRadius * 0.35, canopyY - canopyRadius * 0.50, canopyRadius * 0.62)
        Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.22))
        love.graphics.circle("fill", topX - canopyRadius * 0.35, canopyY - canopyRadius * 0.35, canopyRadius * 0.22)
        for index = -2, 2 do
            Theme.setColor(index % 2 == 0 and Theme.colors.gold or Theme.colors.coral)
            love.graphics.circle(
                "fill",
                topX + index * canopyRadius * 0.30,
                canopyY + math.abs(index) * 3 * scale,
                2.4 * scale
            )
        end
    end
end

function Theme.drawCloud(x, y, scale)
    Theme.setColor(Theme.withAlpha(Theme.colors.white, 0.62))
    love.graphics.circle("fill", x, y, 26 * scale)
    love.graphics.circle("fill", x + 30 * scale, y - 12 * scale, 34 * scale)
    love.graphics.circle("fill", x + 68 * scale, y, 25 * scale)
    love.graphics.rectangle("fill", x - 24 * scale, y - 2 * scale, 118 * scale, 28 * scale, 14 * scale, 14 * scale)
end

function Theme.drawPetals(time)
    for i = 1, 18 do
        local drift = time * (11 + i % 5 * 3)
        local x = (i * 149 + drift * 0.7) % (Theme.BASE_W + 80) - 40
        local y = (i * 97 + time * (7 + i % 4 * 2)) % (Theme.BASE_H + 60) - 30
        local sway = math.sin(time * 0.8 + i * 1.3) * 18
        love.graphics.push()
        love.graphics.translate(x + sway, y)
        love.graphics.rotate(math.sin(time * 0.5 + i) * 1.1)
        Theme.setColor(Theme.withAlpha(Theme.colors.peach, 0.65))
        love.graphics.ellipse("fill", 0, 0, 5.5, 3.2)
        Theme.setColor(Theme.withAlpha(Theme.colors.coral, 0.28))
        love.graphics.ellipse("fill", 1, 0, 3.2, 1.7)
        love.graphics.pop()
    end
end

function Theme.drawBackground(time)
    time = time or 0
    Theme.gradientRect(0, 0, Theme.BASE_W, Theme.BASE_H, Theme.colors.mint, Theme.colors.cream, 64)

    Theme.setColor(Theme.withAlpha(Theme.colors.gold, 0.12))
    love.graphics.circle("fill", 1080, 112, 84)
    Theme.setColor(Theme.withAlpha(Theme.colors.gold, 0.30))
    love.graphics.circle("fill", 1080, 112, 52)

    Theme.drawCloud(150 + math.sin(time * 0.06) * 12, 116, 1.05)
    Theme.drawCloud(760 + math.sin(time * 0.05 + 2) * 16, 80, 0.82)
    Theme.drawCloud(480 + math.sin(time * 0.04 + 4) * 10, 190, 0.62)

    Theme.setColor(Theme.mix(Theme.colors.sage, Theme.colors.mint, 0.4))
    love.graphics.ellipse("fill", 180, 560, 470, 190)
    love.graphics.ellipse("fill", 780, 548, 560, 210)
    Theme.setColor(Theme.mix(Theme.colors.sage, Theme.colors.teal, 0.14))
    love.graphics.ellipse("fill", 1160, 580, 420, 180)

    Theme.gradientRect(0, 524, Theme.BASE_W, Theme.BASE_H - 524, Theme.colors.sage, Theme.colors.sageDark, 36)
    Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.10))
    love.graphics.rectangle("fill", 0, 524, Theme.BASE_W, 3)

    Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.16))
    love.graphics.setLineWidth(2)
    for i = 0, 8 do
        local x = i * 160 + 35
        love.graphics.line(x, 552, x, 720)
    end

    Theme.drawPetals(time)
end

function Theme.drawFence(x, y, width)
    Theme.setColor(Theme.withAlpha(Theme.colors.brown, 0.72))
    love.graphics.rectangle("fill", x, y + 18, width, 7, 3, 3)
    love.graphics.rectangle("fill", x, y + 48, width, 7, 3, 3)
    for i = 0, math.floor(width / 72) do
        local px = x + i * 72
        Theme.setColor(Theme.withAlpha(Theme.colors.brownDark, 0.75))
        love.graphics.rectangle("fill", px, y, 12, 78, 4, 4)
        love.graphics.polygon(
            "fill",
            px, y,
            px + 12, y,
            px + 6, y - 10
        )
    end
end

function Theme.drawTooltip(text, x, y, size)
    size = size or 19
    Theme.setFont(size)
    local width = Theme.measure(text, size)
    local padding = 10
    local w = width + padding * 2
    local h = size + 20
    Theme.panel(x - w / 2, y, w, h, 8, Theme.colors.cream, 0.18,
        Theme.withAlpha(Theme.colors.ink, 0.22))
    Theme.text(text, x - width / 2, y + 6, size, Theme.colors.ink)
end

function Theme.textColorFor(category)
    return Theme.colors.ink
end

return Theme
