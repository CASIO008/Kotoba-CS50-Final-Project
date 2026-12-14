local Theme = require("src.theme")
local Util = require("src.util")
local Audio = require("src.audio")
local Dictionary = require("src.dictionary")
local WordSearch = require("src.word_search")
local Cards = require("src.cards")
local CardView = require("src.ui.card_view")

local Review = {
    isOpen = false,
}

local SEARCH = { x = 260, y = 72, w = 860, h = 100 }
local ZOOM = { x = 151, y = 66, w = 94, h = 111 }
local RESULTS = { x = 260, y = 194, w = 860, rowH = 50, rowStart = 250, visibleRows = 8 }
local RESULTS_HEADER = 56
local RESULTS_BOTTOM_GAP = 28
local MAX_RESULTS = 24
local LABEL_SIZE = 38
local LABEL_LINE = 40
local CARD = { x = 460, y = 88, w = 360, h = 480 }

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

local ASSET_DIR = "assets/review/"
local assetCache = {}

local function asset(name)
    if assetCache[name] == nil then
        local ok, image = pcall(love.graphics.newImage, ASSET_DIR .. name)
        assetCache[name] = (ok and image) or false
    end
    return assetCache[name] or nil
end

local function drawImage(name, x, y, w, h)
    local image = asset(name)
    if not image then
        return
    end
    local imageW, imageH = image:getDimensions()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(image, x, y, 0, w / imageW, h / imageH)
end

local function fitText(text, size, maxWidth)
    local font = Theme.font(size)
    if font:getWidth(text) <= maxWidth then
        return text
    end
    local shortened = text
    while shortened ~= "" do
        shortened = Util.utf8RemoveLast(shortened)
        local candidate = shortened .. "..."
        if font:getWidth(candidate) <= maxWidth then
            return candidate
        end
    end
    return "..."
end

local OPTIONS = {
    {
        id = "kana",
        hit = { x = 142, y = 278, w = 246, h = 278 },
        center = { x = 262, y = 368 },
        back = { name = "review_0000s_0001_back_a.png", x = 158, y = 316, w = 206, h = 105 },
        word = { name = "review_0000s_0000_a.png", x = 200, y = 301, w = 122, h = 124 },
        lines = { "kana", "review" },
        labelY = 470,
    },
    {
        id = "vocab",
        hit = { x = 468, y = 276, w = 368, h = 278 },
        center = { x = 650, y = 361 },
        back = { name = "review_0002s_0001_back_vocab.png", x = 476, y = 292, w = 348, h = 137 },
        word = { name = "review_0002s_0000_vocab.png", x = 479, y = 298, w = 343, h = 126 },
        lines = { "vocab review" },
        labelY = 490,
    },
    {
        id = "grammar",
        hit = { x = 920, y = 278, w = 268, h = 278 },
        center = { x = 1055, y = 368 },
        back = { name = "review_0001s_0001_back_ka.png", x = 934, y = 316, w = 241, h = 95 },
        word = { name = "review_0001s_0000_ka.png", x = 987, y = 298, w = 165, h = 129 },
        lines = { "grammar", "review" },
        labelY = 470,
    },
}

local function optionAt(x, y)
    for _, option in ipairs(OPTIONS) do
        if Util.pointInRect(x, y, option.hit.x, option.hit.y, option.hit.w, option.hit.h) then
            return option
        end
    end
    return nil
end

local function inSearchBar(x, y)
    return Util.pointInRect(x, y, SEARCH.x, SEARCH.y, SEARCH.w, SEARCH.h)
        or Util.pointInRect(x, y, ZOOM.x, ZOOM.y, ZOOM.w, ZOOM.h)
end

function Review:open(save, callbacks)
    self.save = save
    self.callbacks = callbacks or {}
    self.isOpen = true
    self.mx = -100
    self.my = -100
    self.time = 0
    self.query = ""
    self.results = {}
    self.searchActive = false
    self.caretTime = 0
    self.scroll = 0
    self.hover = {}
    self.cardWord = nil
    self.card = nil
    self.cardProgress = nil
    self.cardAccent = Theme.colors.teal
    self.cardLevel = "N5"
    self.flip = 0
    self.flipTarget = 0
    for _, option in ipairs(OPTIONS) do
        self.hover[option.id] = 0
    end
    if love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(true)
    end
end

function Review:close()
    self.isOpen = false
    self:closeCard()
    if love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(false)
    end
end

function Review:openCard(word)
    if not word then
        return
    end
    local deckId = Cards.deckForWordId(word.id)
    local deck = Cards.deck(deckId)
    Cards.ensure(self.save)
    self.cardWord = word
    self.card = Cards.cardForWord(self.save, word.id)
    self.cardProgress = self.card and Cards.progressForCard(self.save, self.card) or nil
    self.cardLevel = deck and deck.id or "N5"
    self.cardAccent = hexColor(deck and deck.accent, Theme.categoryColor(word.category))
    self.flip = 0
    self.flipTarget = 0
    Audio.play("click", self.save.settings)
