local Theme = require("src.theme")
local Util = require("src.util")
local WindowSettings = require("src.window_settings")
local Cards = require("src.cards")
local FarmModel = require("src.farm")
local Save = require("src.save")
local Dictionary = require("src.dictionary")
local Audio = require("src.audio")
local CharacterStyle = require("src.character_style")
local PracticeFonts = require("src.practice_fonts")
local Mood = require("src.mood")
local FarmArt = require("src.ui.farm_art")
local CardView = require("src.ui.card_view")
local Particles = require("src.data.particles")

local Book = {
    isOpen = false,
    page = "home",
    deckId = "N5",
    selectedSerial = nil,
    flap = 0,
    flip = 0,
    flipTarget = 0,
    time = 0,
    mx = -100,
    my = -100,
    scrollCards = 0,
    scrollGrammar = 0,
    confirmReset = false,
    notice = nil,
    noticeTimer = 0,
    charPopup = false,
    flipActive = false,
    flipDirection = 1,
    flipProgress = 0,
    flipDuration = 0.58,
}

-- The new book art is drawn from a 2300x1500 illustration. Everything is
-- scaled by the same factor so the page-turn frames line up perfectly with
-- the static book background.
local ART_SCALE = 0.52
local ART_X = 34
local ART_Y = 0

local function ax(value)
    return ART_X + value * ART_SCALE
end

local function ay(value)
    return ART_Y + value * ART_SCALE
end

local function as(value)
    return value * ART_SCALE
end

local function assetRect(x, y, w, h, pad)
    pad = pad or 0
    return { ax(x) - pad, ay(y) - pad, as(w) + pad * 2, as(h) + pad * 2 }
end

local function isInside(rect, x, y)
    if rect.x then
        return Util.pointInRect(x, y, rect.x, rect.y, rect.w, rect.h)
    end
    return Util.pointInRect(x, y, rect[1], rect[2], rect[3], rect[4])
end

-- The brown book illustration is its own fixed theme: paper, ink and controls
-- keep these colours in either global UI theme.
local PAPER_LIGHT = { 244 / 255, 232 / 255, 203 / 255, 1 }
local CARD_EDGE_HOT = { 158 / 255, 178 / 255, 109 / 255, 1 }
local INK = { 71 / 255, 62 / 255, 37 / 255, 1 }
local INK_SOFT = { 113 / 255, 93 / 255, 67 / 255, 1 }
local INK_FAINT = { 153 / 255, 133 / 255, 97 / 255, 1 }
local ICON_TAN = { 169 / 255, 145 / 255, 109 / 255, 1 }
local ICON_TAN_HOT = { 188 / 255, 161 / 255, 121 / 255, 1 }
local RED = { 221 / 255, 46 / 255, 33 / 255, 1 }
local WHITE = { 252 / 255, 250 / 255, 250 / 255, 1 }

local ASSETS = {
    book = "assets/book/book.png",
    home = "assets/book/book_home/book_0000s_0000s_0000_home.png",
    statistics = "assets/book/book_home/book_0000s_0000s_0001_statistics.png",
    gear = "assets/book/book_home/book_0000s_0000s_0003_gear.png",
    cards = "assets/book/book_home/book_0000s_0000s_0004_boosts.png",
    arrowLeft = "assets/book/book_home/book_0000s_0000s_0009_seta-esquerda.png",
    arrowRight = "assets/book/book_home/book_0000s_0000s_0011_seta-direita.png",
    diamond = "assets/book/book_0000s_0002s_0002_button.png",
    diamondFill = "assets/book/book_0000s_0002s_0002_button_fill.png",
}

-- Some of the UI exports carry a large transparent margin. These are the
-- visible fractions of the image (x, y, width, height) so icons keep the same
-- size no matter what resolution the art is exported at.
local ART_TRIM = {
    gear = { 0.092, 0.076, 0.830, 0.871 },
    cards = { 0.199, 0.192, 0.602, 0.616 },
    diamond = { 0.093, 0.090, 0.821, 0.821 },
    diamondFill = { 0.093, 0.090, 0.821, 0.821 },
}


local FRAMES = {
    "assets/book/fram1.png",
    "assets/book/frame2.png",
    "assets/book/frame3.png",
    "assets/book/frame4.png",
    "assets/book/frame5.png",
    "assets/book/frame6.png",
}

local LEFT_SETTINGS = { "romaji", "sfx", "kanji", "planting", "answer" }
local RIGHT_SETTINGS = { "background", "font", "window", "fullscreen", "music" }
-- Both pages share the same evenly spaced row grid, so the options line up
-- across the open spread.
local LEFT_ROW_TOPS = { 464, 557, 650, 743, 836 }
local RIGHT_ROW_TOPS = { 464, 557, 650, 743, 836 }
local SETTINGS_VALUE_OFFSET = 8
local SETTINGS_DIAMOND_OFFSET = -11
local SETTINGS_DIAMOND_SIZE = 67
local RIGHT_VALUE_X = 1230
local RIGHT_VALUE_W = 200
local RIGHT_VALUE_CENTER = RIGHT_VALUE_X + RIGHT_VALUE_W / 2
local HOVER_ZOOM = 1.10

local PAGE_TO_TAB = {
    home = 1,
    grammar = 2,
    stats = 3,
    cards = 4,
    settings = 5,
}

local CARD_STEP_X = as(224)
local CARD_STEP_Y = as(344)
local CARD_W = as(183)
local CARD_H = as(306)
local CARD_X = ax(1245)
local CARD_Y = ay(330)
local CARD_VIEW = {
    x = ax(1180),
    y = ay(315),
    w = as(790),
    h = as(980),
}
-- The grid is clipped just above the book's bottom border. Keep the top at
-- ay(315) so scrolling rows stay clear of the deck tabs and chrome, and trim
-- only the bottom so cards never paint over the page footer.
local CARDS_VIEW = {
    x = ax(1180),
    y = ay(315),
    w = as(790),
    h = as(940),
}

local POPUP = { x = 330, y = 185, w = 620, h = 350 }

local imageCache = {}

local function image(path)
    if imageCache[path] == nil then
        local ok, loaded = pcall(love.graphics.newImage, path)
        if ok and loaded then
            loaded:setFilter("linear", "linear")
            imageCache[path] = loaded
        else
            imageCache[path] = false
        end
    end
    return imageCache[path] or nil
end

