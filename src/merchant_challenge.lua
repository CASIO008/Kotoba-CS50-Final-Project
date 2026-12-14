-- Merchant practice challenge.
-- The merchant offers a hard fallback test only after the player has learned
-- their first word and cannot afford the next unowned pack. The reward is a
-- real card pack, not a discount.
--
-- The test is intentionally demanding: 35 Japanese words are shown in kanji
-- and the player must answer each one with either its kana reading or its
-- English translation. No choices and no furigana.

local Cards = require("src.cards")
local Dictionary = require("src.dictionary")
local Farm = require("src.farm")
local Romaji = require("src.romaji")
local SRS = require("src.srs")
local StudyStage = require("src.study_stage")
local Util = require("src.util")

local Challenge = {}

Challenge.WORD_COUNT = 35
Challenge.PASS_CORRECT = 30

-- A few advanced kanji forms can be read in more than one way. The challenge
-- asks for the kana of the written form, so both readings are accepted.
local EXTRA_KANJI_READINGS = {
    konnichiwa = { "きょうは" },
}

local wordLevelCache = nil

local function wordLevels()
    if wordLevelCache then
        return wordLevelCache
    end
    wordLevelCache = {}
    for _, word in ipairs(Dictionary.words) do
        wordLevelCache[word.id] = Cards.levelNumber(word.jlpt)
    end
    return wordLevelCache
end

function Challenge.playerLevel(save)
    return Farm.levelForXp(save and save.xp or 0)
end

function Challenge.wordLevel(wordId)
    return wordLevels()[wordId] or 1
end

-- The challenge follows the player's current JLPT band and one level above,
-- and only uses owned words. This keeps an N5 learner away from N1 words.
function Challenge.maxWordLevel(save)
    return math.min(5, Cards.levelNumber(Cards.learningBand(save)) + 1)
end

function Challenge.levelLabel(save)
    local band = Cards.learningBand(save)
    return "Learning " .. band .. " · " .. tostring(Cards.deck(band) and Cards.deck(band).title or "Vocabulary")
end

-- The next eligible unowned deck is the prize. Owned decks are filtered out
-- before the merchant challenge can ever see them.
function Challenge.rewardPack(save)
    local offers = Cards.shopOffers(save, 1)
    return offers[1]
end

function Challenge.extraReadings(word)
    return EXTRA_KANJI_READINGS[word and word.id] or {}
end

local ENGLISH_CACHE = {}

local function normalizeEnglish(text)
    text = (text or ""):lower()
    text = text:gsub("’", "'")
    text = text:gsub("%s+", " ")
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    text = text:gsub("[%.,%!%?%;:]+$", "")
    return text
end

