local Theme = require("src.theme")
local Util = require("src.util")
local ReviewStyle = require("src.ui.review_style")
local KanaData = require("src.data.kana")
local Kana = require("src.kana")
local SRS = require("src.srs")
local Cards = require("src.cards")
local Save = require("src.save")
local State = require("src.state")
local KanaQuiz = require("src.states.kana_quiz")
local Audio = require("src.audio")
local PracticeFonts = require("src.practice_fonts")

local KanaHome = {}

local W = Theme.BASE_W
local BACK = ReviewStyle.BACK
local GRID = { x = 100, y = 118, w = 1080, h = 458, cols = 8, gap = 12 }
local COUNT_Y = 686
local LEARN_BUTTON = { x = 530, y = 610, w = 220, h = 54 }
local CELEBRATE_BUTTON = { x = 520, y = 470, w = 240, h = 48 }

local SCRIPT_TABS = {
    { id = "hiragana", label = "HIRAGANA", x = 920, y = 28, w = 150, h = 40 },
    { id = "katakana", label = "KATAKANA", x = 1082, y = 28, w = 150, h = 40 },
}

local KIND_TABS = {
    { id = "basic", label = "BASIC", x = 350, y = 28, w = 110, h = 40 },
    { id = "variant", label = "VARIANTS", x = 480, y = 28, w = 130, h = 40 },
    { id = "combination", label = "COMBINATIONS", x = 630, y = 28, w = 200, h = 40 },
}

local function setTextInput(enabled)
    if love and love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(enabled)
    end
end

function KanaHome:enter(save, options)
    self.save = save
    self.options = options or {}
    self.reviewMode = self.options.review == true
    Kana.ensure(save)

    if self.options.script then
        self.script = self.options.script
    elseif Kana.isScriptComplete(save, "hiragana", "basic")
        and not Kana.isScriptComplete(save, "katakana", "basic")
    then
        self.script = "katakana"
    else
        self.script = "hiragana"
    end

    self.kind = self.options.kind or "basic"
    if not self:extraUnlocked() and self.kind ~= "basic" then
        self.kind = "basic"
    end
    self.time = 0
    self.mx = -100
    self.my = -100
    self.notice = nil
    self.noticeTimer = 0
    self.celebrate = false
    self.practiceFont = PracticeFonts.get(save.settings and save.settings.practiceFont)
    KanaQuiz.isOpen = false
    setTextInput(false)
    self:checkGate()
end

function KanaHome:leave()
    setTextInput(false)
    if KanaQuiz.isOpen then
        KanaQuiz.isOpen = false
    end
end

function KanaHome:checkGate()
    if self.reviewMode then
        return false
    end
    if self.save.onboarding.gardenUnlocked or not Kana.isComplete(self.save) then
        return false
    end
    self.save.onboarding.done = true
    self.save.onboarding.kanaPath = "completed"
    self.save.onboarding.gardenUnlocked = true
    Cards.grantPack(self.save, Cards.STARTER_DECK)
    Save.write(self.save)
    self.celebrate = true
    return true
end

function KanaHome:update(dt)
    self.time = self.time + dt
    self.practiceFont = PracticeFonts.get(self.save.settings and self.save.settings.practiceFont)
    KanaQuiz:update(dt)
    if self.notice then
        self.noticeTimer = self.noticeTimer - dt
        if self.noticeTimer <= 0 then
            self.notice = nil
        end
    end
end

function KanaHome:extraUnlocked()
    return Kana.isComplete(self.save) or self.save.onboarding.gardenUnlocked == true
end

function KanaHome:showNotice(text)
    self.notice = text
    self.noticeTimer = 3
end

function KanaHome:isDark()
    return self.save
        and self.save.settings
        and self.save.settings.studyBackground == "dark"
        or false
end

function KanaHome:setScript(script)
    if self.script == script then
        return
    end
    self.script = script
    Audio.play("click", self.save.settings)
end

function KanaHome:setKind(kind)
    if self.kind == kind then
        return
    end
    if kind ~= "basic" and not self:extraUnlocked() then
        self:showNotice("Finish both basic alphabets to unlock extra kana.")
        return
    end
    self.kind = kind
    Audio.play("click", self.save.settings)
end

