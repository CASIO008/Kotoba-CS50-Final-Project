local Theme = require("src.theme")
local Util = require("src.util")
local Audio = require("src.audio")

-- A deliberately quiet modal alert, using the same visual language as the
-- title screen's New Game confirmation: a dark scrim, plain white words and a
-- single rounded outline around the focused button. No panels or speech
-- bubbles on top of the farm scene.
local Alert = {
    isOpen = false,
}

local BUTTON_H = 46
local BUTTON_PAD_X = 34
local MESSAGE_WIDTH = 720

local function buttonRect(self)
    local font = Theme.boldFont(28)
    local label = (self.button or "OK"):upper()
    local width = font:getWidth(label) + BUTTON_PAD_X * 2
    return {
        x = (Theme.BASE_W - width) / 2,
        y = 446,
        w = width,
        h = BUTTON_H,
        label = label,
    }
end

function Alert:open(options)
    options = options or {}
    self.title = options.title
    self.message = options.message or ""
    self.button = options.button or "OK"
    self.onClose = options.onClose
    self.settings = options.settings
    self.time = 0
    self.mx = -100
    self.my = -100
    self.isOpen = true
    Audio.play("click", self.settings)
end

function Alert:close()
    if not self.isOpen then
        return
    end
    self.isOpen = false
    Audio.play("confirm", self.settings)
    local callback = self.onClose
    self.onClose = nil
    if callback then
        callback()
    end
end

function Alert:update(dt)
    if not self.isOpen then
        return
    end
    self.time = self.time + dt
end

function Alert:mousemoved(x, y)
    self.mx = x
    self.my = y
end

function Alert:mousepressed(x, y, button)
    if not self.isOpen or button ~= 1 then
        return
    end
    local rect = buttonRect(self)
    if Util.pointInRect(x, y, rect.x, rect.y, rect.w, rect.h) then
        Alert:close()
    end
end

function Alert:keypressed(key)
    if not self.isOpen then
        return
    end
    if key == "escape" or key == "return" or key == "kpenter" or key == "space" then
        Alert:close()
    end
end

local function drawWord(rect, focus, time)
    local font = Theme.boldFont(28)
    local textHeight = font:getHeight()
    local textX = rect.x
    local textY = rect.y + (rect.h - textHeight) / 2 - 1
    local radius = 10

    if focus > 0.01 then
        local breathe = 0.86 + math.sin((time or 0) * 2.2) * 0.08
        love.graphics.setColor(1, 1, 1, breathe * focus)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", rect.x + 1, rect.y + 1, rect.w - 2, rect.h - 2,
            radius, radius)
    end

    love.graphics.setFont(font)
    love.graphics.setColor(1, 1, 1, 0.72 + 0.28 * focus)
    love.graphics.printf(rect.label, textX, textY, rect.w, "center")
end

function Alert:draw()
    if not self.isOpen then
        return
    end

    love.graphics.setColor(0.01, 0.04, 0.04, 0.82)
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)

    if self.title and self.title ~= "" then
        Theme.textWithFont(self.title:upper(), Theme.BOLD_FONT_PATH,
            Theme.BASE_W / 2 - 400, 300, 28, { 1, 1, 1, 1 }, 800, "center")
    end

    local messageY = self.title and 352 or 330
    Theme.text(self.message, Theme.BASE_W / 2 - MESSAGE_WIDTH / 2, messageY, 14,
        { 1, 1, 1, 0.82 }, MESSAGE_WIDTH, "center")

    local rect = buttonRect(self)
    local hover = Util.pointInRect(self.mx, self.my, rect.x, rect.y, rect.w, rect.h)
    drawWord(rect, hover and 1 or 0.78, self.time)
end

return Alert
