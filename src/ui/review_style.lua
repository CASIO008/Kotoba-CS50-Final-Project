local Theme = require("src.theme")

-- Shared visual language for every study/review screen. The reference layout
-- is deliberately quiet: a back button, a thin green progress bar, a row of
-- small progress squares, one large prompt and outlined answer cards.
local ReviewStyle = {}

local W = Theme.BASE_W

local function rgb(r, g, b, a)
    return { r, g, b, a or 1 }
end

ReviewStyle.green = rgb(0.12, 0.12, 0.12, 1)
ReviewStyle.yellow = rgb(0.12, 0.12, 0.12, 1)
ReviewStyle.BACK = { x = 38, y = 24, w = 46, h = 46 }
ReviewStyle.PROGRESS = { x = 96, y = 38, w = W - 124, h = 10 }
ReviewStyle.DOTS = { x = 96, y = 68, size = 10, gap = 7 }
ReviewStyle.INPUT = { x = 300, y = 465, w = 680, h = 100 }
ReviewStyle.HINT_Y = 660

function ReviewStyle.palette(dark)
    if dark then
        return {
            dark = true,
            background = rgb(0.035, 0.035, 0.035, 1),
            panel = rgb(0.06, 0.06, 0.06, 1),
            card = rgb(0.08, 0.08, 0.08, 1),
            cardHover = rgb(0.14, 0.14, 0.14, 1),
            border = rgb(0.26, 0.26, 0.26, 1),
            borderStrong = rgb(0.52, 0.52, 0.52, 1),
            text = rgb(0.97, 0.97, 0.97, 1),
            soft = rgb(0.72, 0.72, 0.72, 1),
            faint = rgb(0.47, 0.47, 0.47, 1),
            dotOff = rgb(0.18, 0.18, 0.18, 1),
            track = rgb(0.12, 0.12, 0.12, 1),
            accent = rgb(0.97, 0.97, 0.97, 1),
            correct = rgb(0.97, 0.97, 0.97, 1),
            correctFill = rgb(0.16, 0.16, 0.16, 1),
            wrong = rgb(0.64, 0.64, 0.64, 1),
            wrongFill = rgb(0.11, 0.11, 0.11, 1),
            backFill = rgb(0.94, 0.94, 0.94, 1),
            backFillHover = rgb(1, 1, 1, 1),
            backIcon = rgb(0.04, 0.04, 0.04, 1),
            button = rgb(0.12, 0.12, 0.12, 1),
            buttonHover = rgb(0.18, 0.18, 0.18, 1),
        }
    end
    return {
        dark = false,
        background = rgb(0.98, 0.98, 0.98, 1),
        panel = rgb(0.95, 0.95, 0.95, 1),
        card = rgb(0.99, 0.99, 0.99, 1),
        cardHover = rgb(1, 1, 1, 1),
        border = rgb(0.79, 0.79, 0.79, 1),
        borderStrong = rgb(0.52, 0.52, 0.52, 1),
        text = rgb(0.07, 0.07, 0.07, 1),
        soft = rgb(0.32, 0.32, 0.32, 1),
        faint = rgb(0.55, 0.55, 0.55, 1),
        dotOff = rgb(0.85, 0.85, 0.85, 1),
        track = rgb(0.88, 0.88, 0.88, 1),
        accent = rgb(0.07, 0.07, 0.07, 1),
        correct = rgb(0.07, 0.07, 0.07, 1),
        correctFill = rgb(0.90, 0.90, 0.90, 1),
        wrong = rgb(0.38, 0.38, 0.38, 1),
        wrongFill = rgb(0.86, 0.86, 0.86, 1),
        backFill = rgb(0.72, 0.72, 0.72, 1),
        backFillHover = rgb(0.60, 0.60, 0.60, 1),
        backIcon = rgb(1, 1, 1, 1),
        button = rgb(0.88, 0.88, 0.88, 1),
        buttonHover = rgb(0.80, 0.80, 0.80, 1),
    }
end

function ReviewStyle.drawBackground(dark)
    local c = ReviewStyle.palette(dark)
    love.graphics.setColor(c.background)
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)
end

function ReviewStyle.drawBack(c, mx, my, rect)
    rect = rect or ReviewStyle.BACK
    Theme.iconArrow(44, 30, 34, c.dark and c.text or Theme.colors.black, "left")
end

function ReviewStyle.drawProgress(c, value, opts)
    opts = opts or {}
    local bar = opts.bar or ReviewStyle.PROGRESS
    local percent = math.max(0, math.min(1, value or 0))

    love.graphics.setColor(c.track)
    love.graphics.rectangle("fill", bar.x, bar.y, bar.w, bar.h, bar.h / 2, bar.h / 2)
    if percent > 0 then
        love.graphics.setColor(c.accent)
        love.graphics.rectangle("fill", bar.x, bar.y, math.max(bar.h, bar.w * percent), bar.h,
            bar.h / 2, bar.h / 2)
    end

    local dot = opts.dots
    if dot ~= false then
        local x = opts.dotX or ReviewStyle.DOTS.x
        local y = opts.dotY or ReviewStyle.DOTS.y
        local size = opts.dotSize or ReviewStyle.DOTS.size
        local gap = opts.dotGap or ReviewStyle.DOTS.gap
        local count = opts.dotCount or 10
        if count > 0 then
            local current = opts.currentDot
            if not current then
                current = math.max(1, math.ceil(percent * count))
            end
            current = math.max(1, math.min(count, current))
            for index = 1, count do
                if index == current then
                    love.graphics.setColor(c.accent)
                else
                    love.graphics.setColor(c.dotOff)
                end
                love.graphics.rectangle("fill", x + (index - 1) * (size + gap), y, size, size, 2, 2)
            end
        end
    end
