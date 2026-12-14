local Theme = require("src.theme")
local Util = require("src.util")
local ReviewStyle = require("src.ui.review_style")
local Farm = require("src.farm")
local Dictionary = require("src.dictionary")
local Corridor = require("src.review_corridor")
local StudyQuestion = require("src.study_question")
local StudyStage = require("src.study_stage")
local Romaji = require("src.romaji")
local SRS = require("src.srs")
local Save = require("src.save")
local Audio = require("src.audio")
local Mood = require("src.mood")
local PracticeFonts = require("src.practice_fonts")

local Study = {}

local INPUT_RECT = ReviewStyle.INPUT

local function normalizeAnswer(text)
    text = (text or ""):lower()
    text = text:gsub("%s+", " ")
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    text = text:gsub("[%.%!%?]+$", "")
    return text
end

local function setTextInput(enabled)
    if love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(enabled)
    end
end

function Study:enter(save, options)
    self.save = save
    self.options = options or {}
    self.time = 0
    self.mx = -100
    self.my = -100
    self.dark = save.settings.studyBackground == "dark"
    self.answerMode = save.settings.answerMode == "typing" and "typing" or "choosing"
    self.practiceFont = PracticeFonts.get(save.settings.practiceFont)
    self.typedAnswer = ""
    self.typedKana = ""
    self.romajiBuffer = ""
    self.imeComposition = ""
    self.endless = self.options.endless == true
    self.reviewPool = self.options.pool

    if self.endless then
        if not self.reviewPool or #self.reviewPool == 0 then
            self:backToFarm()
            return
        end
        self.corridor = nil
        self.queue = {}
        self.queueIndex = 0
        self.lastReviewWordId = nil
        self.questionIndex = 0
        self.correctCount = 0
        self.learnedCount = 0
        self.earnedSunlight = 0
        self.mistakeStreak = 0
        self.phase = "quiz"
        self.answered = false
        self.selected = nil
        self.question = nil
        self.current = self:nextReviewItem()
        self:buildQuestion()
        setTextInput(self.answerMode == "typing")
        return
    end

    Farm.ensure(save)
    local pool = Farm.sessionPool(save)
    if #pool == 0 then
        self:backToFarm()
        return
    end

    self.corridor = Corridor.new(pool, 7, os.time())
    self.questionIndex = 0
    self.correctCount = 0
    self.learnedCount = 0
    self.earnedSunlight = 0
    self.mistakeStreak = 0
    self.phase = "quiz"
    self.answered = false
    self.selected = nil
    self.question = nil
    self.current = self.corridor:next()
    self:buildQuestion()
    setTextInput(self.answerMode == "typing")
end

