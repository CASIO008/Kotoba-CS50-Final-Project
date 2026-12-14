local Theme = require("src.theme")
local Util = require("src.util")
local ReviewStyle = require("src.ui.review_style")
local Kana = require("src.kana")
local Save = require("src.save")
local SRS = require("src.srs")
local Audio = require("src.audio")
local Mood = require("src.mood")
local PracticeFonts = require("src.practice_fonts")
local Romaji = require("src.romaji")

local KanaQuiz = {
    isOpen = false,
}

local INPUT_RECT = ReviewStyle.INPUT

local function setTextInput(enabled)
    if love and love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(enabled)
    end
end

local function normalizeRomaji(text)
    text = (text or ""):lower()
    text = text:gsub("%s+", ""):gsub("　", "")
    text = text:gsub("[%.,%!%?]+$", "")
    return text
end

-- Common alternate romanizations that players may have learned elsewhere.
-- The key is the normalized kana reading so katakana entries work too.
local KANA_ROMAJI_ALIASES = {
    ["し"] = { "si" },
    ["ち"] = { "ti" },
    ["つ"] = { "tu" },
    ["ふ"] = { "hu" },
    ["じ"] = { "zi" },
    ["ぢ"] = { "di" },
    ["づ"] = { "du" },
    ["を"] = { "o" },
    ["ん"] = { "nn" },
    ["しゃ"] = { "sya" },
    ["しゅ"] = { "syu" },
    ["しょ"] = { "syo" },
    ["ちゃ"] = { "tya", "cya" },
    ["ちゅ"] = { "tyu", "cyu" },
    ["ちょ"] = { "tyo", "cyo" },
    ["じゃ"] = { "zya", "jya" },
    ["じゅ"] = { "zyu", "jyu" },
    ["じょ"] = { "zyo", "jyo" },
}