end

function Review:closeCard()
    self.cardWord = nil
    self.card = nil
    self.cardProgress = nil
    self.flip = 0
    self.flipTarget = 0
end

function Review:flipCard()
    self.flipTarget = self.flipTarget > 0.5 and 0 or 1
end

function Review:updateSearch()
    self.results = WordSearch.search(self.query or "", Dictionary.words, MAX_RESULTS)
    self.scroll = 0
end

local function resultsVisibleRows(count)
    return math.min(count, RESULTS.visibleRows)
end

local function resultsPanelHeight(count)
    if count == 0 then
        return 300
    end
    return RESULTS_HEADER + resultsVisibleRows(count) * RESULTS.rowH + RESULTS_BOTTOM_GAP
end

local function maxResultsScroll(count)
    return math.max(0, (count - RESULTS.visibleRows) * RESULTS.rowH)
end

function Review:scrollBy(amount)
    self.scroll = Util.clamp((self.scroll or 0) + amount, 0, maxResultsScroll(#self.results))
end

function Review:wheelmoved(dx, dy)
    if not self.isOpen or self.cardWord or self.query == "" then
        return
    end
    self:scrollBy(-dy * RESULTS.rowH)
end

function Review:action(id)
    local callback = self.callbacks[id]
    local wasOpen = self.isOpen
    self:close()
    Audio.play("click", self.save.settings)
    if callback then
        callback()
    elseif not wasOpen then
        return
    end
end

function Review:textinput(text)
    if not self.isOpen or self.cardWord or not text or text == "" then
        return
    end
    if Util.utf8Length(self.query or "") >= 32 then
        return
    end
    self.searchActive = true
    self.caretTime = 0
    self.query = (self.query or "") .. text
    self:updateSearch()
end

function Review:keypressed(key)
    if not self.isOpen then
        return
    end
    if self.cardWord then
        if key == "escape" or key == "b" then
            self:closeCard()
        elseif key == "space" or key == "return" or key == "kpenter" then
            self:flipCard()
        end
        return
    end
    if key == "escape" then
        self:close()
    elseif key == "backspace" then
        self.searchActive = true
        self.caretTime = 0
        self.query = Util.utf8RemoveLast(self.query or "")
        self:updateSearch()
    elseif key == "delete" then
        self.searchActive = true
        self.caretTime = 0
        self.query = ""
        self:updateSearch()
    elseif key == "up" then
        self:scrollBy(-RESULTS.rowH)
    elseif key == "down" then
        self:scrollBy(RESULTS.rowH)
    elseif key == "pageup" then
        self:scrollBy(-RESULTS.visibleRows * RESULTS.rowH)
    elseif key == "pagedown" then
        self:scrollBy(RESULTS.visibleRows * RESULTS.rowH)
    elseif key == "home" then
        self.scroll = 0
    elseif key == "end" then
        self.scroll = maxResultsScroll(#self.results)
    end
end

function Review:mousepressed(x, y, button)
    if not self.isOpen or button ~= 1 then
        return
    end

    if self.cardWord then
        if Util.pointInRect(x, y, CARD.x, CARD.y, CARD.w, CARD.h) then
            self:flipCard()
        else
            self:closeCard()
        end
        return
    end

    local clearX = SEARCH.x + SEARCH.w - 44
    local clearY = SEARCH.y + SEARCH.h / 2
    local clearHit = self.query ~= ""
        and Util.pointInRect(x, y, clearX - 24, clearY - 24, 48, 48)

    if inSearchBar(x, y) then
        self.searchActive = true
        self.caretTime = 0
        if clearHit then
            self.query = ""
            self:updateSearch()
        end
        return
    end

    self.searchActive = false

    if self.query ~= "" then
        local panelH = resultsPanelHeight(#self.results)
        if Util.pointInRect(x, y, RESULTS.x, RESULTS.y, RESULTS.w, panelH) then
            local rowTop = RESULTS.rowStart
            local rowHeight = resultsVisibleRows(#self.results) * RESULTS.rowH
            if #self.results > 0
                and Util.pointInRect(x, y, RESULTS.x, rowTop, RESULTS.w, rowHeight)
            then
                local index = math.floor((y - rowTop + (self.scroll or 0)) / RESULTS.rowH) + 1
                local result = self.results[index]
                if result then
                    self:openCard(result.word)
                end
            end
            return
        end
        self:close()
        return
    end

    local option = optionAt(x, y)
    if option then
        self:action(option.id)
        return
    end

    self:close()
end

function Review:mousemoved(x, y)
    self.mx = x
    self.my = y
end

function Review:update(dt)
    if not self.isOpen then
        return
    end

    self.time = self.time + dt
    self.caretTime = self.caretTime + dt
    local speed = math.min(1, dt * 9)
    self.flip = self.flip + (self.flipTarget - self.flip) * speed
    if math.abs(self.flip - self.flipTarget) < 0.002 then
        self.flip = self.flipTarget
    end
    for _, option in ipairs(OPTIONS) do
        local hovered = self.query == ""
            and Util.pointInRect(self.mx, self.my, option.hit.x, option.hit.y, option.hit.w, option.hit.h)
        self.hover[option.id] = Util.lerp(
            self.hover[option.id] or 0,
            hovered and 1 or 0,
            math.min(1, dt * 14)
        )
    end
end

local function caretVisible(self)
    return self.caretTime < 0.4 or math.floor(self.caretTime * 2) % 2 == 0
end

local function drawSearchBar(self)
    drawImage("review_0000_placeholder.png", SEARCH.x, SEARCH.y, SEARCH.w, SEARCH.h)
    if not asset("review_0000_placeholder.png") then
        Theme.setColor(Theme.colors.cream)
        love.graphics.rectangle("fill", SEARCH.x, SEARCH.y, SEARCH.w, SEARCH.h, SEARCH.h / 2, SEARCH.h / 2)
    end

    Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.74))
    love.graphics.rectangle("fill", SEARCH.x, SEARCH.y, SEARCH.w, SEARCH.h,
        SEARCH.h / 2, SEARCH.h / 2)

    drawImage("review_0001_zoom_search.png", ZOOM.x, ZOOM.y, ZOOM.w, ZOOM.h)

    local textX = SEARCH.x + 34
    local textY = SEARCH.y + (SEARCH.h - Theme.font(28):getHeight()) / 2
    local hovered = Util.pointInRect(self.mx, self.my, SEARCH.x, SEARCH.y, SEARCH.w, SEARCH.h)

    if self.query == "" then
        if not (self.searchActive or hovered) then
            return
        end
        local placeholderX = self.searchActive and textX + 16 or textX
        local placeholderY = SEARCH.y + (SEARCH.h - Theme.font(21):getHeight()) / 2
        Theme.text(
            "Search by kanji, kana, romaji or English...",
            placeholderX,
            placeholderY,
            21,
            Theme.withAlpha(Theme.colors.inkSoft, 0.55),
            SEARCH.w - 130
        )
        if self.searchActive and caretVisible(self) then
            Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.75))
            love.graphics.rectangle("fill", textX, SEARCH.y + (SEARCH.h - 34) / 2, 2.5, 34)
        end
        return
    end

    local display = fitText(self.query, 28, SEARCH.w - 150)
    Theme.text(display, textX, textY, 28, Theme.colors.ink, SEARCH.w - 130)

    if self.searchActive and caretVisible(self) then
        local width = Theme.font(28):getWidth(display)
        Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.75))
        love.graphics.rectangle("fill", textX + width + 4, SEARCH.y + (SEARCH.h - 34) / 2, 2.5, 34)
    end

    local clearX = SEARCH.x + SEARCH.w - 44
    local clearY = SEARCH.y + SEARCH.h / 2
    local hover = Util.pointInRect(self.mx, self.my, clearX - 24, clearY - 24, 48, 48)
    Theme.iconClose(clearX - 10, clearY - 10, 20, hover and Theme.colors.coral or Theme.colors.inkSoft)
