local Theme = require("src.theme")
local Util = require("src.util")
local ReviewStyle = require("src.ui.review_style")
local Dictionary = require("src.dictionary")
local Audio = require("src.audio")
local Mood = require("src.mood")
local PracticeFonts = require("src.practice_fonts")
local Romaji = require("src.romaji")
local Save = require("src.save")

local GrammarQuiz = {
    isOpen = false,
}

local INPUT_RECT = ReviewStyle.INPUT
local PER_PATTERN = 2
local ADVANCE_CORRECT = 1.6
local ADVANCE_WRONG = 2.6

local function setTextInput(enabled)
    if love and love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(enabled)
    end
end

local function fittedSize(text, path, size, maxWidth, minimum)
    minimum = minimum or 18
    while size > minimum and Theme.measureWithFont(text, path, size) > maxWidth do
        size = size - 2
    end
    return size
end

local function normalizeKana(text)
    return Romaji.normalizeKana(text or "")
end

local function acceptedAnswers(exercise)
    local answers = { exercise.answer }
    for _, alias in ipairs(exercise.answers or {}) do
        answers[#answers + 1] = alias
    end
    if exercise.answer == "を" then
        answers[#answers + 1] = "お"
    end
    return answers
end

local function buildQueue(options)
    options = options or {}
    local queue = {}
    for _, note in ipairs(Dictionary.grammar) do
        local exercises = note.exercises or {}
        if options.patternId == note.id then
            for _, exercise in ipairs(exercises) do
                queue[#queue + 1] = { note = note, exercise = exercise }
            end
            break
        end
        if #exercises > 0 then
            local choices = {}
            for _, exercise in ipairs(exercises) do
                choices[#choices + 1] = { note = note, exercise = exercise }
            end
            Util.shuffle(choices)
            for index = 1, math.min(PER_PATTERN, #choices) do
                queue[#queue + 1] = choices[index]
            end
        end
    end
    Util.shuffle(queue)
    return queue
end

function GrammarQuiz:enter(save, options)
    self.save = save
    self.options = options or {}
    self.time = 0
    self.mx = -100
    self.my = -100
    self.queue = buildQueue(self.options)
    if #self.queue == 0 then
        self:backToFarm()
        return
    end
    self.index = 1
    self.correctCount = 0
    self.answeredCount = 0
    self.isOpen = true
    self:syncSettings()
    self:loadCurrent()
end

function GrammarQuiz:leave()
    self.isOpen = false
    setTextInput(false)
end

function GrammarQuiz:syncSettings()
    local settings = self.save and self.save.settings or {}
    self.answerMode = settings.answerMode == "typing" and "typing" or "choosing"
    self.dark = settings.studyBackground == "dark"
    self.practiceFont = PracticeFonts.get(settings.practiceFont)
end

function GrammarQuiz:refreshTextInput()
    setTextInput(self.isOpen
        and self.answerMode == "typing"
        and not self.answered
        and self.item ~= nil)
end

function GrammarQuiz:loadCurrent()
    self.item = self.queue[self.index]
    if not self.item then
        self:close()
        return
    end
    self.note = self.item.note
    self.exercise = self.item.exercise
    self.answered = false
    self.selected = nil
    self.lastCorrect = nil
    self.advanceTimer = 0
    self.typedAnswer = ""
    self.typedKana = ""
    self.romajiBuffer = ""
    self.imeComposition = ""

    -- Shuffle the visible choices so replaying a pattern does not train a
    -- position memory instead of the grammar form.
    self.questionOptions = {}
    for _, option in ipairs(self.exercise.choices or {}) do
        self.questionOptions[#self.questionOptions + 1] = option
    end
    local found = false
    for _, option in ipairs(self.questionOptions) do
        if option == self.exercise.answer then
            found = true
            break
        end
    end
    if not found then
        self.questionOptions[#self.questionOptions + 1] = self.exercise.answer
    end
    Util.shuffle(self.questionOptions)
    self.correctIndex = 1
    for index, option in ipairs(self.questionOptions) do
        if option == self.exercise.answer then
            self.correctIndex = index
            break
        end
    end
    self:syncSettings()
    self:refreshTextInput()
end

function GrammarQuiz:grade(correct)
    if self.answered or not self.item then
        return
    end
    self.answered = true
    self.lastCorrect = correct == true
    self.answeredCount = self.answeredCount + 1
    if self.lastCorrect then
        self.correctCount = self.correctCount + 1
        Audio.play("correct", self.save.settings)
        Mood.express("idle", 1.2)
    else
        Audio.play("wrong", self.save.settings)
        Mood.express("sad", 2.0)
    end
    self.advanceTimer = self.lastCorrect and ADVANCE_CORRECT or ADVANCE_WRONG
    Save.recordStudy(self.save, os.time())
    Save.write(self.save)
    self:refreshTextInput()
end

function GrammarQuiz:choose(index)
    if not self.isOpen or self.answered then
        return
    end
    index = tonumber(index)
    if not index or not self.questionOptions[index] then
        return
    end
    self.selected = index
    self:grade(index == self.correctIndex)
end

function GrammarQuiz:submitTyping()
    if not self.isOpen or self.answered or self.answerMode ~= "typing" then
        return
    end
    local converted, pending = Romaji.toKana(self.romajiBuffer or "", true)
    self.typedKana = (self.typedKana or "") .. converted
    self.romajiBuffer = pending or ""
    local answer = (self.typedKana or "") .. (self.romajiBuffer or "")
    self.typedAnswer = answer
    local normalized = normalizeKana(answer)
    if normalized == "" then
        return
    end
    local correct = false
    for _, accepted in ipairs(acceptedAnswers(self.exercise)) do
        if normalizeKana(accepted) == normalized then
            correct = true
            break
        end
    end
    self.imeComposition = ""
    self.selected = nil
    self:grade(correct)
end

function GrammarQuiz:advance()
    if not self.isOpen then
        return
    end
    self.index = self.index + 1
    if self.index > #self.queue then
        self:close()
        return
    end
    self:loadCurrent()
end

function GrammarQuiz:backToFarm()
    local summary = {
        correct = self.correctCount or 0,
        total = self.answeredCount or 0,
    }
    self.isOpen = false
    setTextInput(false)
    Save.write(self.save)
    local FarmState = require("src.states.farm")
    local State = require("src.state")
    State.switch(FarmState, self.save, {
        resumePosition = true,
        grammarSummary = summary,
    })
end

function GrammarQuiz:close()
    if not self.isOpen then
        return
    end
    self:backToFarm()
end

function GrammarQuiz:optionAt(x, y)
    local rects = ReviewStyle.choiceRects(#(self.questionOptions or {}))
    for index, rect in ipairs(rects) do
        if Util.pointInRect(x, y, rect.x, rect.y, rect.w, rect.h) then
            return index
        end
    end
    return nil
end

function GrammarQuiz:mousepressed(x, y, button)
    if not self.isOpen or button ~= 1 then
        return
    end
    local back = ReviewStyle.BACK
    if Util.pointInRect(x, y, back.x, back.y, back.w, back.h) then
        self:close()
        return
    end
    if self.answered then
        self:advance()
        return
    end
    if self.answerMode == "typing" then
        return
    end
    local index = self:optionAt(x, y)
    if index then
        self:choose(index)
    end
end

function GrammarQuiz:mousemoved(x, y)
    self.mx = x
    self.my = y
end

function GrammarQuiz:update(dt)
    if not self.isOpen then
        return
    end
    self.time = self.time + dt
    if self.advanceTimer > 0 then
        self.advanceTimer = math.max(0, self.advanceTimer - dt)
        if self.advanceTimer <= 0 then
            self:advance()
        end
    end
end

function GrammarQuiz:textinput(text)
    if not self.isOpen or self.answered or self.answerMode ~= "typing" or not text or text == "" then
        return
    end
    if Romaji.isRomajiText(text) then
        if Util.utf8Length((self.typedKana or "") .. (self.romajiBuffer or "")) >= 32 then
            return
        end
        self.romajiBuffer = (self.romajiBuffer or "") .. text
    else
        local converted = Romaji.toKana(self.romajiBuffer or "", true)
        self.typedKana = (self.typedKana or "") .. converted .. text
        self.romajiBuffer = ""
    end
    self.imeComposition = ""
    local visible = Romaji.toKana(self.romajiBuffer or "", false)
    self.typedAnswer = (self.typedKana or "") .. visible
end

function GrammarQuiz:textediting(text)
    if not self.isOpen or self.answered or self.answerMode ~= "typing" then
        return
    end
    self.imeComposition = text or ""
end

function GrammarQuiz:keypressed(key, scancode, isrepeat)
    if not self.isOpen then
        return
    end
    if self.imeComposition ~= ""
        and (key == "escape" or key == "backspace" or key == "return" or key == "kpenter")
    then
        return
    end
    if key == "escape" then
        self:close()
        return
    end
    if self.answered then
        if key == "return" or key == "kpenter" or key == "space" then
            self:advance()
        end
        return
    end
    if self.answerMode == "typing" then
        if key == "backspace" then
            if (self.romajiBuffer or "") ~= "" then
                self.romajiBuffer = Util.utf8RemoveLast(self.romajiBuffer)
                local visible = Romaji.toKana(self.romajiBuffer, false)
                self.typedAnswer = (self.typedKana or "") .. visible
            else
                self.typedKana = Util.utf8RemoveLast(self.typedKana or "")
                self.typedAnswer = self.typedKana
            end
        elseif (key == "return" or key == "kpenter") and not isrepeat then
            self:submitTyping()
        end
    elseif key == "1" or key == "2" or key == "3" or key == "4" then
        if not isrepeat then
            self:choose(tonumber(key))
        end
    end
end

local function drawSentence(self, c)
    local exercise = self.exercise
    local path = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
    local before = exercise.before or ""
    local after = exercise.after or ""
    local answer = exercise.answer or ""
    local shown = self.answered and answer or ""
    local size = 46
    local boxHeight = size * 1.18

    local function measure(text)
        return Theme.measureWithFont(text, path, size)
    end

    local function blankWidth()
        return math.max(measure(answer), size * 2.1)
    end

    while size > 24 and measure(before) + blankWidth() + measure(after) > 1000 do
        size = size - 2
        boxHeight = size * 1.18
    end

    local gap = 10
    local total = measure(before) + blankWidth() + measure(after) + gap * 2
    local x = (Theme.BASE_W - total) / 2
    local baseline = 190
    local textY = baseline

    Theme.textWithFont(before, path, x, textY, size, c.text)
    local blankX = x + measure(before) + gap
    local width = blankWidth()
    local boxY = textY + size * 0.10

    if self.answered then
        love.graphics.setColor(c.card)
        love.graphics.rectangle("fill", blankX, boxY, width, boxHeight, 8, 8)
        love.graphics.setColor(c.borderStrong)
        love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", blankX + 0.75, boxY + 0.75,
            width - 1.5, boxHeight - 1.5, 8, 8)
        Theme.textWithFont(shown, path, blankX, textY, size, c.text, width, "center")
    else
        love.graphics.setColor(c.card)
        love.graphics.rectangle("fill", blankX, boxY, width, boxHeight, 8, 8)
        love.graphics.setColor(c.borderStrong)
        love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", blankX + 0.75, boxY + 0.75,
            width - 1.5, boxHeight - 1.5, 8, 8)
        Theme.text("?", blankX, boxY + boxHeight / 2 - 15, 26, c.faint, width, "center")
    end

    Theme.textWithFont(after, path, blankX + width + gap, textY, size, c.text)
end

local function drawOptions(self, c)
    local path = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
    local rects = ReviewStyle.choiceRects(#self.questionOptions)
    for index, option in ipairs(self.questionOptions) do
        local rect = rects[index]
        local hover = not self.answered
            and Util.pointInRect(self.mx, self.my, rect.x, rect.y, rect.w, rect.h)
        local state = "idle"
        if self.answered then
            if index == self.correctIndex then
                state = "correct"
            elseif index == self.selected then
                state = "wrong"
            else
                state = "dim"
            end
        end
        local size = fittedSize(option, path, 38, rect.w - 64, 20)
        ReviewStyle.drawChoice(c, rect, option, {
            hover = hover,
            state = state,
            path = path,
            size = size,
        })
    end
end

local function drawTyping(self, c)
    local path = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
    local state
    if self.answered then
        state = self.lastCorrect and "correct" or "wrong"
    end
    local composition = self.imeComposition or ""
    local x, y, w, size = ReviewStyle.drawTypingField(c, INPUT_RECT, self.typedAnswer or "", {
        path = path,
        size = 42,
        placeholder = "Type the missing particle or form",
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

local function drawFeedback(self, c)
    if not self.answered then
        return
    end
    local correct = self.lastCorrect == true
    local message
    if correct then
        message = "Correct!"
    else
        message = "Not quite — the answer is " .. (self.exercise.answer or "") .. "."
    end
    ReviewStyle.drawFeedback(c, message, correct, 350)

    local translation = self.exercise.translation
    if translation and translation ~= "" then
        Theme.text(translation, 0, 300, 16, c.soft, Theme.BASE_W, "center")
    end

    local explanation = self.exercise.explanation
    if explanation and explanation ~= "" then
        local y = self.answerMode == "typing" and 604 or 650
        Theme.text(explanation, 100, y, 12, c.faint, Theme.BASE_W - 200, "center")
    end
end

function GrammarQuiz:draw()
    if not self.isOpen or not self.item then
        return
    end
    local c = ReviewStyle.palette(self.dark)
    ReviewStyle.drawBackground(self.dark)
    ReviewStyle.drawBack(c, self.mx, self.my)

    local progress = ((self.index - 1) + (self.answered and 1 or 0)) / math.max(1, #self.queue)
    ReviewStyle.drawProgress(c, progress, { dots = false })
    Theme.text(tostring(self.index) .. " / " .. tostring(#self.queue),
        Theme.BASE_W - 180, 58, 11, c.faint, 140, "right")

    -- The grammar note names the target form, so it would reveal the answer if
    -- shown above an unanswered sentence. Keep it hidden until the feedback.
    if self.answered then
        Theme.text(self.note.title, 0, 96, 14, c.soft, Theme.BASE_W, "center")
    end
    drawSentence(self, c)
    drawFeedback(self, c)

    if self.answerMode == "typing" then
        drawTyping(self, c)
        if not self.answered then
            ReviewStyle.drawHint(c, "Type the missing form and press Enter", ReviewStyle.HINT_Y)
        end
    else
        drawOptions(self, c)
        if not self.answered then
            Theme.text("Choose the missing form", 0, ReviewStyle.HINT_Y, 11,
                c.faint, Theme.BASE_W, "center")
        end
    end
end

return GrammarQuiz