local function appendAliases(list, source)
    if type(source) == "string" then
        list[#list + 1] = source
    elseif type(source) == "table" then
        for _, value in ipairs(source) do
            if type(value) == "string" then
                list[#list + 1] = value
            end
        end
    end
end

local function romajiMatches(entry, typed)
    local value = normalizeRomaji(typed)
    if value == "" then
        return false
    end

    local accepted = { entry.romaji }
    appendAliases(accepted, entry.romajiAliases)
    appendAliases(accepted, entry.aliases)
    local extra = KANA_ROMAJI_ALIASES[Romaji.normalizeKana(entry.kana)]
    if extra then
        for _, alias in ipairs(extra) do
            accepted[#accepted + 1] = alias
        end
    end

    for _, alias in ipairs(accepted) do
        if normalizeRomaji(alias) == value then
            return true
        end
    end

    -- Fall back to the converter so Kunrei-shiki spellings such as "si",
    -- "ti", "tu" and "hu" are accepted when they resolve to the same kana.
    local converted = Romaji.toKana(value, true)
    if converted ~= "" and Romaji.normalizeKana(converted) == Romaji.normalizeKana(entry.kana) then
        return true
    end
    return false
end

local function kanaMatches(entry, typed)
    local value = Romaji.normalizeKana(typed)
    if value == "" then
        return false
    end

    local accepted = { entry.kana }
    appendAliases(accepted, entry.kanaAliases)
    appendAliases(accepted, entry.aliases)
    for _, alias in ipairs(accepted) do
        if Romaji.normalizeKana(alias) == value then
            return true
        end
    end
    return false
end

local function isKanaDirection(question)
    return question and question.direction == "romaji_to_kana"
end

local function fittedSize(text, path, size, maxWidth, minimum)
    minimum = minimum or 14
    while size > minimum and Theme.measureWithFont(text, path, size) > maxWidth do
        size = size - 2
    end
    return size
end

local CORRIDOR_SIZE = 7
local AUTO_ADVANCE_TIME = 0.5
local SHAKE_AMPLITUDE = 6

-- Mirrors the planting corridor: seven kana are active at a time and the
-- reserve only moves forward when one of them is learned.
function KanaQuiz:setupCorridor(pool)
    self.corridor = {}
    self.reserve = {}
    self.lastId = nil
    local limit = math.min(CORRIDOR_SIZE, #pool)
    for index = 1, #pool do
        if index <= limit then
            self.corridor[#self.corridor + 1] = pool[index]
        else
            self.reserve[#self.reserve + 1] = pool[index]
        end
    end
end

function KanaQuiz:pickCorridorEntry()
    if #self.corridor == 0 then
        return nil
    end

    local sorted = {}
    for _, entry in ipairs(self.corridor) do
        sorted[#sorted + 1] = entry
    end
    table.sort(sorted, function(a, b)
        local pa = Kana.getProgress(self.save, a.id)
        local pb = Kana.getProgress(self.save, b.id)
        local sa = pa and (pa.stars or 0) or 0
        local sb = pb and (pb.stars or 0) or 0
        if sa ~= sb then
            return sa < sb
        end
        return a.index < b.index
    end)

    local choice = sorted[1]
    if #sorted > 1 and choice.id == self.lastId then
        choice = sorted[2]
    end
    self.lastId = choice.id
    return choice
end

function KanaQuiz:promoteCorridor()
    if not self.entry then
        return
    end
    for index = #self.corridor, 1, -1 do
        if self.corridor[index].id == self.entry.id then
            table.remove(self.corridor, index)
            break
        end
    end
    if #self.reserve > 0 then
        self.corridor[#self.corridor + 1] = table.remove(self.reserve, 1)
    end
end

function KanaQuiz:open(save, queue, options)
    if not queue or #queue == 0 then
        return false
    end
    self.save = save
    self.options = options or {}
    self.kind = self.options.kind or "basic"
    self.review = self.options.review == true

    if self.review then
        self.queue = queue
    else
        local target = save.kana.target or Kana.TARGET
        local pool = {}
        for _, entry in ipairs(queue) do
            local progress = Kana.getProgress(save, entry.id)
            if not SRS.isLearned(progress, target) then
                pool[#pool + 1] = entry
            end
        end
        if #pool == 0 then
            return false
        end
        self.queue = pool
        self:setupCorridor(pool)
    end

    self.index = 1
    self.correctCount = 0
    self.answeredCount = 0
    self.mistakeStreak = 0
    self.learnedCount = 0
    self.shakeTimer = 0
    self.advanceTimer = 0
    self.mx = -100
    self.my = -100
    self.time = 0
    self.isOpen = true
    self.callback = self.options.onComplete
    self:syncSettings()
    self:loadCurrent()
    return true
end

function KanaQuiz:syncSettings()
    local settings = self.save and self.save.settings or {}
    self.answerMode = settings.answerMode == "typing" and "typing" or "choosing"
    self.dark = settings.studyBackground == "dark"
    self.practiceFont = PracticeFonts.get(settings.practiceFont)
end

function KanaQuiz:refreshTextInput()
    self:syncSettings()
    local enabled = self.isOpen
        and self.answerMode == "typing"
        and not self.answered
        and self.entry ~= nil
    setTextInput(enabled)
end

function KanaQuiz:loadCurrent()
    if self.review then
        self.entry = self.queue[self.index]
    else
        self.entry = self:pickCorridorEntry()
    end
    if not self.entry then
        self:close()
        return
    end
    self.progress = Kana.getProgress(self.save, self.entry.id)
    self.question = Kana.buildQuestion(self.save, self.entry, self.kind)
    self.selected = nil
    self.answered = false
    self.lastCorrect = nil
    self.justLearned = false
    self.shakeTimer = 0
    self.advanceTimer = 0
    self.typedAnswer = ""
    self.typedKana = ""
    self.romajiBuffer = ""
    self.imeComposition = ""
    self.wasLearned = SRS.isLearned(self.progress, self.save.kana.target)
    self:syncSettings()
    self:refreshTextInput()
end

function KanaQuiz:grade(correct)
    if self.answered or not self.entry then
        return
    end
    self.answered = true
    self.lastCorrect = correct
    self.answeredCount = (self.answeredCount or 0) + 1

    local now = os.time()
    local progress, justLearned = Kana.record(self.save, self.entry.id, correct, now)
    self.progress = progress or self.progress
    self.justLearned = justLearned == true
    Save.recordStudy(self.save, now)
    Save.write(self.save)

    if correct then
        self.mistakeStreak = 0
        self.correctCount = self.correctCount + 1
        if justLearned then
            self.learnedCount = self.learnedCount + 1
            Mood.express("ohhhh", 2.4)
        else
            Mood.express("idle", 1.2)
        end
        Audio.play("correct", self.save.settings)
    else
        self.mistakeStreak = (self.mistakeStreak or 0) + 1
        if self.mistakeStreak >= 2 then
            Mood.express("angry", 2.2)
        else
            Mood.express("sad", 2.0)
        end
        self.shakeTimer = AUTO_ADVANCE_TIME
        Audio.play("wrong", self.save.settings)
    end

    self.advanceTimer = AUTO_ADVANCE_TIME

    self:refreshTextInput()
end

function KanaQuiz:choose(index)
    if not self.isOpen or self.answered or not self.question then
        return
    end
    index = tonumber(index)
    if not index or not self.question.options[index] then
        return
    end
    self.selected = index
    self:grade(index == self.question.correctIndex)
end

function KanaQuiz:submitTyping()
    if not self.isOpen or self.answered or self.answerMode ~= "typing" or not self.question then
        return
    end

    if isKanaDirection(self.question) then
        local converted, pending = Romaji.toKana(self.romajiBuffer or "", true)
        self.typedKana = (self.typedKana or "") .. converted
        self.romajiBuffer = pending or ""
        local answer = (self.typedKana or "") .. (self.romajiBuffer or "")
        if answer == "" then
            answer = self.typedAnswer or ""
        end
        self.typedAnswer = answer
        if Romaji.normalizeKana(answer) == "" then
            return
        end
        self.imeComposition = ""
        self.selected = nil
        self:grade(kanaMatches(self.entry, answer))
        return
    end

    local typed = normalizeRomaji(self.typedAnswer)
    if typed == "" then
        return
    end
    self.imeComposition = ""
    self.selected = nil
    self:grade(romajiMatches(self.entry, typed))
end

function KanaQuiz:advance()
    if not self.isOpen then
        return
    end
    if not self.review then
        if self.justLearned then
            self:promoteCorridor()
        end
        self:loadCurrent()
        return
    end
    self.index = self.index + 1
    if self.index > #self.queue then
        self:close()
        return
    end
    self:loadCurrent()
end

function KanaQuiz:close()
    if not self.isOpen then
        return
    end
    self.isOpen = false
    self.shakeTimer = 0
    self.advanceTimer = 0
    setTextInput(false)
    Audio.play("click", self.save and self.save.settings)
    Save.write(self.save)
    local callback = self.callback
    local summary = {
        correct = self.correctCount,
        total = self.answeredCount or 0,
        learned = self.learnedCount,
    }
    self.callback = nil
    if callback then
        callback(summary)
    end
end

function KanaQuiz:optionAt(x, y)
    local rects = ReviewStyle.choiceRects(#(self.question and self.question.options or {}))
    for index, rect in ipairs(rects) do
        if Util.pointInRect(x, y, rect.x, rect.y, rect.w, rect.h) then
            return index
        end
    end
    return nil
end

function KanaQuiz:mousepressed(x, y, button)
    if not self.isOpen or button ~= 1 then
        return
    end

    local back = ReviewStyle.BACK
    if Util.pointInRect(x, y, back.x, back.y, back.w, back.h) then
        self:close()
        return
    end

    if self.answered then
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

function KanaQuiz:mousemoved(x, y)
    self.mx = x
    self.my = y
end

function KanaQuiz:update(dt)
    if not self.isOpen then
        return
    end
    self.time = self.time + dt
    if self.shakeTimer > 0 then
        self.shakeTimer = math.max(0, self.shakeTimer - dt)
    end
    if self.advanceTimer > 0 then
        self.advanceTimer = math.max(0, self.advanceTimer - dt)
        if self.advanceTimer <= 0 then
            self:advance()
        end
    end
end

function KanaQuiz:textinput(text)
    if not self.isOpen or self.answered or self.answerMode ~= "typing" or not self.question then
        return
    end
    if not text or text == "" then
        return
    end

    if isKanaDirection(self.question) then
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

    -- Romaji answers are latin-only. A stray Japanese IME commit must not end
    -- up inside the answer field.
    self.imeComposition = ""
    if text:find("[\128-\255]") then
        return
    end
    if Util.utf8Length(self.typedAnswer or "") >= 28 then
        return
    end
    self.typedAnswer = (self.typedAnswer or "") .. text
end

function KanaQuiz:textediting(text)
    if not self.isOpen or self.answered or self.answerMode ~= "typing" or not self.question then
        return
    end
    if isKanaDirection(self.question) then
        self.imeComposition = text or ""
    else
        self.imeComposition = ""
    end
end

function KanaQuiz:keypressed(key, scancode, isrepeat)
    if not self.isOpen then
        return
    end

    if self.imeComposition ~= ""
        and (key == "escape" or key == "backspace" or key == "return" or key == "kpenter")
    then
        -- Let the Japanese IME cancel or commit its own composition first.
        return
    end

    if key == "escape" then
        self:close()
        return
    end

    if self.answered then
        return
    end

    if self.answerMode == "typing" then
        if isKanaDirection(self.question) then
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
        else
            if key == "backspace" then
                self.typedAnswer = Util.utf8RemoveLast(self.typedAnswer or "")
            elseif (key == "return" or key == "kpenter") and not isrepeat then
                self:submitTyping()
            end
        end
    elseif key == "1" or key == "2" or key == "3" or key == "4" then
        if not isrepeat then
            self:choose(tonumber(key))
        end
    end
end

local function drawPrompt(self, c)
    local text
    local path
    local size
    if isKanaDirection(self.question) then
        text = self.entry.romaji
        path = Theme.BOLD_FONT_PATH
        size = 120
    else
        text = self.entry.kana
        path = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
        size = 120
    end
    size = fittedSize(text, path, size, 980, 60)
    local shakeX = 0
    if (self.shakeTimer or 0) > 0 then
        shakeX = math.sin(self.shakeTimer * 55) * SHAKE_AMPLITUDE
    end
    Theme.textWithFont(text, path, 140 + shakeX, 190, size, c.text, 1000, "center")
end

local KANA_PROGRESS_Y = 160

-- The ten squares above the prompt show this kana's own progress. The tenth
-- filled square marks the kana as learned and turns it black on the chart.
local function drawKanaProgress(self, c)
    local target = self.save.kana and self.save.kana.target or 10
    local filled = self.progress and (self.progress.stars or 0) or 0
    filled = math.max(0, math.min(target, filled))
    local box, gap = 14, 8
    local width = target * box + (target - 1) * gap
    local x = (Theme.BASE_W - width) / 2

    for index = 1, target do
        Theme.setColor(index <= filled and c.text or c.dotOff)
        love.graphics.rectangle("fill", x + (index - 1) * (box + gap),
            KANA_PROGRESS_Y, box, box, 3, 3)
    end
end

local function drawOptions(self, c)
    local rects = ReviewStyle.choiceRects(#self.question.options)
    local kanaOptions = isKanaDirection(self.question)
    local path = kanaOptions
        and (self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH)
        or Theme.BOLD_FONT_PATH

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

        local text = kanaOptions and option.kana or option.romaji
        local size = fittedSize(text, path, kanaOptions and 44 or 34, rect.w - 72, 20)
        ReviewStyle.drawChoice(c, rect, text, {
            hover = hover,
            state = state,
            path = path,
            size = size,
        })
    end
end

local function drawTyping(self, c)
    local kana = isKanaDirection(self.question)
    local path = kana
        and (self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH)
        or Theme.BOLD_FONT_PATH
    local state
    if self.answered then
        state = self.lastCorrect and "correct" or "wrong"
    end

    local composition = kana and (self.imeComposition or "") or ""
    local x, y, w, size = ReviewStyle.drawTypingField(c, INPUT_RECT, self.typedAnswer or "", {
        path = path,
        size = kana and 44 or 36,
        placeholder = kana and "Type the kana" or "Type the romaji",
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
    local correct = self.lastCorrect == true
    local message
    if correct then
        message = "Correct!  " .. self.entry.kana .. " = " .. self.entry.romaji
    else
        message = "Not quite.  " .. self.entry.kana .. " = " .. self.entry.romaji
    end
    ReviewStyle.drawFeedback(c, message, correct, 392)
end

function KanaQuiz:draw()
    if not self.isOpen or not self.entry or not self.question then
        return
    end

    local c = ReviewStyle.palette(self.dark)
    ReviewStyle.drawBackground(self.dark)
    ReviewStyle.drawBack(c, self.mx, self.my)

    local progress
    if self.review then
        local total = math.max(1, #self.queue)
        progress = ((self.index - 1) + (self.answered and 1 or 0)) / total
    else
        local learned, total = Kana.completion(self.save, self.entry.script, self.kind)
        progress = total > 0 and learned / total or 0
    end
    ReviewStyle.drawProgress(c, progress, { dots = false })

    drawPrompt(self, c)
    drawKanaProgress(self, c)

    if self.answered then
        drawFeedback(self, c)
    end

    if self.answerMode == "typing" then
        drawTyping(self, c)
    else
        drawOptions(self, c)
    end

    if not self.answered and self.answerMode == "typing" then
        ReviewStyle.drawHint(c, "Press Enter to check", ReviewStyle.HINT_Y)
    end
end

return KanaQuiz