local function addEnglishVariant(list, seen, value)
    value = normalizeEnglish(value)
    if value ~= "" and not seen[value] then
        seen[value] = true
        list[#list + 1] = value
    end
end

-- A word's stored English may list synonyms ("hello / good afternoon") or
-- context ("hot (weather)"). Accept every sensible form.
function Challenge.englishAnswers(word)
    if not word then
        return {}
    end
    local cached = ENGLISH_CACHE[word.id]
    if cached then
        return cached
    end

    local variants = {}
    local seen = {}
    local function addPart(part)
        addEnglishVariant(variants, seen, part)
        local withoutParenthetical = part:gsub("%s*%b()%s*", " ")
        addEnglishVariant(variants, seen, withoutParenthetical)
        local context = part:match("%b()")
        if context then
            addEnglishVariant(variants, seen,
                withoutParenthetical .. " " .. context:sub(2, -2))
        end
        local withoutTo = part:gsub("^%s*[Tt][Oo]%s+", "")
        if withoutTo ~= part then
            addEnglishVariant(variants, seen, withoutTo)
        end
    end
    for part in tostring(word.english or ""):gmatch("[^/]+") do
        addPart(part)
    end
    for _, alias in ipairs(word.englishAliases or {}) do
        addPart(alias)
    end

    ENGLISH_CACHE[word.id] = variants
    return variants
end

function Challenge.isEnglishAnswer(word, answer)
    local typed = normalizeEnglish(answer)
    if typed == "" then
        return false
    end

    local variants = Challenge.englishAnswers(word)
    for _, variant in ipairs(variants) do
        if typed == variant then
            return true
        end
    end

    -- Be forgiving about spacing ("goodmorning" still means "good morning").
    local compact = typed:gsub("%s+", "")
    for _, variant in ipairs(variants) do
        if compact == variant:gsub("%s+", "") then
            return true
        end
    end
    return false
end

-- While the player is still typing, prefer showing a matching English
-- translation as English instead of converting those letters to romaji.
function Challenge.isEnglishInput(word, answer)
    local typed = normalizeEnglish(answer)
    if typed == "" then
        return false
    end
    for _, variant in ipairs(Challenge.englishAnswers(word)) do
        if variant:sub(1, #typed) == typed then
            return true
        end
        if typed:sub(1, #variant + 1) == variant .. " " then
            return true
        end
    end
    return false
end

function Challenge.displayAnswer(word, answer)
    answer = answer or ""
    if answer == "" then
        return ""
    end
    if answer:find("[\128-\255]") then
        return answer
    end
    if answer:find("%s") or Challenge.isEnglishInput(word, answer) then
        return answer
    end
    local converted, pending = Romaji.toKana(answer, false)
    return (converted or "") .. (pending or "")
end

function Challenge.kanaAnswer(text)
    local converted, pending = Romaji.toKana(text or "", true)
    return Romaji.normalizeKana((converted or "") .. (pending or ""))
end

function Challenge.isJapaneseAnswer(word, answer)
    if not word then
        return false
    end
    local typed = Challenge.kanaAnswer(answer)
    if typed == "" then
        return false
    end

    local readings = {}
    for _, reading in ipairs(StudyStage.acceptedKana(word)) do
        readings[#readings + 1] = reading
    end
    for _, reading in ipairs(Challenge.extraReadings(word)) do
        readings[#readings + 1] = reading
    end
    for _, reading in ipairs(readings) do
        if Romaji.normalizeKana(reading) == typed then
            return true
        end
    end
    return false
end

-- The merchant test accepts either the English translation or the Japanese
-- reading typed as kana, romaji or with a Japanese IME.
function Challenge.checkAnswer(word, answer)
    if Challenge.isEnglishAnswer(word, answer) then
        return true, "english"
    end
    if Challenge.isJapaneseAnswer(word, answer) then
        return true, "japanese"
    end
    return false, nil
end

-- The test is a fallback for a player who has already learned a word but is
-- short on sunlight. Without that first learned word the merchant test would
-- be a shortcut around the core lesson, so it stays hidden.
function Challenge.hasLearnedFirstWord(save)
    if not save then
        return false
    end
    local target = (save.settings and save.settings.starTargetWord)
        or SRS.DEFAULT_WORD_TARGET
    for _, card in pairs(save.cards or {}) do
        local progress = save.progress and save.progress[card.wordId]
        if progress and SRS.isLearned(progress, target) then
            return true
        end
    end
    return false
end

function Challenge.canOfferTest(save)
    local pack = save and Challenge.rewardPack(save)
    if not pack then
        return false
    end
    if not Challenge.hasLearnedFirstWord(save) then
        return false
    end
    return (save.sunlight or 0) < (pack.price or 0)
end

function Challenge.isStuck(save)
    if not Challenge.canOfferTest(save) then
        return false
    end

    if #Farm.unplantedCards(save) > 0 then
        return false
    end
    if Farm.plantedCount(save) > 0 then
        return false
    end

    return true
end

-- Builds a fresh 35-question test. The pool starts with the words the player
-- actually owns and that belong to their level range. If the collection is
-- smaller than 35 words, familiar words repeat instead of introducing unseen
-- vocabulary into a fallback test.
function Challenge.buildQuestions(save, rng)
    rng = rng or math.random
    local maxLevel = Challenge.maxWordLevel(save)

    local owned = {}
    for _, pack in ipairs(Cards.PACKS) do
        if Cards.isOwned(save, pack.id) then
            for _, wordId in ipairs(pack.wordIds) do
                owned[wordId] = true
            end
        end
    end
    for _, card in pairs(save.cards or {}) do
        if type(card.wordId) == "string" then
            owned[card.wordId] = true
        end
    end

    local eligible = {}
    for _, word in ipairs(Dictionary.words) do
        if owned[word.id] and Challenge.wordLevel(word.id) <= maxLevel then
            eligible[#eligible + 1] = word
        end
    end
    Util.shuffle(eligible, rng)

    local selected = {}
    local function add(list)
        for _, word in ipairs(list) do
            if #selected >= Challenge.WORD_COUNT then
                return
            end
            selected[#selected + 1] = word
        end
    end

    add(eligible)

    -- Defensive fallback for a save with no owned words at all.
    if #selected == 0 then
        local fallback = {}
        for _, word in ipairs(Dictionary.words) do
            if Challenge.wordLevel(word.id) <= maxLevel then
                fallback[#fallback + 1] = word
            end
        end
        Util.shuffle(fallback, rng)
        add(fallback)
        if #selected == 0 then
            local all = {}
            for _, word in ipairs(Dictionary.words) do
                all[#all + 1] = word
            end
            Util.shuffle(all, rng)
            add(all)
        end
    end

    if #selected > 0 and #selected < Challenge.WORD_COUNT then
        local base = #selected
        local index = 1
        while #selected < Challenge.WORD_COUNT do
            selected[#selected + 1] = selected[(index - 1) % base + 1]
            index = index + 1
        end
    end

    Util.shuffle(selected, rng)
    return selected
end

return Challenge