function KanaHome:goBack()
    if self.reviewMode then
        local Farm = require("src.states.farm")
        State.switch(Farm, self.save)
    else
        local Menu = require("src.states.menu")
        State.switch(Menu, self.save)
    end
end

function KanaHome:practice(focusId)
    if KanaQuiz.isOpen then
        return
    end

    local entries = KanaData[self.script] and KanaData[self.script][self.kind] or {}
    local unlearned = Kana.learningPool(self.save, self.script, self.kind, focusId)
    local useReview = false
    local queue

    if #unlearned > 0 then
        -- Learning sessions (also from Review Zone) keep the seven-kana
        -- corridor until every kana in the selected script and tab is learned,
        -- including variants and combinations.
        queue = unlearned
    else
        -- Once the whole tab is learned, review every kana in it instead of
        -- stopping after a small fixed batch.
        useReview = true
        queue = Kana.queue(self.save, self.script, self.kind, #entries, {
            focusId = focusId,
            review = true,
        })
    end

    if #queue == 0 then
        return
    end

    Audio.play("confirm", self.save.settings)
    KanaQuiz:open(self.save, queue, {
        kind = self.kind,
        review = useReview,
        onComplete = function(summary)
            self:onSessionComplete(summary)
        end,
    })
end

function KanaHome:onSessionComplete(summary)
    if summary and summary.total > 0 and not self.reviewMode
        and not self.save.onboarding.gardenUnlocked
        and Kana.isComplete(self.save)
    then
        self:checkGate()
    end
    Save.write(self.save)
end

