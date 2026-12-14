-- Development smoke runner. Launch with: love . --smoke
-- It visits onboarding, kana, the farm, packs, watering, shop, review and book.

local Save = require("src.save")
local Kana = require("src.kana")
local KanaHome = require("src.states.kana_home")
local KanaQuiz = require("src.states.kana_quiz")
local Onboarding = require("src.states.onboarding")
local FarmState = require("src.states.farm")
local FarmModel = require("src.farm")
local Watering = require("src.states.watering")
local StudyFullscreen = require("src.states.study_fullscreen")
local GrammarNotes = require("src.states.grammar_notes")
local Cards = require("src.cards")
local Challenge = require("src.merchant_challenge")
local SRS = require("src.srs")
local Util = require("src.util")
local State = require("src.state")
local Book = require("src.ui.book")
local Shop = require("src.ui.shop")
local Review = require("src.ui.review")
local Alert = require("src.ui.alert")
local Theme = require("src.theme")

local Smoke = {
    elapsed = 0,
    steps = {},
    index = 1,
    done = false,
}

local function setupChallengeSave()
    local save = Save.new()
    Kana.markAllKnown(save)
    save.onboarding.done = true
    save.onboarding.kanaPath = "completed"
    save.onboarding.gardenUnlocked = true
    Cards.ensure(save)
    Cards.grantPack(save, "N5-01")
    FarmModel.ensure(save)
    for _, card in pairs(save.cards) do
        card.harvested = true
    end
    Cards.invalidate(save)
    for index = 1, FarmModel.SLOT_COUNT do
        local slot = FarmModel.slot(save, index)
        if slot then
            slot.serial = nil
        end
    end
    local progress = Cards.ensureProgress(save, "ohayou")
    progress.stars = progress.target or 10
    progress.learned = true
    progress.stage = SRS.stageFor(progress, 10)
    save.sunlight = 0
    save.xp = 200
    Save.write(save)
    return save
end

local function setupFarm(save)
    Kana.markAllKnown(save)
    save.onboarding.done = true
    save.onboarding.kanaPath = "completed"
    save.onboarding.gardenUnlocked = true
    save.sunlight = 2000
    save.xp = 240
    save.settings.studyBackground = "light"
    Cards.ensure(save)
    Cards.grantPack(save, "N5-01")
    FarmModel.ensure(save)

    for index = 2, 9 do
        FarmModel.buySlot(save, index)
    end

    local owned = Cards.ownedList(save, "all")
    for index = 1, 9 do
        if owned[index] then
            FarmModel.plantSlot(save, index, owned[index].card.serial)
        end
    end

    local stages = { 10, 8, 6, 4, 2, 10, 5, 3, 10 }
    for index = 1, 9 do
        local progress = FarmModel.progressForSlot(save, index)
        if progress then
            progress.stars = stages[index] or 1
            progress.target = 10
            progress.learned = progress.stars >= 10
            progress.priority = index % 3
            progress.lastWatered = os.time() - index * 3600
            progress.stage = SRS.stageFor(progress, 10)
        end
    end
    Save.write(save)
end

