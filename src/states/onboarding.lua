local Theme = require("src.theme")
local Util = require("src.util")
local Kana = require("src.kana")
local Cards = require("src.cards")
local Save = require("src.save")
local State = require("src.state")
local Audio = require("src.audio")

local Onboarding = {}

-- A quiet menu list: each path has its kana artwork as a small icon, with the
-- label and a short description on the right. The artwork never sits behind
-- the words.
local CONTENT = { x = 260, y = 176, w = 760, h = 362 }
local ROW_H = 110
local ROW_GAP = 16
local GLYPH_SIZE = 64
local ART_ALPHA = 0.40
local ART_ALPHA_FOCUS = 0.80
local LABEL_SIZE = 30

local ROWS = {}
for index = 1, 3 do
    ROWS[index] = {
        y = CONTENT.y + (index - 1) * (ROW_H + ROW_GAP),
        h = ROW_H,
    }
end

local OPTIONS = {
    {
        id = "new",
        art = "assets/onboarding/0.png",
        artBox = { x = 181, y = 134, w = 125, h = 158 },
        lines = { "START FROM" },
        note = "Learn hiragana first, then katakana.",
    },
    {
        id = "hiragana",
        art = "assets/onboarding/hiragana.png",
        artBox = { x = 173, y = 124, w = 180, h = 168 },
        lines = { "I KNOW HIRAGANA" },
        note = "Begin with katakana.",
    },
    {
        id = "both",
        art = "assets/onboarding/katakana.png",
        artBox = { x = 193, y = 143, w = 141, h = 140 },
        lines = { "I KNOW HIRAGANA", "AND KATAKANA" },
        note = "Skip the academy and open the garden.",
    },
}

local artCache = {}
local quadCache = {}

local function loadArt(path)
    if artCache[path] == nil then
        local ok, image = pcall(love.graphics.newImage, path)
        if ok and image then
            image:setFilter("linear", "linear")
            artCache[path] = image
        else
            artCache[path] = false
        end
    end
    return artCache[path] or nil
end

local function artQuad(path, image, box)
    if not quadCache[path] then
        local imageWidth, imageHeight = image:getDimensions()
        quadCache[path] = love.graphics.newQuad(
            box.x, box.y, box.w, box.h, imageWidth, imageHeight)
    end
    return quadCache[path]
end

local function optionRect(index)
    local row = ROWS[index]
    return CONTENT.x - 32, row.y, CONTENT.w + 64, row.h
end

local function hoveredOption(self)
    for index = 1, #OPTIONS do
        local x, y, w, h = optionRect(index)
        if Util.pointInRect(self.mx, self.my, x, y, w, h) then
            return index
        end
    end
    return nil
end

function Onboarding:enter(save)
    self.save = save
    self.time = 0
    self.mx = -100
    self.my = -100
    self.selected = 1
    self.keyboardSelected = false
end

function Onboarding:update(dt)
    self.time = self.time + dt
end

function Onboarding:choose(id)
    Audio.play("confirm", self.save.settings)
    Kana.ensure(self.save)

    if id == "new" then
        self.save.onboarding.done = true
        self.save.onboarding.kanaPath = "new"
        Save.write(self.save)
        local KanaHome = require("src.states.kana_home")
        State.switch(KanaHome, self.save, { script = "hiragana" })
    elseif id == "hiragana" then
        Kana.markScriptKnown(self.save, "hiragana")
        self.save.onboarding.done = true
        self.save.onboarding.kanaPath = "hiragana_known"
        Save.write(self.save)
        local KanaHome = require("src.states.kana_home")
        State.switch(KanaHome, self.save, { script = "katakana" })
    elseif id == "both" then
        Kana.markAllKnown(self.save)
        self.save.onboarding.done = true
        self.save.onboarding.kanaPath = "both_known"
        self.save.onboarding.gardenUnlocked = true
        Cards.ensure(self.save)
        Cards.grantPack(self.save, Cards.STARTER_DECK)
        Save.write(self.save)
        local Farm = require("src.states.farm")
        State.switch(Farm, self.save, { starterGift = true })
    end
end

function Onboarding:mousepressed(x, y, button)
    if button ~= 1 then
        return
    end
    if Util.pointInRect(x, y, 20, 14, 70, 70) then
        self:goBack()
        return
    end
    for index, option in ipairs(OPTIONS) do
        local ox, oy, ow, oh = optionRect(index)
        if Util.pointInRect(x, y, ox, oy, ow, oh) then
            self.selected = index
            self:choose(option.id)
            return
        end
    end
