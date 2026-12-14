local Theme = require("src.theme")
local Particles = require("src.data.particles")

local okUtf8, utf8lib = pcall(require, "utf8")
local utf8 = okUtf8 and utf8lib or nil

local ParticleText = {}

local function add(items, kind, text, glyph)
    if text and text ~= "" then
        items[#items + 1] = { kind = kind, text = text, glyph = glyph }
    end
end

function ParticleText.parse(markup)
    markup = markup or ""
    local items = {}
    local index = 1
    while index <= #markup do
        local targetStart = markup:find("[[", index, true)
        local particleStart = markup:find("{", index, true)
        local nextStart = nil
        local kind = nil
        if targetStart and (not particleStart or targetStart <= particleStart) then
            nextStart = targetStart
            kind = "target"
        elseif particleStart then
            nextStart = particleStart
            kind = "particle"
        end

        if not nextStart then
            add(items, "plain", markup:sub(index))
            break
        end

        if nextStart > index then
            add(items, "plain", markup:sub(index, nextStart - 1))
        end

        if kind == "target" then
            local close = markup:find("]]", nextStart + 2, true)
            if not close then
                add(items, "plain", markup:sub(nextStart))
                break
            end
            add(items, "target", markup:sub(nextStart + 2, close - 1))
            index = close + 2
        else
            local close = markup:find("}", nextStart + 1, true)
            if not close then
                add(items, "plain", markup:sub(nextStart))
                break
            end
            local glyph = markup:sub(nextStart + 1, close - 1)
            add(items, "particle", glyph, glyph)
            index = close + 1
        end
    end
    return items
end

function ParticleText.plain(markup)
    local items = ParticleText.parse(markup)
    local parts = {}
    for _, item in ipairs(items) do
        parts[#parts + 1] = item.text
    end
    return table.concat(parts)
end

local function measureItems(items, size)
    local width = 0
    for _, item in ipairs(items) do
        width = width + Theme.measure(item.text, size)
    end
    return width
end

-- Characters that should not be pushed to the start of a new line. The
-- renderer lets them hang slightly past the measured width instead.
local CLOSING_PUNCTUATION = {
    ["、"] = true, ["。"] = true, ["，"] = true, ["．"] = true,
    ["！"] = true, ["？"] = true, ["）"] = true, ["」"] = true,
    ["』"] = true, ["】"] = true, ["〉"] = true, ["》"] = true,
    ["・"] = true, ["ー"] = true, ["々"] = true,
    [","] = true, ["."] = true, ["!"] = true, ["?"] = true,
}

local function addRun(line, kind, text, glyph)
    local last = line[#line]
    if last and last.kind == kind and last.glyph == glyph then
        last.text = last.text .. text
    else
        line[#line + 1] = { kind = kind, text = text, glyph = glyph }
    end
end

-- Splits a markup string into lines that fit a width. Unlike ParticleText.draw,
-- which shrinks the whole sentence to one line, this keeps the font size and
-- wraps at character boundaries so Japanese sentences stay readable on the
-- narrow card-back panel.
function ParticleText.wrap(markup, width, size)
    size = math.floor(size or 14)
    local items = ParticleText.parse(markup or "")
    local lines = {}
    local line = {}
    local lineWidth = 0

    local function pushLine()
        if #line > 0 then
            lines[#lines + 1] = line
            line = {}
            lineWidth = 0
        end
    end

    for _, item in ipairs(items) do
        if utf8 and utf8.codes then
            for _, code in utf8.codes(item.text) do
                local char = utf8.char(code)
                local charWidth = Theme.measure(char, size)
                if lineWidth + charWidth > width and #line > 0 and not CLOSING_PUNCTUATION[char] then
                    pushLine()
                end
                addRun(line, item.kind, char, item.glyph)
                lineWidth = lineWidth + charWidth
                if lineWidth >= width and CLOSING_PUNCTUATION[char] then
                    pushLine()
                end
            end
        else
            local itemWidth = Theme.measure(item.text, size)
            if lineWidth + itemWidth > width and #line > 0 then
                pushLine()
            end
            addRun(line, item.kind, item.text, item.glyph)
            lineWidth = lineWidth + itemWidth
        end
    end
    pushLine()
    return lines
end

function ParticleText.lineHeight(size)
    return math.floor(Theme.font(size or 14):getHeight() * 1.06)
end

local function drawLine(line, x, y, width, size, options, fontHeight)
    local total = 0
    for _, run in ipairs(line) do
        total = total + Theme.measure(run.text, size)
    end

    local cursorX = x
    if options.align == "center" then
        cursorX = x + (width - total) / 2
    elseif options.align == "right" then
        cursorX = x + width - total
    end

    local plainColor = options.color or Theme.colors.ink
    local targetColor = options.targetColor or Theme.colors.ink
    local targetBackground = options.targetBackground or Theme.withAlpha(Theme.colors.gold, 0.20)

    for _, run in ipairs(line) do
        local runWidth = Theme.measure(run.text, size)
        if run.kind == "target" then
            Theme.setColor(targetBackground)
            love.graphics.rectangle("fill", cursorX - 3, y - 3, runWidth + 6, fontHeight + 2, 5, 5)
            Theme.text(run.text, cursorX, y, size, targetColor)
        elseif run.kind == "particle" then
            local color = Particles.color(run.glyph, options.particleColor or Theme.colors.coralDark)
            Theme.text(run.text, cursorX, y, size, color)
            Theme.setColor(Theme.withAlpha(color, 0.35))
            love.graphics.setLineWidth(1)
            love.graphics.line(cursorX, y + fontHeight - 1, cursorX + runWidth, y + fontHeight - 1)
        else
            Theme.text(run.text, cursorX, y, size, plainColor)
        end
        cursorX = cursorX + runWidth
    end
end

-- Draws wrapped markup and returns the total height it occupied. Pass
-- options.lines when the caller already wrapped the text to avoid measuring it
-- twice during a responsive fit.
function ParticleText.drawWrapped(markup, x, y, width, size, options)
    options = options or {}
    size = math.floor(size or 14)
    local lines = options.lines or ParticleText.wrap(markup, width, size)
    if #lines == 0 then
        return 0
    end

    local lineHeight = options.lineHeight or ParticleText.lineHeight(size)
    local fontHeight = Theme.font(size):getHeight()
    for index, line in ipairs(lines) do
        drawLine(line, x, y + (index - 1) * lineHeight, width, size, options, fontHeight)
    end
    return #lines * lineHeight
end

function ParticleText.draw(markup, x, y, width, size, options)
    options = options or {}
    local items = ParticleText.parse(markup)
    if #items == 0 then
        return 0
    end

    size = math.floor(size or 14)
    local fitted = size
    local total = measureItems(items, fitted)
    while fitted > 8 and total > width do
        fitted = fitted - 1
        total = measureItems(items, fitted)
    end

    local cursorX = x
    if options.align == "center" then
        cursorX = x + (width - total) / 2
    elseif options.align == "right" then
        cursorX = x + width - total
    end

    local fontHeight = Theme.font(fitted):getHeight()
    local plainColor = options.color or Theme.colors.ink
    local targetColor = options.targetColor or Theme.colors.ink
    local targetBackground = options.targetBackground or Theme.withAlpha(Theme.colors.gold, 0.20)

    for _, item in ipairs(items) do
        local itemWidth = Theme.measure(item.text, fitted)
        if item.kind == "target" then
            Theme.setColor(targetBackground)
            love.graphics.rectangle("fill", cursorX - 4, y - 3, itemWidth + 8, fontHeight + 2, 6, 6)
            Theme.text(item.text, cursorX, y, fitted, targetColor)
        elseif item.kind == "particle" then
            local color = Particles.color(item.glyph, options.particleColor or Theme.colors.coralDark)
            Theme.text(item.text, cursorX, y, fitted, color)
            Theme.setColor(Theme.withAlpha(color, 0.35))
            love.graphics.setLineWidth(1)
            love.graphics.line(cursorX, y + fontHeight - 1, cursorX + itemWidth, y + fontHeight - 1)
        else
            Theme.text(item.text, cursorX, y, fitted, plainColor)
        end
        cursorX = cursorX + itemWidth
    end
    return total
end

function ParticleText.height(size)
    return Theme.font(size or 14):getHeight()
end

return ParticleText