end

local function drawSearchResults(self)
    local panelH = resultsPanelHeight(#self.results)
    Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.97))
    love.graphics.rectangle("fill", RESULTS.x, RESULTS.y, RESULTS.w, panelH, 32, 32)

    Theme.text(
        'Matches for "' .. fitText(self.query, 18, 520) .. '"',
        RESULTS.x + 30,
        RESULTS.y + 14,
        19,
        Theme.colors.inkSoft
    )
    Theme.text(
        tostring(#self.results) .. (#self.results == 1 and " word" or " words"),
        RESULTS.x + RESULTS.w - 250,
        RESULTS.y + 16,
        14,
        Theme.colors.inkFaint,
        220,
        "right"
    )

    if #self.results == 0 then
        Theme.text("No words found", RESULTS.x, RESULTS.y + 88, 28, Theme.colors.ink, RESULTS.w, "center")
        Theme.text(
            'Nothing in the word database matches "' .. fitText(self.query, 16, 620) .. '".',
            RESULTS.x,
            RESULTS.y + 130,
            16,
            Theme.colors.inkSoft,
            RESULTS.w,
            "center"
        )
        Theme.text(
            "Try a shorter spelling, romaji, kana, kanji or an English meaning.",
            RESULTS.x,
            RESULTS.y + 158,
            14,
            Theme.colors.inkFaint,
            RESULTS.w,
            "center"
        )
        return
    end

    local listTop = RESULTS.rowStart
    local listHeight = resultsVisibleRows(#self.results) * RESULTS.rowH
    local scroll = self.scroll or 0
    love.graphics.setScissor(RESULTS.x, listTop, RESULTS.w, listHeight)

    for index, result in ipairs(self.results) do
        local word = result.word
        local rowY = RESULTS.rowStart + (index - 1) * RESULTS.rowH - scroll
        local visible = rowY + RESULTS.rowH > listTop and rowY < listTop + listHeight
        local hover = visible
            and Util.pointInRect(self.mx, self.my, RESULTS.x + 8, rowY, RESULTS.w - 16, RESULTS.rowH - 2)
        if hover then
            Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.08))
            love.graphics.rectangle("fill", RESULTS.x + 8, rowY, RESULTS.w - 16, RESULTS.rowH - 2, 10, 10)
        end

        local primary = fitText(word.kanji or word.kana, 25, 155)
        Theme.text(primary, RESULTS.x + 30, rowY + 5, 25, Theme.colors.ink, 160)
        local secondary = word.kanji and (word.kana .. "  ·  " .. word.romaji) or word.romaji
        Theme.text(fitText(secondary, 14, 160), RESULTS.x + 30, rowY + 30, 14, Theme.colors.inkFaint, 166)
        Theme.text(fitText(word.english, 19, 430), RESULTS.x + 200, rowY + 7, 19, Theme.colors.inkSoft, 440)
        Theme.text(Dictionary.label(word.category), RESULTS.x + 200, rowY + 31, 13, Theme.colors.inkFaint, 320)

        local badgeX = RESULTS.x + RESULTS.w - 106
        local badgeW = 72
        Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.12))
        love.graphics.rectangle("fill", badgeX, rowY + 12, badgeW, 28, 14, 14)
        Theme.text(tostring(result.percent) .. "%", badgeX, rowY + 16, 15, Theme.colors.ink, badgeW, "center")

        if index < #self.results then
            Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.08))
            love.graphics.rectangle("fill", RESULTS.x + 24, rowY + RESULTS.rowH - 3, RESULTS.w - 48, 1, 0.5, 0.5)
        end
    end

    love.graphics.setScissor()

    if #self.results > RESULTS.visibleRows then
        local maxScroll = maxResultsScroll(#self.results)
        local offset = maxScroll > 0 and scroll / maxScroll or 0
        Theme.drawScrollbar(
            RESULTS.x + RESULTS.w - 16,
            listTop,
            listHeight,
            offset,
            listHeight / (#self.results * RESULTS.rowH),
            Theme.withAlpha(Theme.colors.tealDark, 0.45)
        )
    end
end

local function drawOption(option, hover)
    local lift = hover * 3
    local scale = 1 + hover * 0.025
    local cx = option.center.x
    local pivotY = option.center.y + 90

    love.graphics.push()
    love.graphics.translate(cx, pivotY - lift)
    love.graphics.scale(scale, scale)
    love.graphics.translate(-cx, -pivotY)

    drawImage(option.back.name, option.back.x, option.back.y, option.back.w, option.back.h)
    drawImage(option.word.name, option.word.x, option.word.y, option.word.w, option.word.h)

    for index, line in ipairs(option.lines) do
        love.graphics.setFont(Theme.boldFont(LABEL_SIZE))
        Theme.setColor(Theme.colors.ink)
        love.graphics.printf(line, cx - 220, option.labelY + (index - 1) * LABEL_LINE, 440, "center")
    end

    love.graphics.pop()
end

local function drawCardViewer(self)
    Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.88))
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)

    CardView.drawFlip(self.cardWord, self.card, CARD.x, CARD.y, CARD.w, CARD.h,
        self.flip or 0, "front", {
            accent = self.cardAccent,
            hover = false,
            level = self.cardLevel,
            progress = self.cardProgress,
            target = self.save.settings.starTargetWord or 10,
        })

    Theme.text("Click the card or press Space to flip  ·  Esc to close",
        CARD.x, CARD.y + CARD.h + 18, 11, Theme.colors.ink, CARD.w, "center")
end

function Review:draw()
    if not self.isOpen then
        return
    end

    -- The Review Zone is fixed in black. Force the dark palette while its
    -- overlay, search field, results and card viewer are drawn, then restore
    -- the study theme for the farm behind it.
    local previousMode = Theme.mode()
    Theme.setMode("dark")

    love.graphics.setColor(0.01, 0.01, 0.01, 0.96)
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)

    for _, option in ipairs(OPTIONS) do
        if self.query == "" then
            drawOption(option, self.hover[option.id] or 0)
        end
    end

    drawSearchBar(self)

    if self.query ~= "" then
        drawSearchResults(self)
    end

    if self.cardWord then
        drawCardViewer(self)
    end

    Theme.setMode(previousMode)
end

return Review