function KanaHome:gridMetrics()
    local entries = KanaData[self.script] and KanaData[self.script][self.kind] or {}
    local cols = GRID.cols
    local rows = math.max(1, math.ceil(#entries / cols))
    local gap = GRID.gap
    local cardW = (GRID.w - gap * (cols - 1)) / cols
    local cardH = (GRID.h - gap * (rows - 1)) / rows
    return entries, rows, cardW, cardH, cols, gap
end

local function cardRect(self, index)
    local entries, rows, cardW, cardH, cols, gap = self:gridMetrics()
    local column = (index - 1) % cols
    local row = math.floor((index - 1) / cols)
    return GRID.x + column * (cardW + gap), GRID.y + row * (cardH + gap), cardW, cardH
end

function KanaHome:cardAt(x, y)
    local entries, rows, cardW, cardH, cols, gap = self:gridMetrics()
    if x < GRID.x or y < GRID.y then
        return nil
    end
    local column = math.floor((x - GRID.x) / (cardW + gap))
    local row = math.floor((y - GRID.y) / (cardH + gap))
    if column < 0 or column >= cols or row < 0 or row >= rows then
        return nil
    end
    local cardX = GRID.x + column * (cardW + gap)
    local cardY = GRID.y + row * (cardH + gap)
    if x > cardX + cardW or y > cardY + cardH then
        return nil
    end
    local index = row * cols + column + 1
    return entries[index]
end

function KanaHome:mousepressed(x, y, button)
    if button ~= 1 then
        return
    end

    if KanaQuiz.isOpen then
        KanaQuiz:mousepressed(x, y, button)
        return
    end

    if self.celebrate then
        if Util.pointInRect(x, y, CELEBRATE_BUTTON.x, CELEBRATE_BUTTON.y,
            CELEBRATE_BUTTON.w, CELEBRATE_BUTTON.h)
        then
            local Farm = require("src.states.farm")
            State.switch(Farm, self.save, { starterGift = true })
        end
        return
    end

    if Util.pointInRect(x, y, BACK.x, BACK.y, BACK.w, BACK.h) then
        self:goBack()
        return
    end

    for _, tab in ipairs(SCRIPT_TABS) do
        if Util.pointInRect(x, y, tab.x, tab.y, tab.w, tab.h) then
            self:setScript(tab.id)
            return
        end
    end

    for _, tab in ipairs(KIND_TABS) do
        if Util.pointInRect(x, y, tab.x, tab.y, tab.w, tab.h) then
            self:setKind(tab.id)
            return
        end
    end

    if Util.pointInRect(x, y, LEARN_BUTTON.x, LEARN_BUTTON.y, LEARN_BUTTON.w, LEARN_BUTTON.h) then
        self:practice(nil)
        return
    end

    local entry = self:cardAt(x, y)
    if entry then
        Audio.playKana(entry, self.save.settings)
        self.playedKana = entry.id
    end
end

function KanaHome:mousemoved(x, y)
    self.mx = x
    self.my = y
    KanaQuiz:mousemoved(x, y)
end

function KanaHome:wheelmoved()
end

function KanaHome:textinput(text)
    if KanaQuiz.isOpen then
        KanaQuiz:textinput(text)
    end
end

function KanaHome:textediting(text)
    if KanaQuiz.isOpen then
        KanaQuiz:textediting(text)
    end
end

function KanaHome:keypressed(key, scancode, isrepeat)
    if KanaQuiz.isOpen then
        KanaQuiz:keypressed(key, scancode, isrepeat)
        return
    end

    if self.celebrate then
        if key == "return" or key == "kpenter" or key == "space" then
            local Farm = require("src.states.farm")
            State.switch(Farm, self.save, { starterGift = true })
        end
        return
    end

    if key == "escape" then
        self:goBack()
    elseif key == "left" then
        self:setScript("hiragana")
    elseif key == "right" then
        self:setScript("katakana")
    elseif key == "1" then
        self:setKind("basic")
    elseif key == "2" then
        self:setKind("variant")
    elseif key == "3" then
        self:setKind("combination")
    elseif key == "return" or key == "kpenter" or key == "space" then
        self:practice(nil)
    end
end

local function drawPlainTab(tab, active, hover, color, faint)
    local labelColor = active and color or (hover and color or faint)
    local font = Theme.bargeFont(19)
    local textWidth = font:getWidth(tab.label)
    local textX = tab.x + (tab.w - textWidth) / 2
    local textY = tab.y + (tab.h - font:getHeight()) / 2

    love.graphics.setFont(font)
    Theme.setColor(labelColor)
    love.graphics.print(tab.label, textX, textY)

    if active then
        Theme.setColor(color)
        love.graphics.setLineWidth(3)
        love.graphics.line(tab.x + 8, tab.y + tab.h - 3, tab.x + tab.w - 8, tab.y + tab.h - 3)
    end
end

function KanaHome:drawScriptTabs(c)
    for _, tab in ipairs(SCRIPT_TABS) do
        local active = self.script == tab.id
        local hover = Util.pointInRect(self.mx, self.my, tab.x, tab.y, tab.w, tab.h)
        drawPlainTab(tab, active, hover, c.text, c.faint)
    end
end

function KanaHome:drawKindTabs(c)
    for _, tab in ipairs(KIND_TABS) do
        local active = self.kind == tab.id
        local locked = tab.id ~= "basic" and not self:extraUnlocked()
        local hover = not locked
            and Util.pointInRect(self.mx, self.my, tab.x, tab.y, tab.w, tab.h)
        drawPlainTab(tab, active, hover, c.text, locked and c.faint or c.soft)
    end
end

function KanaHome:drawGrid(c)
    local entries, rows, cardW, cardH = self:gridMetrics()
    local practicePath = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
    local target = self.save.kana.target or Kana.TARGET
    local bucket = self.save.kana.progress[self.script] or {}

    for index, entry in ipairs(entries) do
        local x, y, w, h = cardRect(self, index)
        local progress = bucket[entry.id]
        local learned = progress and SRS.isLearned(progress, target) or false
        local hover = Util.pointInRect(self.mx, self.my, x, y, w, h)
        local size = math.min(46, math.floor(h * 0.64))
        local textY = y + (h - size * 1.18) / 2
        local color

        -- Unlearned kana are faint and darken on hover; learned kana are dark
        -- and fade on hover, so the hover direction mirrors the learned state.
        if learned then
            color = hover and c.faint or c.text
        else
            color = hover and c.text or c.faint
        end

        Theme.textWithFont(entry.kana, practicePath, x, textY, size, color, w, "center")
    end
end

function KanaHome:drawCount(c)
    local learned, total = Kana.completion(self.save, self.script, self.kind)
    local text = tostring(learned) .. " / " .. tostring(total)
    local iconSize = 20
    local gap = 9
    local textWidth = Theme.font(20):getWidth(text)
    local startX = (W - iconSize - gap - textWidth) / 2
    Theme.iconCheck(startX, COUNT_Y, iconSize, c.correct)
    Theme.text(text, startX + iconSize + gap, COUNT_Y - 3, 20, c.text)
end

function KanaHome:drawLearnButton(c)
    local hover = Util.pointInRect(self.mx, self.my, LEARN_BUTTON.x, LEARN_BUTTON.y,
        LEARN_BUTTON.w, LEARN_BUTTON.h)

    love.graphics.setColor(hover and c.cardHover or c.card)
    love.graphics.rectangle("fill", LEARN_BUTTON.x, LEARN_BUTTON.y,
        LEARN_BUTTON.w, LEARN_BUTTON.h, 27, 27)
    Theme.setColor(c.text)
    love.graphics.setLineWidth(hover and 3 or 2)
    love.graphics.rectangle("line", LEARN_BUTTON.x + 1, LEARN_BUTTON.y + 1,
        LEARN_BUTTON.w - 2, LEARN_BUTTON.h - 2, 26, 26)

    local font = Theme.bargeFont(24)
    local textY = LEARN_BUTTON.y + (LEARN_BUTTON.h - font:getHeight()) / 2
    love.graphics.setFont(font)
    Theme.setColor(c.text)
    love.graphics.printf("LEARN", LEARN_BUTTON.x, textY, LEARN_BUTTON.w, "center")
end

function KanaHome:drawCelebrate(c)
    if not self.celebrate then
        return
    end
    love.graphics.setColor(0.02, 0.02, 0.02, 0.72)
    love.graphics.rectangle("fill", 0, 0, W, Theme.BASE_H)
    Theme.panel(330, 190, 620, 360, 28, c.card, 0.36, c.border)
    Theme.text("Garden unlocked!", 330, 230, 38, c.text, 620, "center")
    Theme.text("You can read 92 basic kana.", 330, 292, 16, c.correct, 620, "center")
    Theme.text(
        "A free First Sprouts pack with 20 word cards was added to your collection.",
        380,
        330,
        13,
        c.soft,
        520,
        "center"
    )
    Theme.text("Hiragana 46/46  ·  Katakana 46/46", 330, 386, 12, c.faint, 620, "center")

    local hover = Util.pointInRect(self.mx, self.my, CELEBRATE_BUTTON.x, CELEBRATE_BUTTON.y,
        CELEBRATE_BUTTON.w, CELEBRATE_BUTTON.h)
    love.graphics.setColor(hover and Theme.mix(c.accent, Theme.colors.white, 0.18) or c.accent)
    love.graphics.rectangle("fill", CELEBRATE_BUTTON.x, CELEBRATE_BUTTON.y,
        CELEBRATE_BUTTON.w, CELEBRATE_BUTTON.h, 24, 24)
    Theme.text("Enter the garden", CELEBRATE_BUTTON.x, CELEBRATE_BUTTON.y + 14, 15,
        c.background, CELEBRATE_BUTTON.w, "center")
end

function KanaHome:draw()
    self.practiceFont = PracticeFonts.get(self.save.settings and self.save.settings.practiceFont)
    local dark = self:isDark()
    local c = ReviewStyle.palette(dark)

    ReviewStyle.drawBackground(dark)
    ReviewStyle.drawBack(c, self.mx, self.my)

    local titleFont = Theme.bargeFont(28)
    love.graphics.setFont(titleFont)
    Theme.setColor(c.text)
    love.graphics.print("KANA", 100, 30)

    self:drawScriptTabs(c)
    self:drawKindTabs(c)
    self:drawGrid(c)
    Theme.text("CLICK A KANA TO HEAR IT", 0, 586, 10, c.faint, W, "center")
    self:drawLearnButton(c)
    if self.notice then
        local noticeFont = Theme.font(12)
        local noticeX = LEARN_BUTTON.x + LEARN_BUTTON.w
        local noticeY = LEARN_BUTTON.y + (LEARN_BUTTON.h - noticeFont:getHeight()) / 2
        Theme.text(self.notice, noticeX, noticeY, 12, c.soft, W - noticeX - 100, "center")
    end
    self:drawCount(c)
    self:drawCelebrate(c)

    if KanaQuiz.isOpen then
        KanaQuiz:draw()
    end
end

return KanaHome
