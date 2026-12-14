local Theme = require("src.theme")
local Util = require("src.util")
local Save = require("src.save")
local State = require("src.state")
local Widgets = require("src.ui.widgets")
local Leaves = require("src.ui.leaves")
local Audio = require("src.audio")

local Menu = {}

local background
local backgroundTried = false

local function loadBackground()
    if backgroundTried then
        return background
    end
    backgroundTried = true
    -- Cleaned and resized from the original lobby artwork.
    local ok, image = pcall(love.graphics.newImage, "assets/images/menu_bg.jpg")
    if ok and image then
        image:setFilter("linear", "linear")
        background = image
    end
    return background
end

local function drawCover(image)
    local imageWidth, imageHeight = image:getDimensions()
    local scale = math.max(Theme.BASE_W / imageWidth, Theme.BASE_H / imageHeight)
    local drawWidth = imageWidth * scale
    local drawHeight = imageHeight * scale
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(
        image,
        (Theme.BASE_W - drawWidth) / 2,
        (Theme.BASE_H - drawHeight) / 2,
        0,
        scale,
        scale
    )
end

-- The title screen keeps one fixed art direction: a dark scrim and white menu
-- words. It never switches to a bright white wash when the study theme is
-- light.
local function drawScrim()
    local bands = 60
    for index = 0, bands - 1 do
        local t = index / (bands - 1)
        local alpha = 0.08 + 0.62 * (t ^ 1.45)
        local bandTop = math.floor(Theme.BASE_H * index / bands)
        local bandBottom = math.floor(Theme.BASE_H * (index + 1) / bands)
        if index == bands - 1 then
            bandBottom = Theme.BASE_H
        end
        love.graphics.setColor(0.01, 0.01, 0.01, alpha)
        love.graphics.rectangle("fill", 0, bandTop, Theme.BASE_W, bandBottom - bandTop)
    end
end

local function goHome(save, options)
    local Farm = require("src.states.farm")
    State.switch(Farm, save, options)
end

local function goOnboarding(save)
    local Onboarding = require("src.states.onboarding")
    State.switch(Onboarding, save)
end

local function continueGame(save)
    local Kana = require("src.kana")
    Kana.ensure(save)
    if not save.onboarding or not save.onboarding.done then
        goOnboarding(save)
    elseif not save.onboarding.gardenUnlocked
        and not save.onboarding.legacyBypass
        and not Kana.isComplete(save)
    then
        local KanaHome = require("src.states.kana_home")
        local script = nil
        if Kana.isScriptComplete(save, "hiragana", "basic") and not Kana.isScriptComplete(save, "katakana", "basic") then
            script = "katakana"
        end
        State.switch(KanaHome, save, { script = script })
    else
        goHome(save)
    end
end

-- The artwork's logo is slightly right of the image centre. Keep the menu
-- words on the logo's axis instead of centring them in the whole picture.
local TITLE_CENTER_X = Theme.BASE_W * 0.5375
local BUTTON_H = 46
local BUTTON_GAP = 7
local BUTTON_TOP = 350
local BUTTON_PAD_X = 34
local MENU_FONT_SIZE = 28

local function makeButtons(self)
    local canContinue = Save.hasProgress(self.save)
    local labels = {
        { id = "new", label = "New Game" },
        { id = "continue", label = "Continue", disabled = not canContinue },
        { id = "howto", label = "How to Play" },
        { id = "quit", label = "Quit" },
    }

    local font = Theme.boldFont(MENU_FONT_SIZE)
    self.buttons = {}
    for index, entry in ipairs(labels) do
        local width = font:getWidth(entry.label:upper()) + BUTTON_PAD_X * 2
        self.buttons[index] = {
            id = entry.id,
            x = TITLE_CENTER_X - width / 2,
            y = BUTTON_TOP + (index - 1) * (BUTTON_H + BUTTON_GAP),
            w = width,
            h = BUTTON_H,
            label = entry.label,
            disabled = entry.disabled,
        }
    end
end

function Menu:enter(save)
    self.save = save
    Theme.setMode(save.settings and save.settings.studyBackground)
    self.time = 0
    self.mx = -100
    self.my = -100
    self.modal = nil
    self.selected = 1
    self.modalSelected = 1
    self.mouseActive = false
    self.warning = Menu.loadWarning
    Leaves.load()
    makeButtons(self)
    self.focus = {}
    for _, button in ipairs(self.buttons) do
        self.focus[button.id] = 0
    end
    self.focus[self.buttons[self.selected].id] = 1
end

function Menu:leave()
    Menu.loadWarning = nil
end