function Smoke:start(context)
    self.context = context
    self.elapsed = 0
    self.index = 1
    self.done = false

    local save = Save.reset()
    -- Exercise the Japanese-only practice font path in the visual walkthrough.
    save.settings.practiceFont = "yusei"
    self.save = save
    context.save = save
    if context.Menu then
        context.Menu:enter(save)
    end

    self.steps = {
        { at = 0.4, run = function() self:capture("smoke_00_menu.png") end },
        {
            at = 0.43,
            run = function()
                context.Menu.modal = "howto"
                context.Menu.modalSelected = 1
            end,
        },
        { at = 0.49, run = function() self:capture("smoke_00a_menu_howto.png") end },
        { at = 0.52, run = function() context.Menu.modal = nil end },
        {
            at = 0.55,
            run = function()
                save.settings.studyBackground = "dark"
                Theme.setMode("dark")
                context.Menu:enter(save)
            end,
        },
        { at = 0.75, run = function() self:capture("smoke_00b_menu_dark.png") end },
        {
            at = 0.82,
            run = function()
                save.settings.studyBackground = "light"
                Theme.setMode("light")
                context.Menu:enter(save)
            end,
        },
        { at = 0.9, run = function() State.switch(Onboarding, save) end },
        { at = 1.4, run = function() self:capture("smoke_01_onboarding.png") end },
        { at = 1.5, run = function() Onboarding:mousemoved(500, 370) end },
        { at = 1.7, run = function() self:capture("smoke_01b_onboarding_hover.png") end },
        { at = 1.9, run = function() Onboarding:choose("new") end },
        {
            at = 2.6,
            run = function()
                local now = os.time()
                for index = 1, 14 do
                    local entry = Kana.data.hiragana.basic[index]
                    for round = 1, (index % 5) + 1 do
                        Kana.record(save, entry.id, true, now + round)
                    end
                end
                Save.write(save)
            end,
        },
        { at = 3.3, run = function() self:capture("smoke_02_kana_home.png") end },
        {
            at = 3.8,
            run = function()
                local queue = Kana.queue(save, "hiragana", "basic", 10)
                KanaQuiz:open(save, queue, { kind = "basic", onComplete = function() end })
            end,
        },
        { at = 4.4, run = function() self:capture("smoke_03_kana_quiz.png") end },
        { at = 4.9, run = function() KanaQuiz:choose(KanaQuiz.question.correctIndex) end },
        { at = 5.5, run = function() self:capture("smoke_04_kana_feedback.png") end },
        { at = 5.9, run = function() KanaQuiz:close() end },
        {
            at = 6.2,
            run = function()
                save.settings.answerMode = "typing"
                save.settings.studyBackground = "dark"
                local queue = Kana.queue(save, "hiragana", "basic", 10)
                KanaQuiz:open(save, queue, { kind = "basic", onComplete = function() end })
                KanaQuiz:textinput(KanaQuiz.entry.romaji or "a")
            end,
        },
        { at = 6.8, run = function() self:capture("smoke_03b_kana_typing_dark.png") end },
        { at = 7.1, run = function() KanaQuiz:close() end },
        { at = 7.3, run = function() self:capture("smoke_02b_kana_home_dark.png") end },
        {
            at = 7.7,
            run = function()
                save.settings.answerMode = "choosing"
                save.settings.studyBackground = "light"
                setupFarm(save)
                State.switch(FarmState, save, { starterGift = true })
            end,
        },
        { at = 8.3, run = function() self:capture("smoke_05_farm_starter.png") end },
        { at = 8.6, run = function() FarmState:openCards() end },
        { at = 9.2, run = function() self:capture("smoke_05b_collection_cards.png") end },
        { at = 9.6, run = function() Book:close() end },
        {
            at = 11.1,
            run = function()
                Save.write(save)
                FarmState.character.x, FarmState.character.y = 133, 227
                FarmState.character.direction = "down"
            end,
        },
        { at = 11.5, run = function() FarmState.toasts = {}; self:capture("smoke_06_farm.png") end },
        {
            at = 11.52,
            run = function()
                FarmState.character.x, FarmState.character.y = 445, 500
                FarmState.character.direction = "right"
                FarmState._smokePressed = { right = true }
                FarmState._smokeOriginalIsDown = love.keyboard.isDown
                love.keyboard.isDown = function(...)
                    for _, key in ipairs({ ... }) do
                        if FarmState._smokePressed[key] then
                            return true
                        end
                    end
                    return false
                end
            end,
        },
        {
            at = 11.56,
            run = function()
                self:capture("smoke_06a_farm_run_right.png")
            end,
        },
        {
            at = 11.58,
            run = function()
                FarmState.character.direction = "left"
                FarmState._smokePressed = { left = true }
            end,
        },
        {
            at = 11.62,
            run = function()
                self:capture("smoke_06b_farm_run_left.png")
            end,
        },
        {
            at = 11.64,
            run = function()
                FarmState.character.direction = "down"
                FarmState._smokePressed = { down = true }
            end,
        },
        {
            at = 11.68,
            run = function()
                self:capture("smoke_06c_farm_run_down.png")
            end,
        },
        {
            at = 11.70,
            run = function()
                FarmState.character.direction = "up"
                FarmState._smokePressed = { up = true }
            end,
        },
        {
            at = 11.74,
            run = function()
                self:capture("smoke_06d_farm_run_up.png")
            end,
        },
        {
            at = 11.76,
            run = function()
                love.keyboard.isDown = FarmState._smokeOriginalIsDown
                FarmState._smokeOriginalIsDown = nil
                FarmState._smokePressed = nil
            end,
        },
        {
            at = 11.8,
            run = function()
                save.settings.studyBackground = "dark"
                Theme.setMode("dark")
            end,
        },
        { at = 12.0, run = function() self:capture("smoke_06b_farm_dark.png") end },
        {
            at = 12.05,
            run = function()
                save.settings.studyBackground = "light"
                Theme.setMode("light")
            end,
        },
        {
            at = 12.1,
            run = function()
                FarmModel.buySlot(save, 10)
                FarmState.character.x, FarmState.character.y = 445, 306
                FarmState.character.direction = "down"
            end,
        },
        { at = 12.6, run = function() self:capture("smoke_07_sow_deck.png") end },
        { at = 13.0, run = function() FarmState.sowDeck = nil end },
        { at = 13.15, run = function() FarmState.showInfo = true; FarmState.infoSelected = 1 end },
        { at = 13.32, run = function() self:capture("smoke_07b_info.png") end },
        { at = 13.38, run = function() FarmState.showInfo = false end },
        { at = 13.4, run = function() FarmState.expansion = { slotIndex = 11 } end },
        { at = 14.0, run = function() self:capture("smoke_08_expansion.png") end },
        { at = 14.4, run = function() FarmState.expansion = nil end },
        {
            at = 16.2,
            run = function()
                State.switch(Watering, save, { mode = "well" })
            end,
        },
        { at = 16.6, run = function() self:capture("smoke_10_well_opening.png") end },
        { at = 17.4, run = function() self:capture("smoke_11_watering_quiz.png") end },
        {
            at = 17.45,
            run = function()
                save.settings.studyBackground = "dark"
                Watering:refreshTextInput()
            end,
        },
        { at = 17.65, run = function() self:capture("smoke_11b_watering_dark.png") end },
        {
            at = 17.7,
            run = function()
                save.settings.answerMode = "typing"
                Watering:refreshTextInput()
                Watering:textinput("one")
            end,
        },
        { at = 17.85, run = function() self:capture("smoke_11c_watering_typing_dark.png") end },
        {
            at = 17.95,
            run = function()
                save.settings.answerMode = "choosing"
                Watering.typedAnswer = ""
                Watering.typedKana = ""
                Watering.romajiBuffer = ""
                Watering.imeComposition = ""
                save.settings.studyBackground = "light"
                Watering:refreshTextInput()
            end,
        },
        { at = 18.1, run = function() Watering:answer(Watering.question.correctIndex) end },
        { at = 18.7, run = function() self:capture("smoke_12_watering_feedback.png") end },
        { at = 19.3, run = function() Watering:finish() end },
        { at = 20.1, run = function() FarmState:openShop() end },
        { at = 20.45, run = function() Shop:mousemoved(640, 250) end },
        { at = 20.7, run = function() self:capture("smoke_13_shop.png") end },
        {
            at = 20.78,
            run = function()
                save.settings.studyBackground = "dark"
                Theme.setMode("dark")
            end,
        },
        { at = 20.95, run = function() self:capture("smoke_13b_shop_dark.png") end },
        {
            at = 21.02,
            run = function()
                save.settings.studyBackground = "light"
                Theme.setMode("light")
            end,
        },
        { at = 21.1, run = function()
            FarmState:showAlert("NOT ENOUGH SUNLIGHT", "You need 45 more sunlight to buy this deck.")
        end },
        { at = 21.3, run = function() self:capture("smoke_13c_alert.png") end },
        { at = 21.45, run = function() Alert:close() end },
        { at = 21.55, run = function() Shop:close() end },
        { at = 21.9, run = function() FarmState:openReview() end },
        { at = 22.1, run = function() self:capture("smoke_14_review.png") end },
        { at = 22.15, run = function() Review:textinput("水") end },
        { at = 22.25, run = function() Review:mousepressed(400, 275, 1) end },
        { at = 22.45, run = function() self:capture("smoke_14b_review_card_front.png") end },
        { at = 22.55, run = function() Review:mousepressed(600, 300, 1) end },
        { at = 22.75, run = function() self:capture("smoke_14c_review_card_back.png") end },
        { at = 22.85, run = function() Review:close() end },
        { at = 22.9, run = function() FarmState:openBook() end },
        { at = 23.5, run = function() self:capture("smoke_15_book_home.png") end },
        { at = 23.9, run = function() Book:mousepressed(865, 460, 1) end },
        { at = 24.3, run = function() self:capture("smoke_15a_character_popup.png") end },
        { at = 24.5, run = function() Book.charPopup = false; Book:setTab(4) end },
        { at = 25.1, run = function() self:capture("smoke_15b_book_cards.png") end },
        {
            at = 25.15,
            run = function()
                save.settings.studyBackground = "dark"
                Theme.setMode("dark")
            end,
        },
        { at = 25.25, run = function() self:capture("smoke_15b_book_cards_dark.png") end },
        {
            at = 25.3,
            run = function()
                save.settings.studyBackground = "light"
                Theme.setMode("light")
            end,
        },
        { at = 25.4, run = function() Book:mousemoved(710, 220) end },
        { at = 25.8, run = function() self:capture("smoke_15c_card_hover.png") end },
        { at = 26.0, run = function() Book:mousemoved(1200, 700); Book:mousepressed(1004, 145, 1) end },
        { at = 26.35, run = function() self:capture("smoke_15d_book_n4_page.png") end },
        { at = 26.5, run = function() Book:mousepressed(1004, 145, 1) end },
        { at = 26.75, run = function() self:capture("smoke_15d_page_flip.png") end },
        { at = 27.35, run = function() self:capture("smoke_15e_book_n4.png") end },
        { at = 27.42, run = function() Book:gotoPage("stats") end },
        { at = 27.58, run = function() self:capture("smoke_15f_book_stats.png") end },
        { at = 27.64, run = function() Book:gotoPage("settings") end },
        { at = 27.9, run = function() self:capture("smoke_16_book_settings.png") end },
        { at = 28.2, run = function() Book:close() end },
        {
            at = 28.6,
            run = function()
                save.settings.studyBackground = "light"
                for _, entry in ipairs(Cards.ownedList(save, "unplanted")) do
                    entry.card.harvested = true
                end
                Cards.invalidate(save)
                State.switch(FarmState, save, { resumePosition = true })
                FarmState:startReviewSession()
            end,
        },
        { at = 29.3, run = function() self:capture("smoke_17_study_fullscreen.png") end },
        {
            at = 29.7,
            run = function()
                StudyFullscreen.dark = true
                StudyFullscreen.save.settings.studyBackground = "dark"
            end,
        },
        { at = 30.2, run = function() self:capture("smoke_17b_study_dark.png") end },
        { at = 30.5, run = function() StudyFullscreen:finish() end },
        {
            at = 31.1,
            run = function()
                save.settings.studyBackground = "light"
                GrammarNotes.dark = false
                State.switch(GrammarNotes, save)
            end,
        },
        { at = 31.6, run = function() self:capture("smoke_18_grammar_fullscreen.png") end },
        {
            at = 31.9,
            run = function()
                for index, option in ipairs(GrammarNotes.questionOptions or {}) do
                    if option == GrammarNotes.exercise.answer then
                        GrammarNotes:choose(index)
                    end
                end
            end,
        },
        { at = 32.0, run = function() self:capture("smoke_18a_grammar_feedback.png") end },
        {
            at = 32.2,
            run = function()
                GrammarNotes:advance()
                GrammarNotes.dark = true
                GrammarNotes.save.settings.studyBackground = "dark"
            end,
        },
        { at = 32.4, run = function() self:capture("smoke_18b_grammar_dark.png") end },
        {
            at = 32.5,
            run = function()
                GrammarNotes.save.settings.answerMode = "typing"
                GrammarNotes:syncSettings()
                GrammarNotes:refreshTextInput()
            end,
        },
        { at = 32.7, run = function() self:capture("smoke_18c_grammar_typing.png") end },
        {
            at = 32.75,
            run = function()
                GrammarNotes.save.settings.answerMode = "choosing"
                GrammarNotes:syncSettings()
            end,
        },
        {
            at = 32.8,
            run = function()
                self.challengeSave = setupChallengeSave()
                State.switch(FarmState, self.challengeSave, {})
                FarmState:openShop()
            end,
        },
        { at = 33.4, run = function() self:capture("smoke_19_shop_practice.png") end },
        { at = 34.0, run = function() Shop:mousepressed(300, 570, 1) end },
        { at = 35.1, run = function() self:capture("smoke_21_challenge_quiz.png") end },
        {
            at = 36.2,
            run = function()
                local current = State.current
                current:textinput(current:currentWord().romaji)
                current:submit()
            end,
        },
        { at = 36.8, run = function() self:capture("smoke_22_challenge_feedback.png") end },
        {
            at = 37.2,
            run = function()
                local current = State.current
                current.correctCount = Challenge.PASS_CORRECT + 2
                current:finish()
            end,
        },
        { at = 37.8, run = function() self:capture("smoke_23_challenge_return.png") end },
        {
            at = 38.4,
            run = function()
                print("SMOKE_DONE " .. love.filesystem.getSaveDirectory())
                love.event.quit()
            end,
        },
    }
end

function Smoke:capture(filename)
    love.graphics.captureScreenshot(filename)
    print("SMOKE_CAPTURE " .. filename)
end

function Smoke:update(dt)
    if self.done then
        return
    end
    self.elapsed = self.elapsed + dt
    while self.index <= #self.steps and self.elapsed >= self.steps[self.index].at do
        local step = self.steps[self.index]
        self.index = self.index + 1
        step.run()
    end
end

return Smoke