end

function Onboarding:mousemoved(x, y)
    self.mx = x
    self.my = y
    local index = hoveredOption(self)
    if index then
        self.selected = index
        self.keyboardSelected = false
    end
end

function Onboarding:keypressed(key)
    if key == "escape" then
        self:goBack()
    elseif key == "up" or key == "w" then
        self.mx, self.my = -100, -100
        self.selected = ((self.selected - 2) % #OPTIONS) + 1
        self.keyboardSelected = true
    elseif key == "down" or key == "s" then
        self.mx, self.my = -100, -100
        self.selected = (self.selected % #OPTIONS) + 1
        self.keyboardSelected = true
    elseif key == "return" or key == "kpenter" or key == "space" then
        self:choose(OPTIONS[self.selected].id)
    end
end

function Onboarding:goBack()
    local Menu = require("src.states.menu")
    State.switch(Menu, self.save)
end

local function drawArt(option, focus, rowY)
    local image = loadArt(option.art)
    if not image then
        return
    end
    local box = option.artBox
    local scale = math.min(GLYPH_SIZE / box.w, GLYPH_SIZE / box.h)
    local width = box.w * scale
    local height = box.h * scale
    local x = CONTENT.x + 84 - width / 2
    local y = rowY + ROW_H / 2 - height / 2
    local quad = artQuad(option.art, image, box)

    -- The source PNGs are black with transparent edges; alpha turns them into
    -- a quiet gray glyph that darkens when the row is selected.
    love.graphics.setColor(0, 0, 0, focus and ART_ALPHA_FOCUS or ART_ALPHA)
    love.graphics.draw(image, quad, x, y, 0, scale, scale)
end

local function drawLabel(option, focus, rowY)
    local font = Theme.boldFont(LABEL_SIZE)
    local lineStep = math.floor(font:getHeight() * 0.82)
    local blockHeight = font:getHeight() + (#option.lines - 1) * lineStep
    local labelX = CONTENT.x + 156
    local labelW = CONTENT.w - 238
    local firstY = rowY + (ROW_H - blockHeight) / 2

    for index, line in ipairs(option.lines) do
        local y = firstY + (index - 1) * lineStep
        Theme.textWithFont(line, Theme.BOLD_FONT_PATH, labelX, y, LABEL_SIZE,
            { 0, 0, 0, focus and 1 or 0.88 }, labelW, "left")
    end

    local noteY = firstY + blockHeight + 5
    Theme.text(option.note, labelX, noteY, 12, { 0, 0, 0, focus and 0.68 or 0.48 },
        labelW, "left")
end

function Onboarding:draw()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)

    Theme.iconArrow(38, 26, 38, { 0, 0, 0, 1 }, "left")

    Theme.textWithFont("CHOOSE YOUR STARTING POINT", Theme.BOLD_FONT_PATH,
        0, 88, 20, { 0, 0, 0, 1 }, Theme.BASE_W, "center")
    Theme.text("Start from zero or pick up where you already know kana.",
        0, 120, 12, { 0, 0, 0, 0.48 }, Theme.BASE_W, "center")

    local hovered = hoveredOption(self)
    for index, option in ipairs(OPTIONS) do
        local focus = hovered == index
            or (self.keyboardSelected and self.selected == index)
        local row = ROWS[index]

        if focus then
            love.graphics.setColor(0, 0, 0, 0.035)
            love.graphics.rectangle("fill", CONTENT.x, row.y, CONTENT.w, row.h, 14, 14)
            love.graphics.setColor(0, 0, 0, 0.72)
            love.graphics.setLineWidth(1.8)
            love.graphics.rectangle("line", CONTENT.x + 0.9, row.y + 0.9,
                CONTENT.w - 1.8, row.h - 1.8, 14, 14)
        end

        drawArt(option, focus, row.y)
        drawLabel(option, focus, row.y)

        local arrowColor = { 0, 0, 0, focus and 0.78 or 0.22 }
        Theme.iconArrow(CONTENT.x + CONTENT.w - 62, row.y + ROW_H / 2 - 13,
            26, arrowColor, "right")
    end

    Theme.text("Click a path or use the arrow keys  ·  Enter to start", 0, 632, 11,
        { 0, 0, 0, 0.34 }, Theme.BASE_W, "center")
end

return Onboarding
