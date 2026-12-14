local Theme = require("src.theme")
local Util = require("src.util")
local ReviewStyle = require("src.ui.review_style")
local Challenge = require("src.merchant_challenge")
local Cards = require("src.cards")
local Save = require("src.save")
local State = require("src.state")
local Audio = require("src.audio")
local Mood = require("src.mood")
local PracticeFonts = require("src.practice_fonts")

local MerchantChallenge = {}

local INPUT_RECT = ReviewStyle.INPUT

local function setTextInput(enabled)
    if love.keyboard and love.keyboard.setTextInput then
        love.keyboard.setTextInput(enabled)
    end
end

local function fittedSize(text, path, size, maxWidth, minimum)
    minimum = minimum or 24
    while size > minimum and Theme.measureWithFont(text or "", path, size) > maxWidth do
        size = size - 2
    end
    return size
end

function MerchantChallenge:enter(save)
    self.save = save
    self.time = 0
    self.mx = -100
    self.my = -100
    self.dark = save.settings.studyBackground == "dark"
    self.practiceFont = PracticeFonts.get(save.settings and save.settings.practiceFont)
    self.rewardPack = Challenge.rewardPack(save)
    self.questions = {}
    self.index = 1
    self.correctCount = 0
    self.answeredCount = 0
    self.typedAnswer = ""
    self.imeComposition = ""
    self.lastCorrect = nil
    self.submittedAnswer = nil
    self.missed = {}
    self.rewardGranted = false
    self.rewardCards = nil
    self.success = false
    setTextInput(false)

    if not self.rewardPack then
        self:backToFarm("No reward pack is available right now.", Theme.colors.coralDark)
        return
    end
    if not Challenge.canOfferTest(save) then
        self:backToFarm(
            "The merchant test unlocks after your first learned word and only while the next pack is out of reach.",
            Theme.colors.coralDark)
        return
    end
    self:startChallenge()
end

function MerchantChallenge:leave()
    setTextInput(false)
end

function MerchantChallenge:currentWord()
    return self.questions[self.index]
end

function MerchantChallenge:resetInput()
    self.typedAnswer = ""
    self.imeComposition = ""
end

function MerchantChallenge:startChallenge()
    if not self.rewardPack then
        return
    end
    self.questions = Challenge.buildQuestions(self.save)
    self.index = 1
    self.correctCount = 0
    self.answeredCount = 0
    self.lastCorrect = nil
    self.submittedAnswer = nil
    self.missed = {}
    self.success = false
    self.phase = "quiz"
    self:resetInput()
    setTextInput(true)
    Audio.play("click", self.save.settings)
    Mood.express("idle", 1.2)
end

