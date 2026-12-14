local Theme = require("src.theme")
local Util = require("src.util")
local CardExamples = require("src.data.card_examples")
local ParticleText = require("src.ui.particle_text")

local CardView = {}

local cardArtChecked = false
local cardArtImage = false

-- The single card frame is used for both faces. Its pale border defines the
-- safe area, so the text below is positioned relative to the card rectangle.
local function cardArt()
    if cardArtChecked then
        return cardArtImage or nil
    end
    cardArtChecked = true
    local ok, image = pcall(love.graphics.newImage, "assets/images/cards/card.png")
    if ok and image then
        image:setFilter("linear", "linear")
        cardArtImage = image
    end
    return cardArtImage or nil
end

local function drawCardArt(x, y, w, h, hover, accent)
    local image = cardArt()
    if not image then
        return false
    end

    -- A soft drop shadow separates overlapping cards in the sow deck.
    love.graphics.setColor(0.04, 0.10, 0.10, hover and 0.24 or 0.15)
    love.graphics.rectangle("fill", x + 3, y + 5, w, h, math.max(8, w * 0.08), math.max(8, w * 0.08))

    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(image, x, y, 0, w / image:getWidth(), h / image:getHeight())

    if Theme.dark then
        Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.90))
        love.graphics.rectangle("fill", x + 1, y + 1, w - 2, h - 2,
            math.max(8, w * 0.08), math.max(8, w * 0.08))
        Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.22))
        love.graphics.setLineWidth(1.4)
        love.graphics.rectangle("line", x + 2, y + 2, w - 4, h - 4,
            math.max(8, w * 0.07), math.max(8, w * 0.07))
    end

    if hover then
        Theme.setColor(Theme.withAlpha(accent or Theme.colors.teal, 0.72))
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", x + 1.5, y + 1.5, w - 3, h - 3,
            math.max(8, w * 0.07), math.max(8, w * 0.07))
    end
    return true
end

local function innerBox(x, y, w, h)
    local padX = math.max(8, math.floor(w * 0.075))
    local padY = math.max(8, math.floor(h * 0.065))
    return x + padX, y + padY, w - padX * 2, h - padY * 2
end

local function drawBase(x, y, w, h, accent, hover)
    local radius = math.max(8, math.floor(w * 0.08))
    if drawCardArt(x, y, w, h, hover, accent) then
        return
    end

    -- Fallback used only when the card art could not be loaded.
    love.graphics.setColor(0.04, 0.10, 0.10, hover and 0.24 or 0.16)
    love.graphics.rectangle("fill", x + 3, y + 5, w, h, radius, radius)

    Theme.setColor(Theme.colors.cream)
    love.graphics.rectangle("fill", x, y, w, h, 14, 14)
    Theme.setColor(Theme.withAlpha(Theme.colors.white, 0.35))
    love.graphics.rectangle("fill", x + 4, y + 4, w - 8, h - 8, 11, 11)

    Theme.setColor(Theme.withAlpha(accent, 0.65))
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 14, 14)
end

local function drawLevelLabel(level, x, y, w, h, size, color)
    -- The level sits directly on the card now: no coloured container behind it.
    -- Nudge it inward so it reads as a top-left label instead of touching the
    -- card border.
    local inset = math.max(6, math.floor(w * 0.10))
    Theme.text(level, x + inset, y + 1, size, color)
end