function Menu:update(dt)
    self.time = self.time + dt
    Leaves.update(dt)

    if not self.modal and self.mouseActive then
        for index, button in ipairs(self.buttons) do
            if not button.disabled
                and Util.pointInRect(self.mx, self.my, button.x, button.y, button.w, button.h)
            then
                self.selected = index
                break
            end
        end
    end

    for index, button in ipairs(self.buttons) do
        local target = (index == self.selected and not button.disabled) and 1 or 0
        self.focus[button.id] = Util.lerp(
            self.focus[button.id] or 0,
            target,
            math.min(1, dt * 12)
        )
    end
end

function Menu:buttonAt(x, y)
    for _, button in ipairs(self.buttons) do
        if not button.disabled and Util.pointInRect(x, y, button.x, button.y, button.w, button.h) then
            return button
        end
    end
    return nil
end

function Menu:modalButtons()
    if self.modal == "howto" then
        return {
            {
                id = "close_howto", x = TITLE_CENTER_X - 100, y = 502,
                w = 200, h = BUTTON_H, label = "Got it",
            },
        }
    elseif self.modal == "newgame" then
        local font = Theme.boldFont(MENU_FONT_SIZE)
        local noWidth = font:getWidth("NO") + BUTTON_PAD_X * 2
        local yesWidth = font:getWidth("YES") + BUTTON_PAD_X * 2
        return {
            {
                id = "cancel_new", x = TITLE_CENTER_X - noWidth / 2, y = BUTTON_TOP + 34,
                w = noWidth, h = BUTTON_H, label = "No",
            },
            {
                id = "confirm_new", x = TITLE_CENTER_X - yesWidth / 2,
                y = BUTTON_TOP + 34 + BUTTON_H + BUTTON_GAP,
                w = yesWidth, h = BUTTON_H, label = "Yes",
            },
        }
    end
    return {}
end

function Menu:startNewGame()
    self.save = Save.reset()
    Audio.setMusicEnabled(self.save.settings.music)
    Theme.setMode(self.save.settings.studyBackground)
    require("src.mood").clear()
    goOnboarding(self.save)
end

function Menu:activate(id)
    local confirmed = id == "confirm_new" or id == "continue"
    Audio.play(confirmed and "confirm" or "click", self.save and self.save.settings)
    if id == "new" then
        if Save.exists() or Save.hasProgress(self.save) then
            self.modal = "newgame"
            self.modalSelected = 1
        else
            self:startNewGame()
        end
    elseif id == "continue" then
        continueGame(self.save)
    elseif id == "howto" then
        self.modal = "howto"
        self.modalSelected = 1
    elseif id == "quit" then
        love.event.quit()
    elseif id == "close_howto" then
        self.modal = nil
    elseif id == "cancel_new" then
        self.modal = nil
    elseif id == "confirm_new" then
        self.modal = nil
        self:startNewGame()
    end
end

function Menu:mousepressed(x, y, button)
    if button ~= 1 then
        return
    end

    if self.modal then
        for _, modalButton in ipairs(self:modalButtons()) do
            if Util.pointInRect(x, y, modalButton.x, modalButton.y, modalButton.w, modalButton.h) then
                self:activate(modalButton.id)
                return
            end
        end
        return
    end

    local hit = self:buttonAt(x, y)
    if hit then
        self:activate(hit.id)
    end
end

function Menu:mousemoved(x, y)
    self.mx = x
    self.my = y
    self.mouseActive = true
end

