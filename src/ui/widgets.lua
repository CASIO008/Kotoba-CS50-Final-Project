local Theme = require("src.theme")

local Widgets = {}

local function lerp(a, b, t)
    return a + (b - a) * t
end

-- Fills a rounded rectangle with a vertical gradient. The stencil keeps the
-- gradient inside the rounded shape, so the glass edges stay perfectly smooth.
local function fillRoundedGradient(x, y, w, h, radius, topColor, bottomColor)
    love.graphics.stencil(function()
        love.graphics.rectangle("fill", x, y, w, h, radius, radius)
    end, "replace", 1)
    love.graphics.setStencilTest("greater", 0)

    local bands = 18
    for index = 0, bands - 1 do
        local t = index / (bands - 1)
        local bandTop = math.floor(y + h * index / bands)
        local bandBottom = math.floor(y + h * (index + 1) / bands)
        if index == bands - 1 then
            bandBottom = math.ceil(y + h)
        end
        if bandBottom > bandTop then
            love.graphics.setColor(
                lerp(topColor[1], bottomColor[1], t),
                lerp(topColor[2], bottomColor[2], t),
                lerp(topColor[3], bottomColor[3], t),
                lerp(topColor[4], bottomColor[4], t)
            )
            love.graphics.rectangle("fill", x, bandTop, w, bandBottom - bandTop)
        end
    end

    love.graphics.setStencilTest()
end

function Widgets.drawGlassPanel(x, y, w, h, radius, options)
    options = options or {}
    local alpha = options.alpha or 0.82
    local borderAlpha = options.borderAlpha or 0.20
    local dark = Theme.dark

    love.graphics.setColor(0.01, 0.01, 0.01, dark and 0.38 or 0.16)
    love.graphics.rectangle("fill", x + 4, y + 11, w, h, radius, radius)

    if dark then
        fillRoundedGradient(
            x, y, w, h, radius,
            { 0.12, 0.12, 0.12, math.min(1, alpha + 0.05) },
            { 0.025, 0.025, 0.025, alpha }
        )
    else
        fillRoundedGradient(
            x, y, w, h, radius,
            { 1, 1, 1, math.min(1, alpha + 0.06) },
            { 0.93, 0.93, 0.93, alpha }
        )
    end

    love.graphics.setColor(1, 1, 1, dark and 0.35 or 0.85)
    love.graphics.setLineWidth(1.2)
    love.graphics.line(x + radius * 0.72, y + 1.2, x + w - radius * 0.72, y + 1.2)

    love.graphics.setColor(dark and 1 or 0, dark and 1 or 0, dark and 1 or 0,
        dark and borderAlpha or 0.16)
    love.graphics.setLineWidth(1.3)
    love.graphics.rectangle("line", x + 0.65, y + 0.65, w - 1.3, h - 1.3, radius, radius)
end

function Widgets.drawGlassButton(x, y, w, h, label, options)
    options = options or {}
    local hover = options.hover or 0
    local disabled = options.disabled
    local focused = options.focused
    local variant = options.variant or "glass"
    local fontSize = options.fontSize or 24
    local centerX = x + w / 2
    local centerY = y + h / 2

    local font = Theme.font(fontSize)
    local textHeight = font:getHeight()
    local scale = 1 + (disabled and 0 or hover * 0.035)
    local lift = disabled and 0 or hover * 2

    local textColor = Theme.dark and Theme.colors.white or Theme.colors.black
    if disabled then
        textColor = Theme.withAlpha(textColor, 0.38)
    elseif hover > 0 then
        textColor = Theme.mix(textColor, Theme.dark and Theme.colors.white or Theme.colors.black, hover * 0.4)
    end

    love.graphics.push()
    love.graphics.translate(centerX, centerY - lift)
    love.graphics.scale(scale, scale)
    love.graphics.setFont(font)

    local glow = disabled and 0 or hover * 0.045
    if focused and not disabled then
        glow = math.max(glow, 0.022 + 0.009 * math.sin((options.time or 0) * 2.6))
    end
    if glow > 0 then
        love.graphics.setColor(1, 1, 1, glow)
        for index = 0, 7 do
            local angle = index * math.pi / 4
            love.graphics.printf(
                label,
                -w / 2 + math.cos(angle) * 4,
                -textHeight / 2 + math.sin(angle) * 4,
                w,
                "center"
            )
        end
    end

    local contour = Theme.dark and 0 or 1
    love.graphics.setColor(contour, contour, contour, disabled and 0.20 or 0.42)
    for index = 0, 7 do
        local angle = index * math.pi / 4
        love.graphics.printf(
            label,
            -w / 2 + math.cos(angle) * 2,
            -textHeight / 2 + math.sin(angle) * 2,
            w,
            "center"
        )
    end
    love.graphics.setColor(contour, contour, contour, disabled and 0.12 or 0.26)
    love.graphics.printf(label, -w / 2, -textHeight / 2 + 3.5, w, "center")

    if not disabled then
        love.graphics.setColor(1, 1, 1, Theme.dark and 0.35 or 0.70)
        love.graphics.printf(label, -w / 2, -textHeight / 2 - 1.3, w, "center")
    end

    Theme.setColor(textColor)
    love.graphics.printf(label, -w / 2, -textHeight / 2, w, "center")
    if not disabled then
        love.graphics.setColor(textColor[1], textColor[2], textColor[3], (textColor[4] or 1) * 0.9)
        love.graphics.printf(label, -w / 2 + 0.55, -textHeight / 2, w, "center")
    end
    love.graphics.pop()
