local Save = require("src.save")
local Cards = require("src.cards")
local Farm = require("src.farm")
local Challenge = require("src.merchant_challenge")
local Dictionary = require("src.dictionary")

local function baseSave()
    local save = Save.new()
    save.onboarding.done = true
    save.onboarding.gardenUnlocked = true
    Cards.ensure(save)
    Farm.ensure(save)
    return save
end

local function harvestEverything(save)
    for _, card in pairs(save.cards or {}) do
        card.harvested = true
    end
    for index = 1, Farm.SLOT_COUNT do
        local slot = Farm.slot(save, index)
        if slot then
            slot.serial = nil
        end
    end
    Cards.invalidate(save)
end

local function learnFirstWord(save)
    local progress = Cards.ensureProgress(save, "ohayou")
    progress.stars = progress.target or 10
    progress.learned = true
    return progress
end

local function stuckSave()
    local save = baseSave()
    Cards.grantPack(save, Cards.STARTER_DECK)
    learnFirstWord(save)
    harvestEverything(save)
    save.sunlight = 0
    return save
end

local function questionIds(questions)
    local ids = {}
    local count = 0
    for _, word in ipairs(questions) do
        ids[word.id] = true
    end
    for _ in pairs(ids) do
        count = count + 1
    end
    return ids, count
end

local save = stuckSave()
assert(Challenge.isStuck(save), "no cards, no plants and no sunlight is the stuck state")
local reward = Challenge.rewardPack(save)
assert(reward and reward.id == "N5-02", "the stuck reward is the next unowned N5 deck")
assert(reward.jlpt == "N5", "the reward stays in the current learning band")
assert(Challenge.playerLevel(save) == 1, "a fresh save is level 1")
assert(Challenge.PASS_CORRECT == 30, "the challenge requires 30 correct answers")
assert(Challenge.WORD_COUNT == 35, "the challenge contains 35 questions")
local konnichiwaReadings = Challenge.extraReadings(Dictionary.get("konnichiwa"))
assert(#konnichiwaReadings == 1 and konnichiwaReadings[1] == "きょうは",
    "the ambiguous 今日は kanji accepts its literal reading too")
assert(Challenge.canOfferTest(save), "a learned, broke player is offered the merchant test")

local ohayou = Dictionary.get("ohayou")
assert(Challenge.checkAnswer(ohayou, "good morning"), "the English translation is accepted")
assert(Challenge.checkAnswer(ohayou, "  Good Morning.  "), "English is case and punctuation tolerant")
assert(Challenge.checkAnswer(ohayou, "おはよう"), "the kana reading is accepted")
assert(Challenge.checkAnswer(ohayou, "ohayou"), "romaji is accepted as a kana reading")
assert(not Challenge.checkAnswer(ohayou, "good night"), "a wrong translation is rejected")
assert(not Challenge.checkAnswer(ohayou, "こんばんは"), "a wrong reading is rejected")

local konnichiwa = Dictionary.get("konnichiwa")
assert(Challenge.checkAnswer(konnichiwa, "hello"), "the first English synonym is accepted")
assert(Challenge.checkAnswer(konnichiwa, "good afternoon"), "the second English synonym is accepted")
assert(Challenge.checkAnswer(konnichiwa, "こんにちわ"), "kana aliases are accepted")

local atsui = Dictionary.get("atsui")
assert(Challenge.checkAnswer(atsui, "hot"), "the parenthetical English context is optional")
assert(Challenge.checkAnswer(atsui, "hot weather"), "the English context is accepted as a phrase")
assert(Challenge.checkAnswer(atsui, "hot (weather)"), "the stored English form is accepted")

local taberu = Dictionary.get("taberu")
assert(Challenge.checkAnswer(taberu, "to eat"), "stored English phrases are accepted")
assert(Challenge.checkAnswer(taberu, "eat"), "the grammar word is optional in English answers")
assert(Challenge.checkAnswer(taberu, "たべる"), "the verb kana reading is accepted")

assert(Challenge.displayAnswer(ohayou, "good morning") == "good morning",
    "English typing stays readable while entering an answer")
assert(Challenge.displayAnswer(ohayou, "ohayou") == "おはよう",
    "romaji typing still previews as kana")

local unlearned = baseSave()
Cards.grantPack(unlearned, Cards.STARTER_DECK)
harvestEverything(unlearned)
unlearned.sunlight = 0
assert(not Challenge.hasLearnedFirstWord(unlearned), "a fresh player has not learned a word")
assert(not Challenge.canOfferTest(unlearned), "the test stays hidden before the first learned word")
learnFirstWord(unlearned)
assert(Challenge.canOfferTest(unlearned), "learning the first word unlocks the broke-player test")
unlearned.sunlight = 44
assert(Challenge.canOfferTest(unlearned), "the test remains available while the deck is unaffordable")
unlearned.sunlight = 45
assert(not Challenge.canOfferTest(unlearned), "the test disappears when the next deck becomes affordable")

local questions = Challenge.buildQuestions(save)
assert(#questions == 35, "the challenge builds exactly 35 questions")
local ids, distinct = questionIds(questions)
assert(distinct >= 35, "the 50 starter words supply 35 distinct prompts")
for _, word in ipairs(questions) do
    assert(Challenge.wordLevel(word.id) == 1, "the N5 starter only supplies N5 prompts")
end

save.xp = 100
assert(Challenge.playerLevel(save) == 2, "100 XP reaches level 2")
questions = Challenge.buildQuestions(save)
assert(#questions == 35, "level 2 still builds 35 questions")
for _, word in ipairs(questions) do
    assert(Challenge.wordLevel(word.id) == 1, "an owned starter collection stays at N5")
end

local unplanted = baseSave()
Cards.grantPack(unplanted, Cards.STARTER_DECK)
learnFirstWord(unplanted)
unplanted.sunlight = 0
assert(not Challenge.isStuck(unplanted), "unplanted cards mean the player can still grow a tree")
assert(Challenge.canOfferTest(unplanted), "the merchant can still offer the test while the player is broke")

local planted = baseSave()
Cards.grantPack(planted, Cards.STARTER_DECK)
learnFirstWord(planted)
local plantedCard = Cards.serialFor(Cards.STARTER_DECK, 1)
assert(Farm.plantSlot(planted, 1, plantedCard), "a card can be planted")
for serial, card in pairs(planted.cards) do
    if serial ~= plantedCard then
        card.harvested = true
    end
end
Cards.invalidate(planted)
planted.sunlight = 0
assert(not Challenge.isStuck(planted), "a growing plant can still produce sunlight")

local affordable = stuckSave()
affordable.sunlight = 45
assert(not Challenge.isStuck(affordable), "enough sunlight for the next deck is not stuck")

local noOffers = stuckSave()
for _, pack in ipairs(Cards.PACKS) do
    if pack.jlpt == "N5" or pack.jlpt == "N4" then
        noOffers.packs[pack.id].owned = true
    end
end
Cards.invalidate(noOffers)
assert(Challenge.rewardPack(noOffers) == nil, "no earlier-band reward leaks into N1/N2")
assert(not Challenge.canOfferTest(noOffers), "the merchant test is hidden when the current bands are exhausted")
assert(not Challenge.isStuck(noOffers), "the practice offer is hidden when there is no eligible deck")

return true