function Menu:keypressed(key)
    if self.modal then
        local buttons = self:modalButtons()
        if key == "escape" then
            self.modal = nil
        elseif #buttons > 0 then
            self.modalSelected = Util.clamp(self.modalSelected or 1, 1, #buttons)
            if key == "up" or key == "w" or key == "left" or key == "a" then
                self.modalSelected = ((self.modalSelected - 2) % #buttons) + 1
            elseif key == "down" or key == "s" or key == "right" or key == "d" then
                self.modalSelected = (self.modalSelected % #buttons) + 1
            elseif key == "return" or key == "kpenter" or key == "space" then
                self:activate(buttons[self.modalSelected].id)
            end
        end
        return
    end

    local count = #self.buttons
    if key == "up" or key == "w" then
        self.mouseActive = false
        repeat
            self.selected = ((self.selected - 2) % count) + 1
        until not self.buttons[self.selected].disabled
    elseif key == "down" or key == "s" then
        self.mouseActive = false
        repeat
            self.selected = (self.selected % count) + 1
        until not self.buttons[self.selected].disabled
    elseif key == "return" or key == "kpenter" or key == "space" then
        local selected = self.buttons[self.selected]
        if selected and not selected.disabled then
            self:activate(selected.id)
        end
    end
end

-- Menu options are plain white words on the fixed dark scrim. The chosen
-- option gets a white rounded outline.
local function drawMenuWord(button, focus, disabled, time)
    local font = Theme.boldFont(MENU_FONT_SIZE)
    local label = button.label:upper()
    local textHeight = font:getHeight()
    local textX = button.x
    local textY = button.y + (button.h - textHeight) / 2 - 1
    local radius = 10

    if disabled then
        focus = 0
    end

    if focus > 0.01 then
        local breathe = 0.86 + math.sin((time or 0) * 2.2) * 0.08
        love.graphics.setColor(1, 1, 1, breathe * focus)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", button.x + 1, button.y + 1, button.w - 2, button.h - 2, radius, radius)
    end

    love.graphics.setFont(font)

    local color
    if disabled then
        color = { 1, 1, 1, 0.34 }
    else
        color = { 1, 1, 1, 0.72 + 0.28 * focus }
    end
    Theme.setColor(color)
    love.graphics.printf(label, textX, textY, button.w, "center")
end

function Menu:draw()
    -- Draw the whole opening screen with the dark palette so the fixed scrim,
    -- warning panel and dialogs all match in either saved theme.
    local previousMode = Theme.mode()
    Theme.setMode("dark")

    local image = loadBackground()
    if image then
        drawCover(image)
    else
        Theme.drawBackground(self.time)
    end

    drawScrim()
    Leaves.draw()

    if not self.modal then
        for _, button in ipairs(self.buttons) do
            drawMenuWord(button, self.focus[button.id] or 0, button.disabled, self.time)
        end
    end

    if self.warning then
        Widgets.drawGlassPanel(310, 22, 660, 42, 12, { alpha = 0.72 })
        Theme.text(self.warning, 330, 31, 13, Theme.colors.ink, 620, "center")
    end

    if self.modal then
        love.graphics.setColor(0.01, 0.04, 0.04, 0.66)
        love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)

        if self.modal == "howto" then
            -- Same visual language as the menu and the New Game prompt:
            -- plain white words on the dark scrim, no panel.
            local columnX = TITLE_CENTER_X - 320
            local columnW = 640

            Theme.textWithFont("HOW TO PLAY", Theme.BOLD_FONT_PATH,
                columnX, 150, MENU_FONT_SIZE, { 1, 1, 1, 1 }, columnW, "center")
            Theme.text(
                "Kana first, then cards, trees and sunlight.",
                columnX,
                192,
                14,
                { 1, 1, 1, 0.68 },
                columnW,
                "center"
            )

            local steps = {
                { "1", "LEARN KANA", "Complete hiragana and katakana. The garden unlocks at 92/92." },
                { "2", "BUY CARD PACKS", "Use sunlight at the merchant to buy packs of 20 word cards." },
                { "3", "WALK AND PLANT", "Walk to a slot and plant a card from the hand." },
                { "4", "WATER AND GROW", "Start a watering session at the well. Ten stars grow a tree." },
            }

            for index, step in ipairs(steps) do
                local y = 236 + (index - 1) * 56
                Theme.textWithFont(step[1] .. "  " .. step[2], Theme.BOLD_FONT_PATH,
                    columnX, y, 17, { 1, 1, 1, 1 }, columnW, "center")
                Theme.text(
                    step[3],
                    columnX,
                    y + 22,
                    13,
                    { 1, 1, 1, 0.72 },
                    columnW,
                    "center"
                )
            end

            Theme.text(
                "Mouse or keys 1–4 to answer  ·  B opens the book  ·  Esc closes overlays",
                columnX,
                472,
                12,
                { 1, 1, 1, 0.55 },
                columnW,
                "center"
            )

            local modalButtons = self:modalButtons()
            local hovered = nil
            for index, modalButton in ipairs(modalButtons) do
                if Util.pointInRect(self.mx, self.my,
                        modalButton.x, modalButton.y, modalButton.w, modalButton.h) then
                    hovered = index
                end
            end
            for index, modalButton in ipairs(modalButtons) do
                local focus = hovered == index
                    or (not hovered and index == (self.modalSelected or 1))
                drawMenuWord(modalButton, focus and 1 or 0, false, self.time)
            end
        elseif self.modal == "newgame" then
            Theme.textWithFont("ARE YOU SURE?", Theme.BOLD_FONT_PATH,
                TITLE_CENTER_X - 300, 324, MENU_FONT_SIZE,
                { 1, 1, 1, 1 }, 600, "center")

            local modalButtons = self:modalButtons()
            local hovered = nil
            for index, modalButton in ipairs(modalButtons) do
                if Util.pointInRect(self.mx, self.my,
                        modalButton.x, modalButton.y, modalButton.w, modalButton.h) then
                    hovered = index
                end
            end
            for index, modalButton in ipairs(modalButtons) do
                local focus = hovered == index
                    or (not hovered and index == (self.modalSelected or 1))
                drawMenuWord(modalButton, focus and 1 or 0, false, self.time)
            end
        end
    end

    Theme.setMode(previousMode)
end

return Menu