local function drawFront(word, options, x, y, w, h, accent)
    local padX, padY, innerW, innerH = innerBox(x, y, w, h)
    local level = options.level or (options.deck and options.deck.id) or "N5"
    local levelSize = Util.clamp(math.floor(h * 0.032), 7, 15)

    drawLevelLabel(level, padX, padY, innerW, innerH, levelSize, accent)

    local kanaY = y + h * 0.28
    local mainY = y + h * 0.43
    local kanaSize = math.max(12, math.floor(h * 0.095))
    local wordSize = math.max(20, math.floor(h * 0.185))
    local hasKanji = word.kanji and word.kanji ~= ""
    local main = hasKanji and word.kanji or word.kana

    while wordSize > 14 and Theme.measure(main, wordSize) > innerW do
        wordSize = wordSize - 1
    end
    while kanaSize > 9 and Theme.measure(word.kana, kanaSize) > innerW do
        kanaSize = kanaSize - 1
    end

    if hasKanji then
        Theme.text(word.kana, padX, kanaY, kanaSize, Theme.colors.inkSoft, innerW, "center")
    end

    Theme.setColor(Theme.withAlpha(accent, 0.18))
    love.graphics.rectangle("fill", x + w * 0.22, y + h * 0.395, w * 0.56, 1.4, 0.7, 0.7)

    Theme.text(main, padX, mainY, wordSize, Theme.colors.ink, innerW, "center")

    if options.progress and options.target then
        local stars = options.progress.stars or 0
        local target = options.target or 10
        local visible = 5
        local gap = math.max(8, w * 0.055)
        local totalW = (visible - 1) * gap
        local startX = x + (w - totalW) / 2
        for index = 1, visible do
            local filled = stars >= math.ceil(index * target / visible)
            Theme.star(startX + (index - 1) * gap, y + h * 0.78, math.max(3, w * 0.026),
                filled and Theme.colors.gold or Theme.withAlpha(Theme.colors.ink, 0.13))
        end
    end

    if options.showEnglish and word.english and word.english ~= "" then
        Theme.text(word.english, padX, y + h * 0.845, math.max(8, h * 0.048), Theme.colors.inkSoft,
            innerW, "center")
    end
end

