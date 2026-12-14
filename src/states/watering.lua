local Theme = require("src.theme")
local Util = require("src.util")
local ReviewStyle = require("src.ui.review_style")
local Character = require("src.character")
local FarmArt = require("src.ui.farm_art")
local Mood = require("src.mood")
local Corridor = require("src.review_corridor")
local Farm = require("src.farm")
local Cards = require("src.cards")
local Save = require("src.save")
local Dictionary = require("src.dictionary")
local Audio = require("src.audio")
local State = require("src.state")
local SRS = require("src.srs")
local PracticeFonts = require("src.practice_fonts")
local Romaji = require("src.romaji")
local StudyStage = require("src.study_stage")
local Book = require("src.ui.book")

local Watering = {}

local GRID = FarmArt.GRID
local PANEL = { x = 764, y = 140, w = 516, h = 580 }
local GARDENER_SPEED = 170 * 1.25 -- 25% faster than the original watering walk
local HUD_TEXT = { 120 / 255, 126 / 255, 86 / 255 }
local AUTO_ADVANCE_TIME = 1.0

-- Watering-can artwork shown on the session opening panel. Set
-- SHOW_WATERING_CAN to false (or delete this block and its draw call) to take
-- it out again.
local SHOW_WATERING_CAN = true
local WATERING_CAN_IMAGE = "assets/images/farm/watering_can.png"
local wateringCanImage
local wateringCanTried = false

local function loadWateringCan()
    if wateringCanTried then
        return wateringCanImage
    end
    wateringCanTried = true
    local ok, image = pcall(love.graphics.newImage, WATERING_CAN_IMAGE)
    if ok and image then
        image:setFilter("linear", "linear")
        wateringCanImage = image
    end
    return wateringCanImage
end

local function farmSlotRect(index)
    local col = ((index - 1) % 6)
    local row = math.floor((index - 1) / 6)
    return GRID.x + col * GRID.stepX, GRID.y + row * GRID.stepY, GRID.w, GRID.h
end

local function farmSlotCenter(index)
    local x, y, w, h = farmSlotRect(index)
    return x + w / 2, y + h / 2
end

local function optionRects()
    local width = 222
    local height = 68
    local gapX = 16
    local gapY = 14
    local x = PANEL.x + 28
    local y = PANEL.y + 248
    return {
        { x = x, y = y, w = width, h = height },
        { x = x + width + gapX, y = y, w = width, h = height },
        { x = x, y = y + height + gapY, w = width, h = height },
        { x = x + width + gapX, y = y + height + gapY, w = width, h = height },
    }
end

local function normalizeAnswer(text)
    text = (text or ""):lower()
    text = text:gsub("%s+", " ")
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    text = text:gsub("[%.%!%?]+$", "")
    return text
end

local function bargeText(text, x, y, size, color)
    love.graphics.setFont(Theme.bargeFont(size))
    Theme.setColor(color)
    love.graphics.print(text, x, y)
end

function Watering:enter(save, options)
    self.save = save
    self.options = options or {}
    Book:close()
    self.refilled = self.options.refilled == true
    self.time = 0
    self.mx = -100
    self.my = -100
    self.answerMode = save.settings.answerMode == "typing" and "typing" or "choosing"
    self.dark = save.settings.studyBackground == "dark"
    self.practiceFont = PracticeFonts.get(save.settings.practiceFont)
    self.typedAnswer = ""
    self.typedKana = ""
    self.romajiBuffer = ""
    self.imeComposition = ""
    if love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(self.answerMode == "typing")
    end

    Farm.ensure(save)
    local pool = Farm.sessionPool(save)
    if #pool == 0 then
        self.current = nil
        self.question = nil
        self:backToFarm("No words to water. Plant a card in an unlocked slot first.",
            Theme.colors.coralDark)
        return
    end

    self.capacity = save.farm.canCapacity or 10
    self.water = Farm.waterLevel(save)
    if self.water <= 0 then
        self.current = nil
        self.question = nil
        self:backToFarm("The watering can is empty. Go to the well to refill it.",
            Theme.colors.gold)
        return
    end

    self.corridor = Corridor.new(pool, 7, os.time())
    self.questionIndex = 0
    self.correctCount = 0
    self.learnedCount = 0
    self.earnedSunlight = 0
    self.pop = nil
    self.phase = "opening"
    self.openingTimer = 0.9
    self.answered = false
    self.selected = nil
    self.lastCorrect = nil
    self.advanceTimer = 0
    self.mistakeStreak = 0
    self.character = Character.new(724, 407)
    FarmArt.preloadCharacter(save.settings.characterColor)
    self.targetX, self.targetY = farmSlotCenter(1)
    self.current = self.corridor:next()
    self:buildQuestion()
    self:updateTarget()