local function drawPath(path, x, y, w, h, alpha)
    local loaded = image(path)
    if not loaded then
        return
    end
    love.graphics.setColor(1, 1, 1, alpha or 1)
    love.graphics.draw(loaded, x, y, 0, w / loaded:getWidth(), h / loaded:getHeight())
end

local function drawArt(key, x, y, w, h, alpha)
    drawPath(ASSETS[key], x, y, w, h, alpha)
end

local quadCache = {}

local function drawArtRect(key, x, y, w, h, alpha)
    local loaded = image(ASSETS[key])
    if not loaded then
        return
    end
    local trim = ART_TRIM[key]
    love.graphics.setColor(1, 1, 1, alpha or 1)
    if trim then
        if not quadCache[key] then
            local imageW, imageH = loaded:getDimensions()
            local sx = math.floor(trim[1] * imageW + 0.5)
            local sy = math.floor(trim[2] * imageH + 0.5)
            local sw = math.floor(trim[3] * imageW + 0.5)
            local sh = math.floor(trim[4] * imageH + 0.5)
            quadCache[key] = {
                quad = love.graphics.newQuad(sx, sy, sw, sh, imageW, imageH),
                w = sw,
                h = sh,
            }
        end
        local entry = quadCache[key]
        love.graphics.draw(loaded, entry.quad, x, y, 0, w / entry.w, h / entry.h)
    else
        local imageW, imageH = loaded:getDimensions()
        love.graphics.draw(loaded, x, y, 0, w / imageW, h / imageH)
    end
end

-- Draws one of the exported UI pieces at a target size measured in mock-up
-- pixels, so the visual size stays independent of the PNG resolution. An
-- optional zoom scales the art around its center, which keeps hover feedback
-- in place without shifting the surrounding layout.
local function drawArtFit(key, assetX, assetY, assetW, assetH, alpha, zoom)
    zoom = zoom or 1
    local width = as(assetW) * zoom
    local height = as(assetH) * zoom
    local x = ax(assetX + assetW / 2) - width / 2
    local y = ay(assetY + assetH / 2) - height / 2
    drawArtRect(key, x, y, width, height, alpha)
end

local BARGE_STRETCH = 1.4

local function barge(text, x, y, size, color, width, align)
    love.graphics.setFont(Theme.bargeFont(size))
    Theme.setColor(color)
    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.scale(BARGE_STRETCH, 1)
    if width then
        love.graphics.printf(text, 0, 0, width / BARGE_STRETCH, align or "left")
    else
        love.graphics.print(text, 0, 0)
    end
    love.graphics.pop()
end

local function bargeCenter(text, assetCenterX, assetTop, size, color)
    local width = as(620)
    barge(text, ax(assetCenterX) - width / 2, ay(assetTop), size, color, width, "center")
end

local function bold(text, x, y, size, color, width, align)
    Theme.text(text, x, y, size, color, width, align)
end

local function fittedSize(text, path, size, maxWidth, minSize)
    size = math.floor(size)
    while size > minSize and Theme.measureWithFont(text or "", path, size) > maxWidth do
        size = size - 1
    end
    return size
end

local function hexColor(value, fallback)
    if type(value) ~= "string" or #value ~= 7 or value:sub(1, 1) ~= "#" then
        return fallback or Theme.colors.teal
    end
    return {
        tonumber(value:sub(2, 3), 16) / 255,
        tonumber(value:sub(4, 5), 16) / 255,
        tonumber(value:sub(6, 7), 16) / 255,
        1,
    }
end

local function deckAccent(deck)
    return Theme.dark and Theme.colors.inkSoft or Theme.colors.ink
end

local function deckEntries(self)
    return Cards.deckEntries(self.save, self.deckId)
end

local function currentDeck(self)
    return Cards.deck(self.deckId)
end