end

local function buttonColors(variant, hover, disabled)
    local colors = Theme.colors
    if disabled then
        return Theme.withAlpha(colors.ink, 0.12), Theme.withAlpha(colors.ink, 0.30), colors.cream
    end

    if variant == "primary" then
        local fill = hover and Theme.mix(colors.teal, colors.white, 0.10) or colors.teal
        return fill, colors.tealDark, colors.cream
    elseif variant == "secondary" then
        local fill = hover and colors.white or colors.cream
        return fill, colors.teal, colors.tealDark
    elseif variant == "danger" then
        local fill = hover and Theme.mix(colors.coral, colors.white, 0.10) or colors.coral
        return fill, colors.coralDark, Theme.dark and colors.black or colors.white
    elseif variant == "gold" then
        local fill = hover and Theme.mix(colors.gold, colors.white, 0.12) or colors.gold
        return fill, colors.gold, Theme.dark and colors.black or colors.white
    elseif variant == "ghost" then
        local fill = hover and Theme.withAlpha(colors.tealDark, 0.10) or Theme.withAlpha(colors.tealDark, 0.04)
        return fill, Theme.withAlpha(colors.tealDark, 0.20), colors.ink
    end

    return colors.cream, colors.teal, colors.ink
end

function Widgets.drawButton(x, y, w, h, label, options)
    options = options or {}
    local variant = options.variant or "primary"
    local disabled = options.disabled
    local hover = options.hover and not disabled
    local fontSize = options.fontSize or 17
    local radius = options.radius or math.min(h / 2, 16)
    local fill, border, textColor = buttonColors(variant, hover, disabled)

    if options.shadow ~= false and not disabled then
        local shadowAlpha = hover and 0.20 or 0.12
        love.graphics.setColor(0, 0, 0, shadowAlpha)
        local offset = hover and 4 or 3
        love.graphics.rectangle("fill", x + 1, y + offset, w, h, radius, radius)
    end

    Theme.setColor(fill)
    love.graphics.rectangle("fill", x, y, w, h, radius, radius)
    Theme.setColor(border)
    love.graphics.setLineWidth(options.borderWidth or 1.5)
    love.graphics.rectangle("line", x + 0.75, y + 0.75, w - 1.5, h - 1.5, radius, radius)

    if options.icon then
        local iconSize = options.iconSize or math.min(h - 14, 22)
        local iconX = x + 22
        if label then
            local textWidth = Theme.measure(label, fontSize)
            local totalWidth = iconSize + 9 + textWidth
            iconX = x + (w - totalWidth) / 2
        else
            iconX = x + (w - iconSize) / 2
        end
        local iconY = y + (h - iconSize) / 2
        options.icon(iconX, iconY, iconSize)
        if label then
            Theme.text(label, iconX + iconSize + 9, y + (h - Theme.font(fontSize):getHeight()) / 2 - 2, fontSize, textColor)
        end
    elseif label then
        Theme.setFont(fontSize)
        Theme.setColor(textColor)
        love.graphics.printf(label, x, y + (h - Theme.font(fontSize):getHeight()) / 2 - 2, w, "center")
    end

    if options.hint then
        Theme.text(options.hint, x, y + h + 7, 11, Theme.withAlpha(Theme.colors.ink, 0.55), w, "center")
    end