end

function Watering:refreshTextInput()
    self.answerMode = self.save.settings.answerMode == "typing" and "typing" or "choosing"
    self.dark = self.save.settings.studyBackground == "dark"
    self.practiceFont = PracticeFonts.get(self.save.settings.practiceFont)
    local enabled = not Book.isOpen
        and self.phase == "quiz"
        and not self.answered
        and self.answerMode == "typing"
    if love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(enabled)
    end
end

function Watering:openBook(tab)
    self.imeComposition = ""
    Book:open(self.save, {
        onReset = function(newSave)
            self.save = newSave
            Book:close()
            local Onboarding = require("src.states.onboarding")
            State.switch(Onboarding, newSave)
        end,
    })
    if tab then
        Book:setTab(tab)
    end
    self:refreshTextInput()
end

local function canonicalKana(word, text)
    if not word or not text or text == "" then
        return text
    end
    local normalized = Romaji.normalizeKana(text)
    for _, alias in ipairs(word.kanaAliases or {}) do
        if Romaji.normalizeKana(alias) == normalized then
            return word.kana
        end
    end
    return text
end

local function optionValue(word, kind)
    return kind == "kana" and word.kana or word.english
end

local function buildOptions(word, kind)
    local options = { word }
    local seen = { [optionValue(word, kind)] = true }

    local function add(candidate)
        if #options >= 4 or not candidate or candidate.id == word.id then
            return
        end
        local value = optionValue(candidate, kind)
        if not value or seen[value] then
            return
        end
        seen[value] = true
        options[#options + 1] = candidate
    end

    for _, distractor in ipairs(Dictionary.randomDistractors(word, 12)) do
        add(distractor)
    end

    if #options < 4 then
        local pool = {}
        for _, candidate in ipairs(Dictionary.words) do
            local value = optionValue(candidate, kind)
            if candidate.id ~= word.id and value and not seen[value] then
                pool[#pool + 1] = candidate
            end
        end
        Util.shuffle(pool)
        for _, candidate in ipairs(pool) do
            if #options >= 4 then
                break
            end
            add(candidate)
        end
    end

    Util.shuffle(options)
    local correctIndex = 1
    for index, option in ipairs(options) do
        if option.id == word.id then
            correctIndex = index
            break
        end
    end
    return options, correctIndex
end

function Watering:buildQuestion()
    self.question = nil
    if not self.current then
        return
    end
    local word = self.current.word
    local stage = StudyStage.forProgress(self.current.progress, self.save.settings)
    local optionKind = StudyStage.optionKind(stage)
    local options, correctIndex = buildOptions(word, optionKind)
    self.question = {
        stage = stage,
        direction = StudyStage.direction(stage),
        prompt = StudyStage.prompt(word, stage),
        optionKind = optionKind,
        inputKind = StudyStage.inputKind(stage),
        options = options,
        correctIndex = correctIndex,
        sentence = word.example and word.example.jp or nil,
    }
    self.typedAnswer = ""
    self.typedKana = ""
    self.romajiBuffer = ""
    self.imeComposition = ""
end

function Watering:updateTarget()
    if not self.current then
        return
    end
    local x, y = farmSlotCenter(self.current.slotIndex)
    self.targetX = x
    self.targetY = y + 10
end

function Watering:grade(correct)
    self.answered = true
    self.lastCorrect = correct
    local now = os.time()
    local result = self.corridor:answer(correct, now)
    local levelBefore = self.save.level or Farm.levelForXp(self.save.xp or 0)
    if correct then
        self.mistakeStreak = 0
        self.correctCount = self.correctCount + 1
        Save.award(self.save, 1)
        self.earnedSunlight = self.earnedSunlight + 1
        Farm.addXp(self.save, 1)
        if result and result.learned then
            self.learnedCount = self.learnedCount + 1
            Save.award(self.save, 5)
            self.earnedSunlight = self.earnedSunlight + 5
            Farm.addXp(self.save, 10)
        end
        local levelAfter = Farm.levelForXp(self.save.xp or 0)
        if (result and result.learned) or levelAfter > levelBefore then
            Mood.express("ohhhh", 2.4)
        else
            Mood.express("idle", 1.2)
        end
        Audio.play(result and result.learned and "bloom" or "correct", self.save.settings)
    else
        self.mistakeStreak = (self.mistakeStreak or 0) + 1
        if self.mistakeStreak >= 2 then
            Mood.express("angry", 2.2)
        else
            Mood.express("sad", 2.0)
        end
        Audio.play("wrong", self.save.settings)
    end

    self.water = Farm.useWater(self.save, 1)

    self.questionIndex = self.questionIndex + 1
    self.advanceTimer = AUTO_ADVANCE_TIME
    Save.recordStudy(self.save, now)
    Save.write(self.save)

    local x, y = farmSlotCenter(self.current.slotIndex)
    self.pop = {
        x = x,
        y = y - 16,
        text = (correct and "+" or "−") .. tostring(result and result.stars or 0),
        color = correct and Theme.colors.sageDark or Theme.colors.coralDark,
        age = 0,
    }
    self:refreshTextInput()
end

function Watering:answer(index)
    if self.phase ~= "quiz" or self.answered or not self.question then
        return
    end
    index = tonumber(index)
    if not index or not self.question.options[index] then
        return
    end
    self.selected = index
    self:grade(index == self.question.correctIndex)
end

function Watering:submitTyping()
    if self.phase ~= "quiz" or self.answered or not self.question then
        return
    end
    if self.answerMode ~= "typing" then
        return
    end

    if self.question.inputKind == "kana" then
        local converted, pending = Romaji.toKana(self.romajiBuffer or "", true)
        self.typedKana = (self.typedKana or "") .. converted
        self.romajiBuffer = pending or ""
        local answer = self.typedKana .. self.romajiBuffer
        self.typedAnswer = answer
        local normalized = Romaji.normalizeKana(answer)
        if normalized == "" then
            return
        end
        local correct = false
        local word = self.current and self.current.word
        for _, reading in ipairs(StudyStage.acceptedKana(word)) do
            if Romaji.normalizeKana(reading) == normalized then
                correct = true
                break
            end
        end
        self.imeComposition = ""
        self.selected = nil
        self:grade(correct)
        return
    end

    local typed = normalizeAnswer(self.typedAnswer)
    if typed == "" then
        return
    end
    local word = self.current and self.current.word
    local correct = false
    for _, alternative in ipairs(Dictionary.acceptedEnglish(word)) do
        if normalizeAnswer(alternative) == typed then
            correct = true
            break
        end
    end
    self.selected = nil
    self:grade(correct)
end

function Watering:advance()
    if not self.answered then
        return
    end
    self.advanceTimer = 0
    if self.water <= 0 then
        self:finish()
        return
    end
    if self.corridor:isEmpty() then
        self:finish()
        return
    end
    self.current = self.corridor:next()
    if not self.current then
        self:finish()
        return
    end
    self.answered = false
    self.selected = nil
    self.lastCorrect = nil
    self.typedAnswer = ""
    self.typedKana = ""
    self.romajiBuffer = ""
    self.imeComposition = ""
    self:buildQuestion()
    self:updateTarget()
    self:refreshTextInput()
end

function Watering:finish()
    self.phase = "done"
    if self.questionIndex > 0 then
        local accuracy = self.correctCount / self.questionIndex
        if accuracy >= 0.7 then
            Mood.express("ohhhh", 2.6)
        elseif accuracy < 0.5 then
            Mood.express("sad", 2.4)
        else
            Mood.express("idle", 1.6)
        end
    end
    if love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(false)
    end
    Save.write(self.save)
    if (self.water or 0) <= 0 then
        self:backToFarm("The watering can is empty. Go to the well to refill it.",
            Theme.colors.gold)
    else
        self:backToFarm("Watering complete — words reviewed.", Theme.colors.teal)
    end
end

function Watering:leave()
    Book:close()
    if love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(false)
    end
end

function Watering:backToFarm(message, color)
    Book:close()
    local FarmState = require("src.states.farm")
    State.switch(FarmState, self.save, { resumePosition = true })
    if message and State.current and State.current.addToast then
        State.current:addToast(message, color or Theme.colors.teal, 4)
    end
end

function Watering:mousepressed(x, y, button)
    if button ~= 1 then
        return
    end
    if Book.isOpen then
        Book:mousepressed(x, y, button)
        if not Book.isOpen then
            self:refreshTextInput()
        end
        return
    end
    if Util.pointInRect(x, y, 1140, 10, 100, 100) then
        self:openBook()
        return
    end
    if self.phase == "opening" then
        return
    end
    if Util.pointInRect(x, y, PANEL.x + PANEL.w - 116, PANEL.y + 8, 100, 26) then
        self:finish()
        return
    end
    if self.answered then
        return
    end
    if self.answerMode == "typing" then
        return
    end
    for index, rect in ipairs(optionRects()) do
        if Util.pointInRect(x, y, rect.x, rect.y, rect.w, rect.h) then
            self:answer(index)
            return
        end
    end
end

function Watering:mousemoved(x, y)
    self.mx = x
    self.my = y
    Book:mousemoved(x, y)
end

function Watering:wheelmoved(dx, dy)
    if Book.isOpen then
        Book:wheelmoved(dx, dy)
    end
end

function Watering:textinput(text)
    if Book.isOpen or not text or text == "" then
        return
    end
    if self.phase ~= "quiz" or self.answered or self.answerMode ~= "typing" or not self.question then
        return
    end

    if self.question.inputKind == "kana" then
        if Util.utf8Length((self.typedKana or "") .. (self.romajiBuffer or "")) >= 32 then
            return
        end
        if Romaji.isRomajiText(text) then
            self.romajiBuffer = (self.romajiBuffer or "") .. text
        else
            local converted = Romaji.toKana(self.romajiBuffer or "", true)
            self.typedKana = (self.typedKana or "") .. converted
            self.romajiBuffer = ""
            self.typedKana = self.typedKana .. text
        end
        self.imeComposition = ""
        local visible = Romaji.toKana(self.romajiBuffer or "", false)
        self.typedAnswer = (self.typedKana or "") .. visible
        return
    end

    -- The English stages accept latin text only; a stray IME commit should not
    -- end up inside an English answer.
    self.imeComposition = ""
    if text:find("[\128-\255]") then
        return
    end
    if Util.utf8Length(self.typedAnswer or "") >= 28 then
        return
    end
    self.typedAnswer = (self.typedAnswer or "") .. text
end

function Watering:textediting(text)
    if Book.isOpen or self.phase ~= "quiz" or self.answered or self.answerMode ~= "typing" or not self.question then
        return
    end
    self.imeComposition = text or ""
end

function Watering:keypressed(key)
    if Book.isOpen then
        Book:keypressed(key)
        if not Book.isOpen then
            self:refreshTextInput()
        end
        return
    end
    if key == "b" and (self.answerMode ~= "typing" or self.answered or self.phase ~= "quiz") then
        self:openBook()
        return
    end
    if self.imeComposition ~= "" and key == "escape" then
        -- Let the Japanese IME cancel its own composition first.
        return
    end
    if key == "escape" then
        self:finish()
        return
    end
    if self.answered then
        if key == "return" or key == "kpenter" or key == "space" then
            self:advance()
        end
        return
    end
    if self.phase ~= "quiz" then
        return
    end
    if self.imeComposition ~= "" and (key == "backspace" or key == "return" or key == "kpenter") then
        -- Let the Japanese IME handle its own composition first.
        return
    end
    if self.answerMode == "typing" then
        if self.question and self.question.inputKind == "kana" then
            if key == "backspace" then
                if (self.romajiBuffer or "") ~= "" then
                    self.romajiBuffer = Util.utf8RemoveLast(self.romajiBuffer)
                    local visible = Romaji.toKana(self.romajiBuffer, false)
                    self.typedAnswer = (self.typedKana or "") .. visible
                else
                    self.typedKana = Util.utf8RemoveLast(self.typedKana or "")
                    self.typedAnswer = self.typedKana
                end
            elseif key == "return" or key == "kpenter" then
                self:submitTyping()
            end
        elseif key == "backspace" then
            self.typedAnswer = Util.utf8RemoveLast(self.typedAnswer or "")
        elseif key == "return" or key == "kpenter" then
            self:submitTyping()
        end
    elseif key == "1" or key == "2" or key == "3" or key == "4" then
        self:answer(tonumber(key))
    end
end

function Watering:update(dt)
    self.time = self.time + dt
    Book:update(dt)
    if Book.isOpen then
        return
    end

    if self.phase ~= "opening" then
        Mood.update(dt)
    end

    if self.phase == "opening" then
        self.openingTimer = self.openingTimer - dt
        if self.openingTimer <= 0 then
            self.phase = "quiz"
            self:updateTarget()
            self:refreshTextInput()
        end
        return
    end

    if self.phase == "quiz" then
        if self.character then
            local arrived = self.character:moveToward(self.targetX, self.targetY, dt, GARDENER_SPEED)
            if arrived then
                self.character:update(dt, 0, 0, GARDENER_SPEED)
            end
        end
        if self.pop then
            self.pop.age = self.pop.age + dt
            self.pop.y = self.pop.y - dt * 18
            if self.pop.age > 0.9 then
                self.pop = nil
            end
        end
        if self.advanceTimer > 0 then
            self.advanceTimer = math.max(0, self.advanceTimer - dt)
            if self.advanceTimer <= 0 then
                self:advance()
            end
        end
    end
end

function Watering:drawHUD()
    FarmArt.drawTopBar()

    local hudText = Theme.dark and { 1, 1, 1, 1 } or HUD_TEXT
    FarmArt.drawIcon("icon_water", 105, 30, 58, 50)
    bargeText(tostring(self.water or self.capacity or 10), 182, 19, 60, hudText)

    FarmArt.drawIcon("icon_flame", 300, 30, 58, 50)
    bargeText(tostring(self.save.streak or 0), 377, 19, 60, hudText)

    FarmArt.drawIcon("icon_coin", 520, 30, 64, 60)
    bargeText(Util.formatNumber(self.save.sunlight or 0), 600, 19, 60, hudText)

    local level = Farm.levelForXp(self.save.xp or 0)
    bargeText("LVL. " .. tostring(level), 850, 19, 60, hudText)

    FarmArt.drawIcon("icon_search", 1038, 40, 48, 50)
    FarmArt.drawIcon("icon_book", 1158, 30, 66, 68)
end

function Watering:drawFarmScene()
    FarmArt.drawGround()

    local currentSlot = self.current and self.current.slotIndex or nil
    for index = 1, 36 do
        local x, y, w, h = farmSlotRect(index)
        local slot = Farm.slot(self.save, index)
        FarmArt.drawGridTile(x, y, w, h, slot.unlocked, false, false)
        if currentSlot == index then
            love.graphics.setColor(1, 0.55, 0.12, 0.30)
            love.graphics.rectangle("fill", x, y, w, h, 7, 7)
            Theme.setColor(Theme.colors.gold)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 7, 7)
        end
    end

    FarmArt.drawWall()
    FarmArt.drawSideScene(self.time)

    for index = 1, 36 do
        local slot = Farm.slot(self.save, index)
        if slot.unlocked and slot.serial then
            local card = self.save.cards[slot.serial]
            local word = card and Cards.wordForCard(card)
            if card and word then
                local x, y, w, h = farmSlotRect(index)
                local progress = Cards.ensureProgress(self.save, card.wordId)
                local stage = SRS.stageFor(progress, progress.target or 10)
                FarmArt.drawPlant(stage, x, y, w, h, self.time, index)
            end
        end
    end

    if self.character then
        FarmArt.drawCharacter(
            self.character.x,
            self.character.y,
            self.character.moving,
            self.character.time,
            1,
            self.save.settings.characterColor,
            Mood.current(),
            nil,
            self.character.direction
        )
    end

    if self.pop then
        local alpha = math.max(0, 1 - self.pop.age / 0.9)
        Theme.text(self.pop.text, self.pop.x - 18, self.pop.y, 12, Theme.withAlpha(self.pop.color, alpha), 36, "center")
    end
end

function Watering:drawChoices()
    local c = ReviewStyle.palette(self.dark)
    local rects = optionRects()
    local kind = self.question.optionKind or "english"
    local optionFont = kind == "kana"
        and (self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH)
        or nil

    for index, option in ipairs(self.question.options) do
        local rect = rects[index]
        local hover = not self.answered
            and Util.pointInRect(self.mx, self.my, rect.x, rect.y, rect.w, rect.h)
        local state = "idle"
        if self.answered then
            if index == self.question.correctIndex then
                state = "correct"
            elseif index == self.selected then
                state = "wrong"
            else
                state = "dim"
            end
        end

        local text
        if kind == "kana" then
            text = option.kana
        else
            text = Util.truncateUtf8(option.english, 34)
        end

        local size = kind == "kana" and 26 or 18
        local maxWidth = rect.w - 32
        if optionFont then
            while size > 16 and Theme.measureWithFont(text, optionFont, size) > maxWidth do
                size = size - 1
            end
        else
            while size > 12 and Theme.measure(text, size) > maxWidth do
                size = size - 1
            end
        end

        ReviewStyle.drawChoice(c, rect, text, {
            hover = hover,
            state = state,
            path = optionFont,
            size = size,
            radius = 14,
        })
    end
end

function Watering:drawTypingAnswer()
    local c = ReviewStyle.palette(self.dark)
    local inputY = PANEL.y + 288
    local inputKind = self.question and self.question.inputKind or "english"
    local box = { x = PANEL.x + 28, y = PANEL.y + 266, w = PANEL.w - 56, h = 134 }
    local centerY = box.y + box.h / 2

    love.graphics.setColor(c.card)
    love.graphics.rectangle("fill", box.x, box.y, box.w, box.h, 16, 16)
    love.graphics.setColor(self.answered
        and (self.lastCorrect and c.correct or c.wrong)
        or c.borderStrong)
    love.graphics.setLineWidth(1.8)
    love.graphics.rectangle("line", box.x + 0.9, box.y + 0.9, box.w - 1.8, box.h - 1.8, 16, 16)

    if inputKind == "kana" then
        local converted, pending = Romaji.toKana(self.romajiBuffer or "", false)
        local text = (self.typedKana or "") .. (converted or "")
        text = canonicalKana(self.current and self.current.word, text)
        local composition = self.imeComposition or ""
        local hasText = text ~= "" or (pending and pending ~= "") or composition ~= ""
        local practicePath = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
        local uiPath = Theme.BOLD_FONT_PATH

        if not hasText then
            local placeholderFont = Theme.font(24)
            Theme.textWithFont(
                "Type the reading in kana...",
                Theme.FONT_PATH,
                PANEL.x + 20,
                centerY - placeholderFont:getHeight() / 2 + 1,
                24,
                c.faint,
                PANEL.w - 40,
                "center"
            )
        else
            local size = 46
            local function measure(segment, path)
                return Theme.measureWithFont(segment, path, size)
            end
            local function totalWidth()
                return measure(text, practicePath)
                    + measure(pending or "", uiPath)
                    + measure(composition, practicePath)
            end
            while size > 18 and totalWidth() > PANEL.w - 80 do
                size = size - 2
            end

            local width = totalWidth()
            local x = PANEL.x + (PANEL.w - width) / 2
            local textFont = Theme.customFont(practicePath, size)
            local textY = centerY - textFont:getHeight() / 2 + 2
            Theme.textWithFont(text, practicePath, x, textY, size, c.text)
            local cursorX = x + measure(text, practicePath)

            if pending and pending ~= "" then
                Theme.textWithFont(pending, uiPath, cursorX, textY, size, c.faint)
                cursorX = cursorX + measure(pending, uiPath)
            end

            if composition ~= "" then
                Theme.textWithFont(composition, practicePath, cursorX, textY, size, c.soft)
                local compositionWidth = measure(composition, practicePath)
                Theme.setColor(Theme.withAlpha(c.accent, 0.65))
                love.graphics.setLineWidth(2)
                love.graphics.line(cursorX, textY + textFont:getHeight() - 5,
                    cursorX + compositionWidth, textY + textFont:getHeight() - 5)
                cursorX = cursorX + compositionWidth
            end

            if not self.answered and hasText and math.floor(self.time * 2) % 2 == 0 then
                Theme.setColor(c.text)
                love.graphics.rectangle("fill", cursorX + 4, centerY - size / 2, 2, size)
            end
        end

        if self.answered and not self.lastCorrect and self.current then
            Theme.textWithFont(
                "Reading: " .. self.current.word.kana,
                Theme.FONT_PATH,
                PANEL.x + 20,
                inputY + 72,
                14,
                c.soft,
                PANEL.w - 40,
                "center"
            )
            Theme.textWithFont(
                "Meaning: " .. self.current.word.english,
                Theme.FONT_PATH,
                PANEL.x + 20,
                inputY + 96,
                12,
                c.faint,
                PANEL.w - 40,
                "center"
            )
        end
        return
    end

    local text = self.typedAnswer or ""
    local display = text
    local size = 46
    local color = c.text
    local placeholder = text == ""
    -- English typed answers and answer reveals stay in the UI font even when a
    -- practice font is selected.
    local fontPath = Theme.BOLD_FONT_PATH
    if placeholder then
        display = "Type your answer..."
        size = 24
        color = c.faint
        fontPath = Theme.FONT_PATH
    end
    while size > 18 and Theme.measureWithFont(display, fontPath, size) > PANEL.w - 80 do
        size = size - 2
    end

    local width = Theme.measureWithFont(display, fontPath, size)
    local x = PANEL.x + (PANEL.w - width) / 2
    local textFont = Theme.customFont(fontPath, size)
    local textY = centerY - textFont:getHeight() / 2 + (placeholder and 1 or 2)
    Theme.textWithFont(display, fontPath, x, textY, size, color)

    if not self.answered and text ~= "" and math.floor(self.time * 2) % 2 == 0 then
        Theme.setColor(c.text)
        love.graphics.rectangle("fill", x + width + 4, centerY - size / 2, 2, size)
    end

    if self.answered and not self.lastCorrect and self.current then
        Theme.textWithFont(
            "Answer: " .. self.current.word.english,
            Theme.FONT_PATH,
            PANEL.x + 20,
            inputY + 82,
            14,
            c.soft,
            PANEL.w - 40,
            "center"
        )
    end
end

function Watering:shouldShowSentence()
    return self.question ~= nil
        and self.question.sentence ~= nil
        and self.answered == true
end

function Watering:drawQuiz()
    local c = ReviewStyle.palette(self.dark)
    Theme.setColor(c.panel)
    love.graphics.rectangle("fill", PANEL.x, PANEL.y, PANEL.w, PANEL.h)
    Theme.setColor(c.border)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", PANEL.x + 0.75, PANEL.y + 0.75, PANEL.w - 1.5, PANEL.h - 1.5)

    local progress = self.current and self.current.progress or nil
    local stars = progress and (progress.stars or 0) or 0
    local target = math.max(1, progress and (progress.target or 10) or 10)

    local waterText
    if self.water and self.capacity then
        waterText = self.water .. " / " .. self.capacity .. " water"
    else
        waterText = ""
    end
    Theme.textWithFont(waterText, Theme.FONT_PATH, PANEL.x + 20, PANEL.y + 12, 10, c.faint)
    Theme.textWithFont(
        "End session",
        Theme.FONT_PATH,
        PANEL.x + PANEL.w - 116,
        PANEL.y + 12,
        10,
        c.soft,
        96,
        "right"
    )
    if self.question then
        Theme.textWithFont(
            StudyStage.label(self.question.stage, self.question.prompt.kind),
            Theme.FONT_PATH,
            PANEL.x + 120,
            PANEL.y + 12,
            9,
            c.faint,
            PANEL.w - 240,
            "center"
        )
    end

    local starGap = 17
    local starY = PANEL.y + 47
    local startX = PANEL.x + PANEL.w / 2 - (target - 1) * starGap / 2
    for index = 1, target do
        Theme.star(
            startX + (index - 1) * starGap,
            starY,
            6.5,
            index <= stars and Theme.colors.gold or c.dotOff
        )
    end

    if not self.question or not self.current then
        return
    end

    local prompt = self.question.prompt
    -- The Japanese word is the object of study, so it follows the practice
    -- font setting. English prompt fallbacks stay in the UI font.
    local wordFont = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
    if prompt.kind == "furigana" then
        Theme.furigana(prompt.text, prompt.ruby, wordFont, PANEL.x + 20, PANEL.y + 88, 52,
            c.text, PANEL.w - 40, "center")
    elseif prompt.kind == "english" then
        Theme.textWithFont(prompt.text, Theme.BOLD_FONT_PATH, PANEL.x + 20, PANEL.y + 76, 28,
            c.text, PANEL.w - 40, "center")
    else
        Theme.textWithFont(prompt.text, wordFont, PANEL.x + 20, PANEL.y + 70, 56,
            c.text, PANEL.w - 40, "center")
    end

    if self:shouldShowSentence() then
        Theme.textWithFont(
            self.question.sentence,
            wordFont,
            PANEL.x + 30,
            PANEL.y + 154,
            20,
            c.soft,
            PANEL.w - 60,
            "center"
        )
    end

    Theme.setColor(c.border)
    love.graphics.rectangle(
        "fill",
        math.floor(PANEL.x + 28),
        math.floor(PANEL.y + 200),
        math.floor(PANEL.w - 56),
        2
    )

    -- The typing layout has a taller answer box. Its instruction sits just a
    -- few pixels lower than the choosing layout, keeping the reference gap.
    local feedbackY = PANEL.y + (self.answerMode == "typing" and 218 or 214)
    if self.answered then
        local message = self.lastCorrect and "Correct!" or "Not quite."
        if self.current.progress.learned then
            message = "Word learned! +5 sunlight"
        end
        Theme.textWithFont(
            message,
            Theme.BOLD_FONT_PATH,
            PANEL.x + 20,
            feedbackY,
            20,
            self.lastCorrect and c.correct or c.wrong,
            PANEL.w - 40,
            "center"
        )
    else
        local instruction = StudyStage.instruction(self.question.stage, self.answerMode)
        Theme.textWithFont(instruction, Theme.FONT_PATH, PANEL.x + 20, feedbackY, 14, c.faint,
            PANEL.w - 40, "center")
    end

    if self.answerMode == "typing" then
        self:drawTypingAnswer()
    else
        self:drawChoices()
    end

    if not self.answered then
        local hint = StudyStage.hint(self.question.stage, self.answerMode)
        Theme.textWithFont(hint, Theme.FONT_PATH, PANEL.x, PANEL.y + 552, 10, c.faint, PANEL.w,
            "center")
    end
end

function Watering:drawOpeningPanel()
    local c = ReviewStyle.palette(self.dark)
    Theme.setColor(c.panel)
    love.graphics.rectangle("fill", PANEL.x, PANEL.y, PANEL.w, PANEL.h)
    Theme.setColor(c.border)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", PANEL.x + 0.75, PANEL.y + 0.75, PANEL.w - 1.5, PANEL.h - 1.5)

    local can = SHOW_WATERING_CAN and loadWateringCan() or nil
    if can then
        local width = 180
        local height = width * can:getHeight() / can:getWidth()
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(can, PANEL.x + PANEL.w / 2 - width / 2, PANEL.y + 72, 0,
            width / can:getWidth(), height / can:getHeight())
    else
        Theme.iconWater(PANEL.x + PANEL.w / 2 - 36, PANEL.y + 110, 72, c.accent)
    end
    Theme.textWithFont(
        self.refilled and "Filling the watering can" or "Watering session",
        Theme.BOLD_FONT_PATH,
        PANEL.x,
        PANEL.y + 220,
        26,
        c.text,
        PANEL.w,
        "center"
    )
    Theme.textWithFont(
        self.refilled
            and "The gardener fills the can at the well before watering the selected words."
            or ("The can has " .. tostring(self.water or 0) .. " water left. Refill at the well."),
        Theme.FONT_PATH,
        PANEL.x + 40,
        PANEL.y + 262,
        14,
        c.soft,
        PANEL.w - 80,
        "center"
    )
end

function Watering:draw()
    self:drawFarmScene()
    self:drawHUD()

    if self.phase == "opening" then
        self:drawOpeningPanel()
    else
        self:drawQuiz()
    end

    if Book.isOpen then
        Book:draw()
    end
end

return Watering