function Study:nextReviewItem()
    if not self.queue or self.queueIndex >= #self.queue then
        self.queue = {}
        for _, item in ipairs(self.reviewPool) do
            self.queue[#self.queue + 1] = item
        end
        Util.shuffle(self.queue)
        self.queueIndex = 0
        if #self.queue > 1 and self.lastReviewWordId
            and self.queue[1].word.id == self.lastReviewWordId
        then
            self.queue[1], self.queue[2] = self.queue[2], self.queue[1]
        end
    end
    self.queueIndex = self.queueIndex + 1
    local item = self.queue[self.queueIndex]
    self.lastReviewWordId = item and item.word.id or nil
    return item
end

function Study:leave()
    setTextInput(false)
end

function Study:refreshTextInput()
    self.answerMode = self.save.settings.answerMode == "typing" and "typing" or "choosing"
    self.dark = self.save.settings.studyBackground == "dark"
    self.practiceFont = PracticeFonts.get(self.save.settings.practiceFont)
    setTextInput(self.phase == "quiz" and not self.answered and self.answerMode == "typing")
end

function Study:buildQuestion()
    self.question = self.current and StudyQuestion.build(self.save, self.current.word, self.current.progress)
    self.typedAnswer = ""
    self.typedKana = ""
    self.romajiBuffer = ""
    self.imeComposition = ""
end

function Study:updateReviewProgress(progress, correct, now, target, wasLearned)
    if wasLearned then
        progress.stars = target
    else
        progress.stars = Util.clamp((progress.stars or 0) + (correct and 1 or -1), 0, target)
    end
    progress.priority = math.max(0, (progress.priority or 0) + (correct and -1 or 1))
    progress.lastWatered = now
    progress.lastSeen = now
    progress.learned = wasLearned or progress.stars >= target
    progress.stage = SRS.stageFor(progress, target)
    if correct then
        progress.correct = (progress.correct or 0) + 1
    else
        progress.wrong = (progress.wrong or 0) + 1
    end
    return {
        learned = progress.learned,
        stars = progress.stars,
        correct = correct,
    }
end

function Study:grade(correct)
    if self.answered or not self.current then
        return
    end
    self.answered = true
    local now = os.time()
    local progress = self.current.progress
    local target = progress.target or 10
    local beforeStage = SRS.stageFor(progress, target)
    local due = SRS.isDue(progress, now)
    local wasLearned = SRS.isLearned(progress, target)
    local result
    if self.endless then
        result = self:updateReviewProgress(progress, correct, now, target, wasLearned)
    else
        result = self.corridor:answer(correct, now)
    end
    local stageAfter = SRS.stageFor(progress, target)
    local learned = result and result.learned and not wasLearned
    self.lastCorrect = correct

    if correct then
        self.correctCount = self.correctCount + 1
        self.mistakeStreak = 0
        local points = 1
        if due and not self.endless then
            points = points + 1
        end
        if stageAfter > beforeStage then
            points = points + 1
        end
        if learned then
            points = points + 5
            self.learnedCount = self.learnedCount + 1
            Farm.addXp(self.save, 10)
        end
        if self.endless and wasLearned then
            -- Reviewing a harvested word is practice, not a new harvest, so
            -- it cannot be used to farm unlimited sunlight.
            points = 0
        end
        if points > 0 then
            Save.award(self.save, points)
        end
        self.earnedSunlight = self.earnedSunlight + points
        if learned then
            Mood.express("ohhhh", 2.4)
            Audio.play("bloom", self.save.settings)
        else
            Mood.express("idle", 1.2)
            Audio.play("correct", self.save.settings)
        end
    else
        self.mistakeStreak = self.mistakeStreak + 1
        Mood.express(self.mistakeStreak >= 2 and "angry" or "sad", 2.0)
        Audio.play("wrong", self.save.settings)
    end

    self.questionIndex = self.questionIndex + 1
    Save.recordStudy(self.save, now)
    Save.write(self.save)
    self:refreshTextInput()
end

function Study:answer(index)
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

function Study:submitTyping()
    if self.phase ~= "quiz" or self.answered or self.answerMode ~= "typing" or not self.question then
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
        for _, reading in ipairs(StudyStage.acceptedKana(self.current.word)) do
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
    local correct = false
    for _, alternative in ipairs(Dictionary.acceptedEnglish(self.current.word)) do
        if normalizeAnswer(alternative) == typed then
            correct = true
            break
        end
    end
    self.selected = nil
    self:grade(correct)
end

function Study:advance()
    if not self.answered then
        return
    end
    if self.endless then
        self.current = self:nextReviewItem()
    else
        if self.corridor:isEmpty() then
            self:finish()
            return
        end
        self.current = self.corridor:next()
        if not self.current then
            self:finish()
            return
        end
    end
    self.answered = false
    self.selected = nil
    self.lastCorrect = nil
    self:buildQuestion()
    self:refreshTextInput()
end

function Study:finish()
    self.phase = "done"
    setTextInput(false)
    self:backToFarm()
end

function Study:backToFarm()
    setTextInput(false)
    local FarmState = require("src.states.farm")
    local State = require("src.state")
    State.switch(FarmState, self.save, { resumePosition = true })
end

function Study:mousepressed(x, y, button)
    if button ~= 1 then
        return
    end
    local back = ReviewStyle.BACK
    if Util.pointInRect(x, y, back.x, back.y, back.w, back.h) then
        self:finish()
        return
    end
    if self.answered then
        self:advance()
        return
    end
    if self.answerMode == "typing" then
        return
    end
    local rects = ReviewStyle.choiceRects(#self.question.options)
    for index, rect in ipairs(rects) do
        if Util.pointInRect(x, y, rect.x, rect.y, rect.w, rect.h) then
            self:answer(index)
            return
        end
    end
end

function Study:mousemoved(x, y)
    self.mx = x
    self.my = y
end

function Study:textinput(text)
    if self.phase ~= "quiz" or self.answered or self.answerMode ~= "typing" or not self.question or not text then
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
    self.imeComposition = ""
    if text:find("[\128-\255]") then
        return
    end
    if Util.utf8Length(self.typedAnswer or "") >= 28 then
        return
    end
    self.typedAnswer = (self.typedAnswer or "") .. text
end

function Study:textediting(text)
    if self.phase ~= "quiz" or self.answered or self.answerMode ~= "typing" then
        return
    end
    self.imeComposition = text or ""
end

function Study:keypressed(key)
    if self.imeComposition ~= "" and key == "escape" then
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
    if self.answerMode == "typing" then
        if self.imeComposition ~= "" and (key == "backspace" or key == "return" or key == "kpenter") then
            return
        end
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

function Study:update(dt)
    self.time = self.time + dt
    Mood.update(dt)
end

local function sessionProgress(self)
    if self.endless then
        local total = math.max(1, #(self.queue or {}))
        local done = (self.queueIndex or 0) - 1 + (self.answered and 1 or 0)
        return math.min(1, done / total)
    end
    local done = (self.questionIndex or 0) + (self.answered and 1 or 0)
    local remaining = self.corridor and self.corridor:remainingCount() or 0
    local total = math.max(1, (self.questionIndex or 0) + remaining)
    return math.min(1, done / total)
end

local function progressDots(self)
    if self.endless then
        local total = math.max(1, #(self.queue or {}))
        local count = math.min(10, total)
        local current = math.max(1, math.min(count,
            math.ceil(((self.queueIndex or 1) / total) * count)))
        return count, current
    end
    return 10, math.min(10, (self.questionIndex or 0) + 1)
end

local function fittedSizeFor(text, path, size, maxWidth, minimum)
    minimum = minimum or 18
    if path then
        while size > minimum and Theme.measureWithFont(text or "", path, size) > maxWidth do
            size = size - 2
        end
    else
        while size > minimum and Theme.measure(text or "", size) > maxWidth do
            size = size - 1
        end
    end
    return size
end

local function drawPrompt(self, c)
    local prompt = self.question.prompt
    local path = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
    if prompt.kind == "furigana" then
        local size = fittedSizeFor(prompt.text, path, 108, 920, 44)
        Theme.furigana(prompt.text, prompt.ruby, path, 140, 230, size, c.text, 1000, "center")
    elseif prompt.kind == "kana" or prompt.kind == "kanji" then
        local size = fittedSizeFor(prompt.text, path, 120, 980, 52)
        Theme.textWithFont(prompt.text, path, 140, 190, size, c.text, 1000, "center")
    else
        local size = fittedSizeFor(prompt.text, nil, 50, 980, 24)
        Theme.text(prompt.text, 140, 230, size, c.text, 1000, "center")
    end
end

local function optionLabel(self, option)
    if self.question.optionKind == "kana" then
        return option.kana
    end
    return option.english
end

local function drawOptions(self, c)
    local rects = ReviewStyle.choiceRects(#self.question.options)
    local isKana = self.question.optionKind == "kana"
    local path = isKana and (self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH) or nil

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

        local text = optionLabel(self, option)
        local size = fittedSizeFor(text, path, isKana and 42 or 28, rect.w - 72, isKana and 22 or 17)
        ReviewStyle.drawChoice(c, rect, text, {
            hover = hover,
            state = state,
            path = path,
            size = size,
        })
    end
end

local function drawTyping(self, c)
    local kana = self.question.inputKind == "kana"
    local path = kana and (self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH) or nil
    local state
    if self.answered then
        state = self.lastCorrect and "correct" or "wrong"
    end

    local composition = kana and (self.imeComposition or "") or ""
    local x, y, w, size = ReviewStyle.drawTypingField(c, INPUT_RECT, self.typedAnswer or "", {
        path = path,
        size = kana and 44 or 36,
        placeholder = kana and "Type the reading" or "Type the answer",
        state = state,
        finished = self.answered,
        composition = composition,
        compositionPath = path,
    })

    if not self.answered and ((self.typedAnswer or "") ~= "" or composition ~= "")
        and math.floor(self.time * 2) % 2 == 0
    then
        love.graphics.setColor(c.text)
        love.graphics.rectangle("fill", x + w + 4, y + 4, 2, size)
    end
end

local function drawQuiz(self)
    local c = ReviewStyle.palette(self.dark)
    ReviewStyle.drawBackground(self.dark)
    ReviewStyle.drawBack(c, self.mx, self.my)
    local dotCount, currentDot = progressDots(self)
    ReviewStyle.drawProgress(c, sessionProgress(self), {
        dotCount = dotCount,
        currentDot = currentDot,
    })

    drawPrompt(self, c)

    if self.answered then
        local correct
        if self.answerMode == "typing" then
            correct = self.lastCorrect == true
        else
            correct = self.selected == self.question.correctIndex
        end
        local message
        if correct then
            message = "Correct!"
        else
            message = "Not quite. " .. tostring(self.current.word.english or "")
        end
        ReviewStyle.drawFeedback(c, message, correct, 392)
    end

    if self.answerMode == "typing" then
        drawTyping(self, c)
    else
        drawOptions(self, c)
    end

    if self.answered then
        ReviewStyle.drawHint(c, "Click or press Enter to continue", ReviewStyle.HINT_Y)
    elseif self.answerMode == "typing" then
        ReviewStyle.drawHint(c, "Press Enter to check", ReviewStyle.HINT_Y)
    end
end

function Study:draw()
    if not self.current or not self.question then
        return
    end
    drawQuiz(self)
end

return Study