local function cardsMaxScroll(self)
    local rows = math.ceil(#deckEntries(self) / 3)
    if rows <= 0 then
        return 0
    end
    local contentBottom = CARD_Y + (rows - 1) * CARD_STEP_Y + CARD_H
    return math.max(0, contentBottom - (CARDS_VIEW.y + CARDS_VIEW.h))
end

local function cardAt(self, x, y)
    if x < CARDS_VIEW.x or x > CARDS_VIEW.x + CARDS_VIEW.w
        or y < CARDS_VIEW.y or y > CARDS_VIEW.y + CARDS_VIEW.h then
        return nil
    end
    local col = math.floor((x - CARD_X) / CARD_STEP_X)
    local row = math.floor((y - (CARD_Y - self.scrollCards)) / CARD_STEP_Y)
    if col < 0 or col > 2 or row < 0 then
        return nil
    end
    local cellX = CARD_X + col * CARD_STEP_X
    local cellY = CARD_Y + row * CARD_STEP_Y - self.scrollCards
    if x > cellX + CARD_W or y > cellY + CARD_H then
        return nil
    end
    local index = row * 3 + col + 1
    return deckEntries(self)[index], index
end

local function featuredEntry(self)
    local entries = deckEntries(self)
    if self.hoverEntry then
        return self.hoverEntry
    end
    if self.selectedSerial then
        for _, entry in ipairs(entries) do
            if entry.card and entry.card.serial == self.selectedSerial then
                return entry
            end
        end
    end
    for _, entry in ipairs(entries) do
        if entry.owned then
            return entry
        end
    end
    return entries[1]
end

-- The left page previews whichever card is under the pointer. Clicking is no
-- longer required to read a card's sentence and translation.
local function updateCardHover(self)
    if not self.isOpen or self.page ~= "cards" or self.charPopup then
        self.hoverEntry = nil
        return
    end
    local entry = cardAt(self, self.mx, self.my)
    self.hoverEntry = entry
end

function Book:open(save, options)
    self.save = save
    Cards.invalidate(save)
    Theme.setMode(save.settings and save.settings.studyBackground)
    self.options = options or {}
    self.onReset = self.options.onReset
    self.isOpen = true
    self.page = self.options.page or "home"
    self.tab = PAGE_TO_TAB[self.page] or 1
    self.deckId = "N5"
    self.selectedSerial = nil
    self.hoverEntry = nil
    self.flip = 0
    self.flipTarget = 0
    self.scrollCards = 0
    self.scrollGrammar = 0
    self.confirmReset = false
    self.notice = nil
    self.noticeTimer = 0
    self.charPopup = false
    self.flipActive = false
    self.flipProgress = 0
    self.time = 0
    self.mx = -100
    self.my = -100
end

function Book:close()
    self.isOpen = false
    self.charPopup = false
    self.flipActive = false
end

function Book:showNotice(text)
    self.notice = text
    self.noticeTimer = 3
end

function Book:gotoPage(page)
    self.noticeTimer = 0
    self.page = page
    self.tab = PAGE_TO_TAB[page] or 1
    self.selectedSerial = nil
    self.hoverEntry = nil
    self.flipActive = false
    self.flipProgress = 0
    self.confirmReset = false
    if page ~= "home" then
        self.notice = nil
    end
    if page == "cards" then
        self.scrollCards = 0
    end
end

function Book:setTab(tab)
    local pages = { "home", "grammar", "stats", "cards", "settings" }
    self:gotoPage(pages[tab] or "home")
end

-- The page-turn frames are an overlay: navigate immediately, then play the
-- six-frame flip on top. Normal playback turns a right page to the left;
-- reversed playback turns a left page back to the right.
function Book:startFlip(direction, action)
    direction = direction and direction < 0 and -1 or 1
    if action then
        action()
    end
    self.flipActive = true
    self.flipDirection = direction
    self.flipProgress = 0
end

function Book:update(dt)
    if not self.isOpen then
        return
    end
    self.time = self.time + dt

    local speed = math.min(1, dt * 9)
    self.flip = self.flip + (self.flipTarget - self.flip) * speed
    if math.abs(self.flip - self.flipTarget) < 0.002 then
        self.flip = self.flipTarget
    end

    if self.flipActive then
        self.flipProgress = self.flipProgress + dt / self.flipDuration
        if self.flipProgress >= 1 then
            self.flipProgress = 1
            self.flipActive = false
        end
    end

    if self.notice then
        self.noticeTimer = self.noticeTimer - dt
        if self.noticeTimer <= 0 then
            self.notice = nil
        end
    end

    updateCardHover(self)
end

function Book:toggleRomaji()
    self.save.settings.romaji = not self.save.settings.romaji
    Save.write(self.save)
end

function Book:toggleSound()
    self.save.settings.sfx = not self.save.settings.sfx
    Save.write(self.save)
end

function Book:toggleMusic()
    self.save.settings.music = not (self.save.settings.music ~= false)
    Audio.setMusicEnabled(self.save.settings.music)
    Save.write(self.save)
end

function Book:toggleFullscreen()
    WindowSettings.toggleFullscreen()
end

function Book:resetProgress()
    if not self.confirmReset then
        self.confirmReset = true
        return
    end
    local newSave = Save.reset()
    Mood.clear()
    Audio.setMusicEnabled(newSave.settings.music)
    Theme.setMode(newSave.settings.studyBackground)
    self.save = newSave
    self.confirmReset = false
    self.selectedSerial = nil
    self.scrollCards = 0
    self.scrollGrammar = 0
    if self.onReset then
        self.onReset(newSave)
    end
end

function Book:cycleCharacterColor(direction)
    local colors = CharacterStyle.COLORS
    local index = 1
    for i, color in ipairs(colors) do
        if color.id == self.save.settings.characterColor then
            index = i
            break
        end
    end
    index = ((index - 1 + direction) % #colors) + 1
    self.save.settings.characterColor = colors[index].id
    Save.write(self.save)
    Audio.play("click", self.save.settings)
end

function Book:setCharacterColor(id)
    if not CharacterStyle.isValidColor(id) then
        return
    end
    self.save.settings.characterColor = id
    Save.write(self.save)
    self.charPopup = false
    Audio.play("click", self.save.settings)
end

function Book:selectedEntry()
    if not self.selectedSerial then
        return nil
    end
    for _, entry in ipairs(deckEntries(self)) do
        if entry.card and entry.card.serial == self.selectedSerial then
            return entry
        end
    end
    return nil
end

function Book:flipCard()
    self.flipTarget = self.flipTarget > 0.5 and 0 or 1
end

function Book:settingsRows()
    local rows = {}
    for index, id in ipairs(LEFT_SETTINGS) do
        rows[#rows + 1] = {
            id = id,
            x = ax(390),
            y = ay(LEFT_ROW_TOPS[index] - 22),
            w = as(620),
            h = as(92),
        }
    end
    for index, id in ipairs(RIGHT_SETTINGS) do
        rows[#rows + 1] = {
            id = id,
            x = ax(1230),
            y = ay(RIGHT_ROW_TOPS[index] - 22),
            w = as(760),
            h = as(92),
        }
    end
    rows[#rows + 1] = {
        id = "reset",
        x = ax(1450),
        y = ay(1000),
        w = as(470),
        h = as(80),
    }
    return rows
end

local function settingValue(self, id)
    local settings = self.save.settings
    if id == "romaji" or id == "sfx" or id == "kanji" or id == "fullscreen" or id == "music" then
        -- These rows use the filled/outlined diamond as their state indicator.
        return ""
    elseif id == "planting" then
        return self.save.farm.plantingMode == "auto" and "AUTO" or "MANUAL"
    elseif id == "answer" then
        return settings.answerMode == "typing" and "TYPING" or "CHOOSING"
    elseif id == "background" then
        return settings.studyBackground == "dark" and "BLACK" or "WHITE"
    elseif id == "font" then
        return PracticeFonts.get(settings.practiceFont).short
    elseif id == "window" then
        local label = WindowSettings.label():upper():gsub("×", "X")
        return label
    elseif id == "reset" then
        return self.confirmReset and "CLICK AGAIN" or "RESET"
    end
    return ""
end

local function activateSetting(self, id)
    if id == "romaji" then
        self:toggleRomaji()
    elseif id == "sfx" then
        self:toggleSound()
    elseif id == "music" then
        self:toggleMusic()
    elseif id == "kanji" then
        if (self.save.settings.kanji or "after_half") == "hidden" then
            self.save.settings.kanji = "after_half"
        else
            self.save.settings.kanji = "hidden"
        end
        Save.write(self.save)
    elseif id == "planting" then
        FarmModel.setPlantingMode(self.save,
            self.save.farm.plantingMode == "auto" and "manual" or "auto")
        if self.save.farm.plantingMode == "auto" then
            FarmModel.autoPlantAll(self.save)
        end
        Save.write(self.save)
    elseif id == "answer" then
        self.save.settings.answerMode = self.save.settings.answerMode == "typing" and "choosing" or "typing"
        Save.write(self.save)
    elseif id == "background" then
        self.save.settings.studyBackground = self.save.settings.studyBackground == "dark" and "light" or "dark"
        Theme.setMode(self.save.settings.studyBackground)
        Save.write(self.save)
    elseif id == "font" then
        self.save.settings.practiceFont = PracticeFonts.next(self.save.settings.practiceFont)
        Save.write(self.save)
    elseif id == "window" then
        local presets = WindowSettings.PRESETS
        local width, height = WindowSettings.getSize()
        local index = 1
        for i, preset in ipairs(presets) do
            if preset.width == width and preset.height == height then
                index = i
                break
            end
        end
        index = (index % #presets) + 1
        WindowSettings.setSize(presets[index].width, presets[index].height)
    elseif id == "fullscreen" then
        self:toggleFullscreen()
    elseif id == "reset" then
        self:resetProgress()
    end
end

local function navigate(self, page, direction)
    self:startFlip(direction or 1, function()
        self.page = page
        self.tab = PAGE_TO_TAB[page] or 1
        self.selectedSerial = nil
        self.hoverEntry = nil
        self.confirmReset = false
        self.notice = nil
        self.noticeTimer = 0
        if page == "cards" then
            self.scrollCards = 0
        end
    end)
end

local function selectDeck(self, deckId, direction)
    if deckId == self.deckId then
        return
    end
    self:startFlip(direction or 1, function()
        self.deckId = deckId
        self.selectedSerial = nil
        self.hoverEntry = nil
        self.scrollCards = 0
    end)
end

local function deckIndex(deckId)
    for index, deck in ipairs(Cards.decks()) do
        if deck.id == deckId then
            return index
        end
    end
    return 1
end

local function moveDeck(self, delta)
    local decks = Cards.decks()
    local index = deckIndex(self.deckId) + delta
    if index < 1 or index > #decks then
        return
    end
    selectDeck(self, decks[index].id, delta > 0 and 1 or -1)
end

local function homeRects()
    return {
        home = assetRect(1810, 264, 80, 52, 7),
        cards = { ax(535), ay(275), as(355), as(430) },
        stats = { ax(555), ay(785), as(390), as(315) },
        gear = { ax(1440), ay(325), as(320), as(305) },
        character = { ax(1385), ay(715), as(430), as(330) },
        arrowLeft = { ax(1238), ay(955), as(195), as(175) },
        arrowRight = { ax(1768), ay(755), as(175), as(165) },
    }
end

local function cardsRects()
    local rects = {
        home = assetRect(546, 258, 80, 52, 7),
        back = { ax(400), ay(230), as(200), as(110) },
        arrowRight = { ax(1800), ay(230), as(200), as(100) },
    }
    for index, deck in ipairs(Cards.decks()) do
        rects[deck.id] = { ax(426 + (index - 1) * 120), ay(342), as(105), as(85) }
    end
    return rects
end

local function settingsRects()
    return {
        home = assetRect(1810, 264, 80, 52, 7),
        back = { ax(400), ay(230), as(200), as(110) },
    }
end

local function grammarRects()
    return {
        home = assetRect(1810, 264, 80, 52, 7),
        back = { ax(400), ay(238), as(210), as(170) },
    }
end

local function statsRects()
    return {
        home = assetRect(1810, 264, 80, 52, 7),
        back = { ax(400), ay(238), as(210), as(170) },
    }
end

local function characterPopupCells()
    local cellW = 104
    local gap = 10
    local total = #CharacterStyle.COLORS * cellW + (#CharacterStyle.COLORS - 1) * gap
    local startX = POPUP.x + (POPUP.w - total) / 2
    local cells = {}
    for index = 1, #CharacterStyle.COLORS do
        cells[index] = {
            x = startX + (index - 1) * (cellW + gap),
            y = POPUP.y + 112,
            w = cellW,
            h = 168,
        }
    end
    return cells, { x = POPUP.x + POPUP.w - 42, y = POPUP.y + 12, w = 30, h = 30 }
end

function Book:mousepressed(x, y, button)
    if not self.isOpen or button ~= 1 then
        return
    end

    if self.charPopup then
        local cells, close = characterPopupCells()
        for index, cell in ipairs(cells) do
            if isInside(cell, x, y) then
                self:setCharacterColor(CharacterStyle.COLORS[index].id)
                return
            end
        end
        if isInside(close, x, y) then
            self.charPopup = false
            Audio.play("click", self.save.settings)
            return
        end
        if not isInside({ POPUP.x, POPUP.y, POPUP.w, POPUP.h }, x, y) then
            self.charPopup = false
        end
        return
    end

    local inside = Util.pointInRect(x, y, 185, 75, 910, 640)
    if not inside then
        self:close()
        return
    end

    Audio.play("click", self.save.settings)

    if self.page == "home" then
        local rects = homeRects()
        if isInside(rects.home, x, y) then
            self:close()
            return
        end
        if isInside(rects.arrowLeft, x, y) then
            self:cycleCharacterColor(-1)
            return
        end
        if isInside(rects.arrowRight, x, y) then
            self:cycleCharacterColor(1)
            return
        end
        if isInside(rects.character, x, y) then
            self.charPopup = true
            return
        end
        if isInside(rects.gear, x, y) then
            navigate(self, "settings", 1)
            return
        end
        if isInside(rects.cards, x, y) then
            navigate(self, "cards", 1)
            return
        end
        if isInside(rects.stats, x, y) then
            navigate(self, "stats", 1)
            return
        end
        return
    end

    if self.page == "settings" then
        local rects = settingsRects()
        if isInside(rects.home, x, y) then
            self:close()
            return
        end
        if isInside(rects.back, x, y) then
            navigate(self, "home", -1)
            return
        end
        for _, row in ipairs(self:settingsRows()) do
            if Util.pointInRect(x, y, row.x, row.y, row.w, row.h) then
                activateSetting(self, row.id)
                return
            end
        end
        return
    end

    if self.page == "cards" then
        local rects = cardsRects()
        if isInside(rects.home, x, y) then
            self:close()
            return
        end
        if isInside(rects.back, x, y) then
            if deckIndex(self.deckId) <= 1 then
                navigate(self, "home", -1)
            else
                moveDeck(self, -1)
            end
            return
        end
        if self.deckId ~= "N1" and isInside(rects.arrowRight, x, y) then
            moveDeck(self, 1)
            return
        end
        for _, deck in ipairs(Cards.decks()) do
            local rect = rects[deck.id]
            if rect and isInside(rect, x, y) then
                selectDeck(self, deck.id, deckIndex(deck.id) >= deckIndex(self.deckId) and 1 or -1)
                return
            end
        end
        return
    end

    if self.page == "grammar" then
        local rects = grammarRects()
        if isInside(rects.home, x, y) then
            self:close()
            return
        end
        if isInside(rects.back, x, y) then
            navigate(self, "home", -1)
            return
        end
    end

    if self.page == "stats" then
        local rects = statsRects()
        if isInside(rects.home, x, y) then
            self:close()
            return
        end
        if isInside(rects.back, x, y) then
            navigate(self, "home", -1)
            return
        end
    end
end

function Book:mousemoved(x, y)
    self.mx = x
    self.my = y
    updateCardHover(self)
end

function Book:wheelmoved(dx, dy)
    if not self.isOpen or self.charPopup then
        return
    end
    if self.page == "cards" then
        if Util.pointInRect(self.mx, self.my, CARDS_VIEW.x, CARDS_VIEW.y, CARDS_VIEW.w, CARDS_VIEW.h) then
            self.scrollCards = Util.clamp(self.scrollCards - dy * 58, 0, cardsMaxScroll(self))
            updateCardHover(self)
        end
    elseif self.page == "grammar" then
        if Util.pointInRect(self.mx, self.my, CARD_VIEW.x, CARD_VIEW.y, CARD_VIEW.w, CARD_VIEW.h) then
            local total = #Dictionary.grammar * as(280)
            local maxScroll = math.max(0, total - CARD_VIEW.h)
            self.scrollGrammar = Util.clamp(self.scrollGrammar - dy * 52, 0, maxScroll)
        end
    end
end

function Book:keypressed(key)
    if not self.isOpen then
        return
    end
    if self.charPopup then
        if key == "escape" or key == "b" then
            self.charPopup = false
        elseif key == "1" or key == "2" or key == "3" or key == "4" or key == "5" then
            local index = tonumber(key)
            local color = CharacterStyle.COLORS[index]
            if color then
                self:setCharacterColor(color.id)
            end
        end
        return
    end

    if key == "escape" or key == "b" then
        Audio.play("click", self.save.settings)
        self:close()
        return
    end

    if self.page == "cards" then
        if key == "right" or key == "down" then
            moveDeck(self, 1)
        elseif key == "left" or key == "up" then
            if deckIndex(self.deckId) <= 1 then
                navigate(self, "home", -1)
            else
                moveDeck(self, -1)
            end
        end
    elseif self.page == "settings" or self.page == "grammar" or self.page == "stats" then
        if key == "left" then
            navigate(self, "home", -1)
        end
    end
end

local function drawCardScrollbar(self)
    local maxScroll = cardsMaxScroll(self)
    if maxScroll <= 0 then
        return
    end
    local x = ax(1917)
    local y = CARDS_VIEW.y
    local height = CARDS_VIEW.h
    love.graphics.setColor(INK_SOFT[1], INK_SOFT[2], INK_SOFT[3], 0.20)
    love.graphics.rectangle("fill", x, y, 6, height, 3, 3)
    local ratio = CARDS_VIEW.h / (CARDS_VIEW.h + maxScroll)
    local thumbHeight = math.max(34, height * ratio)
    local travel = height - thumbHeight
    local thumbY = y + travel * (self.scrollCards / maxScroll)
    love.graphics.setColor(INK[1], INK[2], INK[3], 0.48)
    love.graphics.rectangle("fill", x, thumbY, 6, thumbHeight, 3, 3)
end

local function drawDiamond(assetX, assetY, active)
    drawArtFit(active and "diamondFill" or "diamond", assetX, assetY,
        SETTINGS_DIAMOND_SIZE, SETTINGS_DIAMOND_SIZE)
end

local function drawHome(self)
    local rects = homeRects()
    local cardsHover = isInside(rects.cards, self.mx, self.my)
    local statsHover = isInside(rects.stats, self.mx, self.my)
    local gearHover = isInside(rects.gear, self.mx, self.my)
    local homeHover = isInside(rects.home, self.mx, self.my)
    local leftHover = isInside(rects.arrowLeft, self.mx, self.my)
    local rightHover = isInside(rects.arrowRight, self.mx, self.my)
    local characterHover = isInside(rects.character, self.mx, self.my)

    drawArtFit("cards", 576, 299, 274, 288, 1, cardsHover and HOVER_ZOOM or 1)
    bargeCenter("CARDS", 702, 611, 20, INK)

    drawArtFit("statistics", 591, 810, 321, 189, 1, statsHover and HOVER_ZOOM or 1)
    bargeCenter("STATISTICS", 746, 1021, 20, INK)

    drawArtFit("gear", 1502, 357, 177, 187, 1, gearHover and HOVER_ZOOM or 1)
    bargeCenter("SETTINGS", 1570, 578, 20, INK)

    local selected = CharacterStyle.color(self.save.settings.characterColor)
    FarmArt.drawStaticCharacter(ax(1597.5), ay(1005), self.time, 1, selected.id, "idle",
        2.45 * (characterHover and 1.04 or 1))

    drawArtFit("arrowLeft", 1259, 980, 142, 122,
        leftHover and 1 or 0.88, leftHover and 1.10 or 1)
    drawArtFit("arrowRight", 1789, 781, 126, 108,
        rightHover and 1 or 0.88, rightHover and 1.10 or 1)

    drawArtFit("home", 1810, 264, 80, 52,
        homeHover and 1 or 0.92, homeHover and 1.15 or 1)
end

local function drawSettingsChrome(self, rects)
    local backHover = isInside(rects.back, self.mx, self.my)
    local homeHover = isInside(rects.home, self.mx, self.my)
    drawArtFit("arrowLeft", 425, 253, 79, 69,
        backHover and 1 or 0.90, backHover and 1.12 or 1)
    drawArtFit("home", 1810, 264, 80, 52,
        homeHover and 1 or 0.92, homeHover and 1.15 or 1)
end

local function drawSettings(self)
    local rects = settingsRects()
    drawSettingsChrome(self, rects)

    local labels = {
        "SHOW ROMANJI",
        "SOUND EFFECT",
        "KANJI DISPLAY",
        "PLANTING MODE",
        "ANSWER MODE",
    }
    for index, label in ipairs(labels) do
        local top = LEFT_ROW_TOPS[index]
        barge(label, ax(415), ay(top - 2), 20, INK)
    end

    local active = {
        self.save.settings.romaji == true,
        self.save.settings.sfx ~= false,
        (self.save.settings.kanji or "after_half") ~= "hidden",
    }
    for index = 1, 3 do
        drawDiamond(927, LEFT_ROW_TOPS[index] + SETTINGS_DIAMOND_OFFSET, active[index])
    end

    bold(settingValue(self, "planting"), ax(906),
        ay(LEFT_ROW_TOPS[4] + SETTINGS_VALUE_OFFSET), 10, INK_SOFT, as(110), "center")
    bold(settingValue(self, "answer"), ax(906),
        ay(LEFT_ROW_TOPS[5] + SETTINGS_VALUE_OFFSET), 10, INK_SOFT, as(110), "center")

    local rightRows = {
        { id = "background", label = "THEME" },
        { id = "font", label = "FONT" },
        { id = "window", label = "WINDOW SIZE" },
        { id = "fullscreen", label = "FULLSCREEN" },
        { id = "music", label = "MUSIC" },
    }
    for index, row in ipairs(rightRows) do
        local top = RIGHT_ROW_TOPS[index]
        if row.id ~= "fullscreen" and row.id ~= "music" then
            bold(settingValue(self, row.id), ax(RIGHT_VALUE_X),
                ay(top + SETTINGS_VALUE_OFFSET), 10, INK_SOFT, as(RIGHT_VALUE_W), "center")
        end
        barge(row.label, ax(1571), ay(top - 2), 20, INK)
    end

    drawDiamond(RIGHT_VALUE_CENTER - SETTINGS_DIAMOND_SIZE / 2,
        RIGHT_ROW_TOPS[4] + SETTINGS_DIAMOND_OFFSET, WindowSettings.isFullscreen())
    drawDiamond(RIGHT_VALUE_CENTER - SETTINGS_DIAMOND_SIZE / 2,
        RIGHT_ROW_TOPS[5] + SETTINGS_DIAMOND_OFFSET, self.save.settings.music ~= false)

    barge(self.confirmReset and "CLICK AGAIN" or "RESET PROGRESS",
        ax(1690) - 180, ay(1015), 21, RED, 360, "center")

    if self.notice then
        bold(self.notice, 240, ay(1332), 10, Theme.colors.white, 800, "center")
    end
end

local function drawCardsChrome(self, rects)
    local backHover = isInside(rects.back, self.mx, self.my)
    local homeHover = isInside(rects.home, self.mx, self.my)
    local rightHover = self.deckId ~= "N1" and isInside(rects.arrowRight, self.mx, self.my)

    drawArtFit("arrowLeft", 425, 253, 79, 69,
        backHover and 1 or 0.90, backHover and 1.12 or 1)
    drawArtFit("home", 546, 258, 80, 52,
        homeHover and 1 or 0.92, homeHover and 1.15 or 1)
    if self.deckId ~= "N1" then
        drawArtFit("arrowRight", 1818, 235, 79, 69,
            rightHover and 1 or 0.90, rightHover and 1.12 or 1)
    end
end

local function drawDeckTabs(self, rects)
    for index, deck in ipairs(Cards.decks()) do
        local selected = deck.id == self.deckId
        local hover = isInside(rects[deck.id], self.mx, self.my)
        local color = selected and INK or (hover and ICON_TAN_HOT or ICON_TAN)
        barge(deck.id, ax(426 + (index - 1) * 120), ay(347), 30, color)
    end
end

local function drawFeaturedCard(self)
    local entry = featuredEntry(self)
    local deck = currentDeck(self)
    local centerX = ax(740)
    local width = as(700)
    local practicePath = PracticeFonts.path(self.save.settings.practiceFont)

    if not entry then
        barge("COMING SOON", centerX - width / 2, ay(560), 34, ICON_TAN, width, "center")
        bold(deck and deck.subtitle or "", centerX - width / 2, ay(690), 13, INK_SOFT, width, "center")
        return
    end

    if not entry.owned then
        barge("?", centerX - width / 2, ay(540), 76, ICON_TAN, width, "center")
        barge("NOT COLLECTED YET", centerX - width / 2, ay(720), 16, ICON_TAN, width, "center")
        bold("Find this card in a merchant deck.", centerX - width / 2, ay(790), 12, INK_SOFT, width, "center")
        return
    end

    local word = entry.word
    -- The preview mirrors the card face: the kanji is always the large word,
    -- and the kana reading sits directly below it.
    local primary = word.kanji or word.kana
    local secondary = word.kanji and word.kana or nil
    if not secondary and self.save.settings.romaji then
        secondary = word.romaji
    end

    local size = fittedSize(primary, practicePath, as(120), width, as(52))
    Theme.textWithFont(primary, practicePath, centerX - width / 2, ay(480) + (as(120) - size) / 2,
        size, INK, width, "center")

    if secondary and secondary ~= "" then
        Theme.text(secondary, centerX - width / 2, ay(655), 22, INK_SOFT, width, "center")
    end

    if word.example then
        bold(word.example.jp, centerX - width / 2, ay(770), 19, INK, width, "center")
        bold(word.example.en, centerX - width / 2, ay(850), 17, INK_SOFT, width, "center")
    else
        bold(word.english, centerX - width / 2, ay(790), 17, INK_SOFT, width, "center")
    end
end

local function drawCardTile(self, entry, x, y)
    local deck = currentDeck(self)
    local accent = deckAccent(deck)
    local selected = entry.card and entry.card.serial == self.selectedSerial
    local hover = Util.pointInRect(self.mx, self.my, x, y, CARD_W, CARD_H)
    local target = self.save.settings.starTargetWord or 10

    if entry.owned then
        CardView.draw(entry.word, entry.card, x, y, CARD_W, CARD_H, "front", {
            accent = accent,
            hover = hover,
            level = self.deckId,
            progress = entry.progress,
            target = target,
        })
    else
        CardView.drawHidden(x, y, CARD_W, CARD_H, accent, hover)
    end

    if selected then
        Theme.setColor(INK)
        love.graphics.setLineWidth(3)
        love.graphics.rectangle("line", x - 1, y - 1, CARD_W + 2, CARD_H + 2, 10, 10)
    end
end

local function drawCardGrid(self)
    love.graphics.setScissor(CARDS_VIEW.x, CARDS_VIEW.y, CARDS_VIEW.w, CARDS_VIEW.h)
    local entries = deckEntries(self)
    for index, entry in ipairs(entries) do
        local column = (index - 1) % 3
        local row = math.floor((index - 1) / 3)
        local x = CARD_X + column * CARD_STEP_X
        local y = CARD_Y + row * CARD_STEP_Y - self.scrollCards
        if y + CARD_H >= CARDS_VIEW.y and y <= CARDS_VIEW.y + CARDS_VIEW.h then
            drawCardTile(self, entry, x, y)
        end
    end
    love.graphics.setScissor()
    drawCardScrollbar(self)
end

local function drawCardModal(self)
    local entry = self:selectedEntry()
    if not entry or not entry.card then
        self.selectedSerial = nil
        return
    end

    love.graphics.setColor(0.02, 0.08, 0.08, 0.62)
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)

    local deck = currentDeck(self)
    CardView.drawFlip(entry.word, entry.card, 460, 88, 360, 480, self.flip, "front", {
        accent = deckAccent(deck),
        hover = false,
        level = deck and deck.id or self.deckId,
        progress = entry.progress,
        target = self.save.settings.starTargetWord or 10,
    })

    love.graphics.setColor(0.02, 0.06, 0.04, 0.55)
    love.graphics.rectangle("fill", 458, 580, 364, 32, 16, 16)
    bold("Click the card or press Space to flip  ·  Esc to close", 460, 590, 11,
        PAPER_LIGHT, 360, "center")
end

local function drawCards(self)
    local rects = cardsRects()
    drawCardsChrome(self, rects)
    drawDeckTabs(self, rects)
    drawFeaturedCard(self)
    drawCardGrid(self)

    if self.notice then
        bold(self.notice, 240, ay(1332), 10, Theme.colors.white, 800, "center")
    end
end

local function drawGrammar(self)
    local rects = grammarRects()
    drawSettingsChrome(self, rects)

    barge("GRAMMAR", ax(415), ay(462), 20, INK)
    local rowHeight = 66
    for index, particle in ipairs(Particles.order) do
        local column = (index - 1) % 2
        local row = math.floor((index - 1) / 2)
        local y = ay(540 + row * rowHeight)
        local x = ax(400) + column * as(350)
        love.graphics.setColor(particle.colorValue[1], particle.colorValue[2],
            particle.colorValue[3], 0.16)
        love.graphics.rectangle("fill", x, y, as(330), as(52), 8, 8)
        Theme.text(particle.glyph, x + as(20), y + 5, 16, particle.colorValue)
        bold(particle.label, x + as(90), y + as(13), 9, INK_SOFT, as(230))
    end

    local viewX = CARD_VIEW.x
    local viewY = ay(350)
    local viewW = CARD_VIEW.w
    local viewH = CARD_VIEW.h - as(20)

    love.graphics.setScissor(viewX, viewY, viewW, viewH)
    for index, note in ipairs(Dictionary.grammar) do
        local y = viewY + (index - 1) * as(280) - self.scrollGrammar
        if y + as(280) >= viewY and y <= viewY + viewH then
            love.graphics.setColor(INK_SOFT[1], INK_SOFT[2], INK_SOFT[3], 0.09)
            love.graphics.rectangle("fill", viewX, y, viewW - as(20), as(260), 12, 12)
            local particle = Particles.order[(index - 1) % #Particles.order + 1]
            Theme.setColor(particle.colorValue)
            love.graphics.rectangle("fill", viewX, y, 5, as(260), 2.5, 2.5)
            bold(note.title, viewX + as(30), y + as(20), 15, INK, viewW - as(60))
            bold(note.subtitle, viewX + as(30), y + as(56), 9, INK_SOFT, viewW - as(60))
            bold(note.body, viewX + as(30), y + as(86), 10, INK_SOFT, viewW - as(70))
            if note.examples[1] then
                bold(note.examples[1].jp, viewX + as(30), y + as(180), 11, INK, viewW - as(60))
                bold(note.examples[1].en, viewX + as(30), y + as(210), 9, INK_SOFT, viewW - as(60))
            end
        end
    end
    love.graphics.setScissor()

    local maxScroll = math.max(0, #Dictionary.grammar * as(280) - viewH)
    if maxScroll > 0 then
        local x = ax(1917)
        love.graphics.setColor(INK_SOFT[1], INK_SOFT[2], INK_SOFT[3], 0.20)
        love.graphics.rectangle("fill", x, viewY, 6, viewH, 3, 3)
        local ratio = viewH / (viewH + maxScroll)
        local thumbHeight = math.max(34, viewH * ratio)
        local thumbY = viewY + (viewH - thumbHeight) * (self.scrollGrammar / maxScroll)
        love.graphics.setColor(INK[1], INK[2], INK[3], 0.48)
        love.graphics.rectangle("fill", x, thumbY, 6, thumbHeight, 3, 3)
    end
end

local function drawStats(self)
    local rects = statsRects()
    drawSettingsChrome(self, rects)

    local decks = Cards.decks()
    local counts, total = Cards.learnedCountsByLevel(self.save)

    -- Left page: pie chart and legend.
    barge("STATISTICS", ax(415), ay(300), 26, INK, as(620), "center")
    bold("Words learned by JLPT level.", ax(415), ay(365), 10, INK_SOFT, as(620), "center")

    local cx, cy, radius = 410, 320, 88
    love.graphics.setColor(0, 0, 0, 0.12)
    love.graphics.circle("fill", cx + 2, cy + 4, radius)
    if total > 0 then
        local angle = -math.pi / 2
        for _, deck in ipairs(decks) do
            local value = counts[deck.id] or 0
            if value > 0 then
                local sweep = value / total * math.pi * 2
                love.graphics.setColor(hexColor(deck.accent, Theme.colors.teal))
                if value == total then
                    love.graphics.circle("fill", cx, cy, radius)
                else
                    love.graphics.arc("fill", "pie", cx, cy, radius, angle, angle + sweep, 64)
                end
                angle = angle + sweep
            end
        end
    else
        love.graphics.setColor(INK_SOFT[1], INK_SOFT[2], INK_SOFT[3], 0.16)
        love.graphics.circle("fill", cx, cy, radius)
        barge("0", cx - 50, cy - 27, 40, INK_FAINT, 100, "center")
    end
    love.graphics.setColor(INK[1], INK[2], INK[3], 0.55)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", cx, cy, radius)

    local legendY = 452
    for index, deck in ipairs(decks) do
        local y = legendY + (index - 1) * 30
        local value = counts[deck.id] or 0
        local percent = total > 0 and math.floor(value / total * 100 + 0.5) or 0
        love.graphics.setColor(hexColor(deck.accent, Theme.colors.teal))
        love.graphics.rectangle("fill", 270, y + 2, 11, 11, 2, 2)
        bold(deck.id, 289, y - 1, 11, INK)
        bold(deck.title, 317, y + 1, 9, INK_SOFT, 140)
        bold(tostring(value) .. "  ·  " .. tostring(percent) .. "%",
            440, y, 10, INK_SOFT, 138, "right")
    end
    barge("TOTAL  " .. tostring(total) .. " WORDS LEARNED", 250, 600, 15, INK, 320, "center")

    -- Right page: plain bar chart with the same five JLPT levels.
    barge("WORDS PER LEVEL", ax(1230), ay(300), 26, INK, as(760), "center")
    bold("Words you have learned in each JLPT deck.",
        ax(1230), ay(365), 10, INK_SOFT, as(760), "center")

    local chartX, chartTop, chartBottom, chartW = 705, 250, 555, 340
    local maxCount = 0
    for _, deck in ipairs(decks) do
        maxCount = math.max(maxCount, counts[deck.id] or 0)
    end
    local axisMax = math.max(4, math.ceil(maxCount / 4) * 4)
    local chartHeight = chartBottom - chartTop

    for step = 0, 4 do
        local value = math.floor(axisMax * step / 4 + 0.5)
        local y = chartBottom - chartHeight * step / 4
        love.graphics.setColor(INK_SOFT[1], INK_SOFT[2], INK_SOFT[3], 0.14)
        love.graphics.setLineWidth(1)
        love.graphics.line(chartX, y, chartX + chartW, y)
        bold(tostring(value), chartX - 52, y - 7, 8, INK_FAINT, 42, "right")
    end

    local slotW = chartW / #decks
    local barW = 40
    for index, deck in ipairs(decks) do
        local value = counts[deck.id] or 0
        local barX = chartX + (index - 1) * slotW + (slotW - barW) / 2
        local barH = value / axisMax * chartHeight
        if barH > 0 then
            local corner = math.min(4, barH / 2)
            love.graphics.setColor(hexColor(deck.accent, Theme.colors.teal))
            love.graphics.rectangle("fill", barX, chartBottom - barH, barW, barH, corner, corner)
        end
        local countY = barH > 0 and chartBottom - barH - 20 or chartBottom - 20
        bold(tostring(value), barX - 6, countY, 12, barH > 0 and INK or INK_FAINT, barW + 12, "center")
        barge(deck.id, barX - 10, chartBottom + 10, 18, INK, barW + 20, "center")
        bold(deck.title, barX - 18, chartBottom + 36, 8, INK_SOFT, barW + 36, "center")
    end

    if total == 0 then
        bold("No words learned yet.", chartX, chartTop + 130, 12, INK_SOFT, chartW, "center")
    end
end

local function drawCharacterPopup(self)
    love.graphics.setColor(0.10, 0.05, 0.02, 0.50)
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)

    love.graphics.setColor(0.18, 0.10, 0.04, 0.28)
    love.graphics.rectangle("fill", POPUP.x + 5, POPUP.y + 7, POPUP.w, POPUP.h, 16, 16)
    Theme.setColor(PAPER_LIGHT)
    love.graphics.rectangle("fill", POPUP.x, POPUP.y, POPUP.w, POPUP.h, 16, 16)
    Theme.setColor(INK)
    love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", POPUP.x + 2, POPUP.y + 2, POPUP.w - 4, POPUP.h - 4, 14, 14)

    barge("CHOOSE YOUR CHARACTER", POPUP.x, POPUP.y + 22, 22, INK, POPUP.w, "center")
    bold("Click a color to change your garden spirit.", POPUP.x, POPUP.y + 62, 10,
        INK_SOFT, POPUP.w, "center")

    local cells, close = characterPopupCells()
    for index, color in ipairs(CharacterStyle.COLORS) do
        local cell = cells[index]
        local selected = self.save.settings.characterColor == color.id
        local hover = isInside(cell, self.mx, self.my)
        if selected or hover then
            Theme.setColor(selected and WHITE or Theme.withAlpha(WHITE, 0.55))
            love.graphics.rectangle("fill", cell.x, cell.y, cell.w, cell.h, 12, 12)
            Theme.setColor(selected and INK or CARD_EDGE_HOT)
            love.graphics.setLineWidth(selected and 2.5 or 1.5)
            love.graphics.rectangle("line", cell.x + 1, cell.y + 1, cell.w - 2, cell.h - 2, 11, 11)
        end
        FarmArt.drawStaticCharacter(cell.x + cell.w / 2, cell.y + 102, self.time + index,
            1, color.id, "idle", 1.05)
        bold(color.label:upper(), cell.x, cell.y + 120, 10,
            selected and INK or INK_SOFT, cell.w, "center")
    end

    if isInside(close, self.mx, self.my) then
        Theme.setColor(Theme.withAlpha(INK, 0.10))
        love.graphics.circle("fill", close.x + close.w / 2, close.y + close.h / 2, 15)
    end
    Theme.iconClose(close.x + 4, close.y + 4, close.w - 8, INK)
end

function Book:draw()
    if not self.isOpen then
        return
    end

    -- The book sprite already supplies its brown paper pages, so no themed
    -- page sheets are painted over it. The light palette keeps the embedded
    -- cards consistent while the book is open in either global theme.
    local previousMode = Theme.mode()
    Theme.setMode("light")

    love.graphics.setColor(0.05, 0.03, 0.01, 0.66)
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)

    drawArt("book", ax(0), ay(0), as(2300), as(1500))

    if self.page == "home" then
        drawHome(self)
    elseif self.page == "settings" then
        drawSettings(self)
    elseif self.page == "cards" then
        drawCards(self)
    elseif self.page == "grammar" then
        drawGrammar(self)
    elseif self.page == "stats" then
        drawStats(self)
    else
        drawHome(self)
    end

    if self.flipActive then
        local step = math.floor(self.flipProgress * 6)
        if step > 5 then
            step = 5
        end
        local frameIndex = self.flipDirection >= 0 and (step + 1) or (6 - step)
        drawPath(FRAMES[frameIndex], ax(0), ay(0), as(2300), as(1500))
    end

    if self.notice and self.page == "home" then
        bold(self.notice, 240, ay(1332), 10, Theme.colors.white, 800, "center")
    end

    if self.charPopup then
        drawCharacterPopup(self)
    end

    Theme.setMode(previousMode)
end

return Book