end

function Widgets.drawIconButton(x, y, size, icon, options)
    options = options or {}
    local hover = options.hover
    local fill = options.active and Theme.colors.teal or (hover and Theme.colors.white or Theme.colors.cream)
    love.graphics.setColor(0, 0, 0, hover and 0.20 or 0.13)
    love.graphics.circle("fill", x + size / 2, y + size / 2 + 3, size / 2 + 1)
    Theme.setColor(fill)
    love.graphics.circle("fill", x + size / 2, y + size / 2, size / 2)
    Theme.setColor(options.active and Theme.colors.cream or Theme.withAlpha(Theme.colors.tealDark, 0.35))
    love.graphics.setLineWidth(1.5)
    love.graphics.circle("line", x + size / 2, y + size / 2, size / 2 - 0.75)
    icon(x + size * 0.24, y + size * 0.24, size * 0.52, options.active and Theme.colors.cream or Theme.colors.tealDark)
end

function Widgets.drawPill(x, y, w, h, label, selected, hover)
    local fill
    if selected then
        fill = Theme.colors.teal
    elseif hover then
        fill = Theme.withAlpha(Theme.colors.teal, 0.16)
    else
        fill = Theme.withAlpha(Theme.colors.tealDark, 0.06)
    end
    Theme.setColor(fill)
    love.graphics.rectangle("fill", x, y, w, h, h / 2, h / 2)
    Theme.setFont(12)
    Theme.setColor(selected and Theme.colors.cream or Theme.colors.inkSoft)
    love.graphics.printf(label, x, y + (h - Theme.font(12):getHeight()) / 2 - 1, w, "center")
end

function Widgets.drawToggle(x, y, w, h, on, hover)
    local trackWidth = 48
    local trackHeight = 26
    local trackX = x + w - trackWidth
    local trackY = y + (h - trackHeight) / 2
    local fill = on and (hover and Theme.mix(Theme.colors.teal, Theme.colors.white, 0.10) or Theme.colors.teal)
        or (hover and Theme.withAlpha(Theme.colors.ink, 0.24) or Theme.withAlpha(Theme.colors.ink, 0.16))
    Theme.setColor(fill)
    love.graphics.rectangle("fill", trackX, trackY, trackWidth, trackHeight, trackHeight / 2, trackHeight / 2)
    Theme.setColor(Theme.colors.cream)
    local knobX
    if on then
        knobX = trackX + trackWidth - trackHeight / 2 - 2
    else
        knobX = trackX + trackHeight / 2 + 2
    end
    love.graphics.circle("fill", knobX, trackY + trackHeight / 2, trackHeight / 2 - 3)
end

function Widgets.drawBadge(text, x, y, color, textColor)
    Theme.setFont(11)
    local width = Theme.measure(text, 11) + 16
    local height = 22
    Theme.setColor(color or Theme.colors.gold)
    love.graphics.rectangle("fill", x, y, width, height, height / 2, height / 2)
    Theme.text(text, x, y + 4, 11, textColor or Theme.colors.brownDark, width, "center")
    return width
end

function Widgets.drawCard(x, y, w, h, hover, selected)
    local fill = Theme.colors.cream
    if selected then
        fill = Theme.mix(Theme.colors.cream, Theme.colors.mint, 0.45)
    end
    if hover and not selected then
        fill = Theme.mix(Theme.colors.cream, Theme.colors.white, 0.55)
    end
    Theme.panel(x, y, w, h, 14, fill, hover and 0.14 or 0.10)
    if selected then
        Theme.setColor(Theme.colors.teal)
        love.graphics.setLineWidth(3)
        love.graphics.rectangle("line", x + 1.5, y + 1.5, w - 3, h - 3, 14, 14)
    end
end

function Widgets.drawKeycap(label, x, y, size)
    size = size or 22
    Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.10))
    love.graphics.rectangle("fill", x, y + 2, size, size, 6, 6)
    Theme.setColor(Theme.colors.cream)
    love.graphics.rectangle("fill", x, y, size, size, 6, 6)
    Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.24))
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, size - 1, size - 1, 6, 6)
    Theme.text(label, x, y + (size - Theme.font(11):getHeight()) / 2 - 1, 11, Theme.colors.inkSoft, size, "center")
end

return Widgets