function MerchantChallenge:submit()
    if self.phase ~= "quiz" then
        return
    end
    local word = self:currentWord()
    if not word then
        return
    end

    local answer = self.typedAnswer or ""
    if answer == "" then
        return
    end

    local correct = Challenge.checkAnswer(word, answer)
    self.lastCorrect = correct
    self.submittedAnswer = answer
    self.answeredCount = self.answeredCount + 1
    if correct then
        self.correctCount = self.correctCount + 1
        Audio.play("correct", self.save.settings)
        Mood.express("idle", 1.2)
    else
        self.missed[#self.missed + 1] = word
        Audio.play("wrong", self.save.settings)
        Mood.express("sad", 1.8)
    end
    self.imeComposition = ""
    self.phase = "feedback"
    setTextInput(false)
end

function MerchantChallenge:advance()
    if self.phase ~= "feedback" then
        return
    end
    if self.index >= #self.questions then
        self:finish()
        return
    end
    self.index = self.index + 1
    self.lastCorrect = nil
    self.submittedAnswer = nil
    self.phase = "quiz"
    self:resetInput()
    setTextInput(true)
end

function MerchantChallenge:finish()
    setTextInput(false)
    self.phase = "done"
    self.success = self.correctCount >= Challenge.PASS_CORRECT

    if self.success then
        if not self.rewardGranted and self.rewardPack then
            self.rewardCards = Cards.grantPack(self.save, self.rewardPack.id)
            Save.write(self.save)
            self.rewardGranted = true
        end
        Audio.play("bloom", self.save.settings)
        Mood.express("ohhhh", 2.6)
    else
        Audio.play("wrong", self.save.settings)
        Mood.express("sad", 2.4)
    end

    local message
    local color
    if self.success then
        message = "Challenge passed! " .. self.rewardPack.id .. " was added to your collection."
        color = Theme.colors.gold
    else
        message = "The merchant is not convinced. " .. tostring(Challenge.PASS_CORRECT)
            .. " correct answers are needed."
        color = Theme.colors.coralDark
    end
    self:backToFarm(message, color)
end

function MerchantChallenge:backToFarm(message, color)
    local FarmState = require("src.states.farm")
    State.switch(FarmState, self.save, { resumePosition = true })
    if message and State.current and State.current.addToast then
        State.current:addToast(message, color or Theme.colors.teal, 5)
    end
end

function MerchantChallenge:update(dt)
    self.time = self.time + dt
    Mood.update(dt)
end

function MerchantChallenge:mousemoved(x, y)
    self.mx = x
    self.my = y
end

function MerchantChallenge:mousepressed(x, y, button)
    if button ~= 1 then
        return
    end
    local back = ReviewStyle.BACK
    if Util.pointInRect(x, y, back.x, back.y, back.w, back.h) then
        self:backToFarm()
        return
    end
    if self.phase == "feedback" then
        self:advance()
    end
end

function MerchantChallenge:textinput(text)
    if not text or text == "" then
        return
    end
    if self.phase ~= "quiz" then
        return
    end
    if Util.utf8Length(self.typedAnswer or "") >= 64 then
        return
    end

    self.typedAnswer = (self.typedAnswer or "") .. text
    self.imeComposition = ""
end

function MerchantChallenge:textediting(text)
    if self.phase ~= "quiz" then
        return
    end
    self.imeComposition = text or ""
end

function MerchantChallenge:keypressed(key, scancode, isrepeat)
    if self.phase == "quiz" then
        if self.imeComposition ~= ""
            and (key == "return" or key == "kpenter" or key == "backspace" or key == "escape")
        then
            return
        end
        if key == "return" or key == "kpenter" then
            if not isrepeat then
                self:submit()
            end
        elseif key == "backspace" then
            self.typedAnswer = Util.utf8RemoveLast(self.typedAnswer or "")
        elseif key == "escape" then
            self:backToFarm()
        end
        return
    end

    if self.phase == "feedback" then
        if key == "return" or key == "kpenter" or key == "space" then
            if not isrepeat then
                self:advance()
            end
        elseif key == "escape" then
            self:backToFarm()
        end
    end
end

local function progressDots(self)
    local total = math.max(1, #self.questions)
    local count = math.min(10, total)
    local current = math.max(1, math.min(count,
        math.ceil((self.index / total) * count)))
    return count, current
end

function MerchantChallenge:drawPrompt(c, word)
    local path = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
    local text = word.kanji or word.kana
    local size = fittedSize(text, path, 120, 980, 52)
    Theme.textWithFont(text, path, 140, 190, size, c.text, 1000, "center")
end

function MerchantChallenge:drawTyping(c)
    local display = Challenge.displayAnswer(self:currentWord(), self.typedAnswer or "")
    local composition = self.imeComposition or ""
    local japanesePath = self.practiceFont and self.practiceFont.path or Theme.BOLD_FONT_PATH
    local path = display:find("[\128-\255]") and japanesePath or Theme.FONT_PATH

    local x, y, w, size = ReviewStyle.drawTypingField(c, INPUT_RECT, display, {
        path = path,
        size = 44,
        placeholder = "Type kana or English",
        composition = composition,
        compositionPath = Theme.FONT_PATH,
    })

    if (display ~= "" or composition ~= "") and math.floor(self.time * 2) % 2 == 0 then
        love.graphics.setColor(c.text)
        love.graphics.rectangle("fill", x + w + 4, y + 4, 2, size)
    end
end

function MerchantChallenge:drawFeedback(c, word)
    local correct = self.lastCorrect == true
    ReviewStyle.drawFeedback(c, correct and "Correct!" or "Not quite.", correct, 392)
    Theme.text("Reading: " .. word.kana .. "   ·   Meaning: " .. word.english,
        0, 560, 15, c.soft, Theme.BASE_W, "center")
end

function MerchantChallenge:draw()
    if not self.phase then
        return
    end
    local c = ReviewStyle.palette(self.dark)
    ReviewStyle.drawBackground(self.dark)
    ReviewStyle.drawBack(c, self.mx, self.my)

    local total = math.max(1, #self.questions)
    local progress = math.min(1, self.answeredCount / total)
    local dotCount, currentDot = progressDots(self)
    ReviewStyle.drawProgress(c, progress, {
        dotCount = dotCount,
        currentDot = currentDot,
    })

    local word = self:currentWord()
    if not word then
        return
    end

    self:drawPrompt(c, word)

    if self.phase == "quiz" then
        self:drawTyping(c)
        ReviewStyle.drawHint(c, "Kana reading, romaji or English meaning · Enter to check", ReviewStyle.HINT_Y)
    else
        self:drawFeedback(c, word)
        ReviewStyle.drawHint(c, "Click or press Enter to continue", ReviewStyle.HINT_Y)
    end
end

return MerchantChallenge