end

function ReviewStyle.choiceRects(count)
    count = math.max(1, count or 4)
    local w, h = 380, 92
    local gapX, gapY = 40, 18
    local rowOne = math.min(2, count)
    local rowTwo = math.max(0, count - rowOne)
    local rects = {}

    local function rowRect(indexInRow, rowCount, top)
        local total = rowCount * w + (rowCount - 1) * gapX
        local left = (Theme.BASE_W - total) / 2
        return {
            x = left + (indexInRow - 1) * (w + gapX),
            y = top,
            w = w,
            h = h,
        }
    end

    for index = 1, rowOne do
        rects[index] = rowRect(index, rowOne, 430)
    end
    for index = 1, rowTwo do
        rects[rowOne + index] = rowRect(index, rowTwo, 430 + h + gapY)
    end
    return rects
end

function ReviewStyle.drawChoice(c, rect, text, opts)
    opts = opts or {}
    local state = opts.state or "idle"
    local hover = opts.hover == true
    local fill = hover and c.cardHover or c.card
    local border = hover and c.borderStrong or c.border
    local color = c.text

    if state == "correct" then
        fill = c.correctFill
        border = c.correct
        color = c.correct
    elseif state == "wrong" then
        fill = c.wrongFill
        border = c.wrong
        color = c.wrong
    elseif state == "dim" then
        color = c.faint
        border = c.border
    end

    local radius = opts.radius or 16
    love.graphics.setColor(fill)
    love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, radius, radius)
    love.graphics.setColor(border)
    love.graphics.setLineWidth(1.6)
    love.graphics.rectangle("line", rect.x + 0.8, rect.y + 0.8, rect.w - 1.6, rect.h - 1.6,
        radius, radius)

    local size = opts.size or 28
    local path = opts.path
    local textY = rect.y + (rect.h - size * 1.18) / 2 - 1
    if path then
        Theme.textWithFont(text or "", path, rect.x + 16, textY, size, color, rect.w - 32, "center")
    else
        Theme.text(text or "", rect.x + 16, textY, size, color, rect.w - 32, "center")
    end
end

function ReviewStyle.drawTypingField(c, rect, text, opts)
    opts = opts or {}
    love.graphics.setColor(opts.finished and c.cardHover or c.card)
    love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 16, 16)
    love.graphics.setColor(opts.state == "correct" and c.correct
        or opts.state == "wrong" and c.wrong
        or c.borderStrong)
    love.graphics.setLineWidth(1.8)
    love.graphics.rectangle("line", rect.x + 0.9, rect.y + 0.9, rect.w - 1.8, rect.h - 1.8, 16, 16)

    local path = opts.path
    local composition = opts.composition or ""
    local compositionPath = opts.compositionPath or path
    local display = text or ""
    local color = c.text

    if display == "" and composition == "" then
        display = opts.placeholder or "Type your answer"
        color = c.faint
    end

    local size = opts.size or 38
    local function measure(value, valuePath)
        if valuePath then
            return Theme.measureWithFont(value, valuePath, size)
        end
        return Theme.measure(value, size)
    end

    local function totalWidth()
        return measure(display, path)
            + (composition ~= "" and measure(composition, compositionPath) or 0)
    end

    while size > 18 and totalWidth() > rect.w - 64 do
        size = size - 2
    end

    local width = totalWidth()
    local x = rect.x + (rect.w - width) / 2
    local y = rect.y + (rect.h - size * 1.18) / 2
    if path then
        Theme.textWithFont(display, path, x, y, size, color)
    else
        Theme.text(display, x, y, size, color)
    end

    local cursorX = x + measure(display, path)
    if composition ~= "" then
        Theme.textWithFont(composition, compositionPath, cursorX, y, size, c.soft)
        local compositionWidth = measure(composition, compositionPath)
        love.graphics.setColor(Theme.withAlpha(c.accent, 0.65))
        love.graphics.setLineWidth(2)
        love.graphics.line(cursorX, y + size + 4, cursorX + compositionWidth, y + size + 4)
    end

    return x, y, width, size
end

function ReviewStyle.drawHint(c, text, y)
    Theme.text(text, 0, y or ReviewStyle.HINT_Y, 11, c.faint, Theme.BASE_W, "center")
end

function ReviewStyle.drawFeedback(c, text, correct, y)
    Theme.text(text, 0, y or 380, 17, correct and c.correct or c.wrong,
        Theme.BASE_W, "center")
end

return ReviewStyle