local function wrapWords(text, size, width, bold)
    local lines = {}
    local current = ""
    local function measure(value)
        if bold then
            return Theme.boldFont(size):getWidth(value)
        end
        return Theme.measure(value, size)
    end
    for word in tostring(text or ""):gmatch("%S+") do
        local candidate = current == "" and word or (current .. " " .. word)
        if current ~= "" and measure(candidate) > width then
            lines[#lines + 1] = current
            current = word
        else
            current = candidate
        end
    end
    if current ~= "" then
        lines[#lines + 1] = current
    end
    return lines
end

local function drawWordLines(lines, x, y, width, size, color, lineHeight, bold)
    lineHeight = lineHeight or math.floor(Theme.font(size):getHeight() * 1.10)
    for index, line in ipairs(lines) do
        if bold then
            love.graphics.setFont(Theme.boldFont(size))
            Theme.setColor(color)
            love.graphics.printf(line, x, y + (index - 1) * lineHeight, width, "center")
        else
            Theme.text(line, x, y + (index - 1) * lineHeight, size, color, width, "center")
        end
    end
    return #lines * lineHeight
end

local function drawBack(word, options, x, y, w, h, accent)
    local padX, padY, innerW, innerH = innerBox(x, y, w, h)
    local level = options.level or (options.deck and options.deck.id) or "N5"
    local levelSize = Util.clamp(math.floor(h * 0.032), 7, 15)

    drawLevelLabel(level, padX, padY, innerW, innerH, levelSize, accent)

    local contentW = innerW * 0.92
    local contentX = x + (w - contentW) / 2
    local markup = CardExamples[word.id] or (word.example and word.example.jp) or word.kana or ""
    local enText = word.example and word.example.en or word.english or ""
    local jpSize = Util.clamp(math.floor(h * 0.040), 9, 20)
    local enSize = Util.clamp(math.floor(h * 0.038), 11, 18)
    local enGap = math.max(8, math.floor(h * 0.040))

    local jpLines, jpLineHeight, enLines, enLineHeight

    local function layout()
        jpLines = ParticleText.wrap(markup, contentW, jpSize)
        jpLineHeight = ParticleText.lineHeight(jpSize)
        enLines = wrapWords(enText, enSize, contentW, true)
        enLineHeight = math.floor(Theme.boldFont(enSize):getHeight() * 1.12)
    end

    local function blockHeight()
        local englishHeight = #enLines > 0 and (#enLines * enLineHeight) or 0
        return #jpLines * jpLineHeight + (englishHeight > 0 and (enGap + englishHeight) or 0)
    end

    layout()

    -- With the old back icon gone, the phrase and its translation are centred
    -- between the level pill and the star row.
    local blockTop = y + h * 0.16
    local blockBottom = y + h * 0.78
    local available = math.max(0, blockBottom - blockTop)
    while blockHeight() > available and (enSize > 11 or jpSize > 9) do
        if enSize > 11 then
            enSize = enSize - 1
        else
            jpSize = jpSize - 1
        end
        layout()
    end
    while #enLines > 0 and blockHeight() > available do
        table.remove(enLines)
        if #enLines > 0 then
            enLines[#enLines] = enLines[#enLines] .. "…"
        end
    end

    local blockY = blockTop + math.max(0, (available - blockHeight()) / 2)
    local jpHeight = ParticleText.drawWrapped(markup, contentX, blockY, contentW, jpSize, {
        lines = jpLines,
        align = "center",
        color = Theme.colors.ink,
        targetColor = Theme.colors.ink,
        targetBackground = Theme.withAlpha(accent, 0.22),
    })

    -- The translation is the card's meaning, so it uses the same dark ink as
    -- the Japanese sentence and a bold face large enough to read at a glance.
    if h >= 220 and #enLines > 0 then
        drawWordLines(enLines, contentX, blockY + jpHeight + enGap, contentW, enSize,
            Theme.colors.ink, enLineHeight, true)
    end

    if options.progress and options.target and h >= 240 then
        local stars = options.progress.stars or 0
        local target = options.target or 10
        local visible = 5
        local gap = math.max(6, w * 0.044)
        local totalW = (visible - 1) * gap
        local startX = x + (w - totalW) / 2
        local starY = y + h * 0.845
        for index = 1, visible do
            local filled = stars >= math.ceil(index * target / visible)
            Theme.star(startX + (index - 1) * gap, starY, math.max(2.6, w * 0.013),
                filled and Theme.colors.gold or Theme.withAlpha(Theme.colors.ink, 0.14))
        end
    end
end

function CardView.draw(word, card, x, y, w, h, face, options)
    if not word then
        return
    end
    options = options or {}
    local accent = options.accent or Theme.colors.teal
    drawBase(x, y, w, h, accent, options.hover)
    if face == "back" then
        drawBack(word, options, x, y, w, h, accent)
    else
        drawFront(word, options, x, y, w, h, accent)
    end
end

function CardView.drawHidden(x, y, w, h, accent, hover)
    accent = accent or Theme.colors.tealDark
    drawBase(x, y, w, h, accent, hover)
    local pad = math.max(8, math.floor(w * 0.075))
    local innerW = w - pad * 2
    local innerH = h - pad * 2
    Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.10))
    love.graphics.setLineWidth(1)
    for row = 1, 4 do
        for col = 1, 3 do
            love.graphics.rectangle("line", x + pad + (col - 1) * innerW / 3,
                y + pad + (row - 1) * innerH / 4, innerW / 3, innerH / 4)
        end
    end
    Theme.text("?", x, y + h * 0.42, math.max(18, h * 0.20),
        Theme.withAlpha(Theme.colors.ink, 0.42), w, "center")
end

function CardView.drawFlip(word, card, x, y, w, h, flip, face, options)
    flip = Util.clamp(flip or 0, 0, 1)
    local scaleX = math.abs(math.cos(math.pi * flip))
    if scaleX < 0.035 then
        scaleX = 0.035
    end
    local shownFace = flip < 0.5 and face or (face == "back" and "front" or "back")
    love.graphics.push()
    love.graphics.translate(x + w / 2, y)
    love.graphics.scale(scaleX, 1)
    CardView.draw(word, card, -w / 2, 0, w, h, shownFace, options)
    love.graphics.pop()
end

return CardView
