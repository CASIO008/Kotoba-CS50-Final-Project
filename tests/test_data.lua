local Dictionary = require("src.dictionary")
local KanaData = require("src.data.kana")
local Packs = require("src.data.packs")
local Decks = require("src.data.decks")
local Particles = require("src.data.particles")
local CardIcons = require("src.data.card_icons")
local CardExamples = require("src.data.card_examples")

local errors = Dictionary.validate()
assert(#errors == 0, "dictionary validation failed: " .. table.concat(errors, "; "))
assert(#Dictionary.words == 7734, "expected the imported 7,734-word deck")
assert(#Dictionary.grammar == 8, "expected 8 grammar notes")
local exerciseCount = 0
for _, note in ipairs(Dictionary.grammar) do
    assert(note.exercises and #note.exercises >= 6,
        "grammar note has sentence exercises: " .. note.id)
    exerciseCount = exerciseCount + #note.exercises
end
assert(exerciseCount >= 48, "expected at least 48 grammar exercises")
local exampleCount = 0
for _, word in ipairs(Dictionary.words) do
    if word.example then
        exampleCount = exampleCount + 1
    end
end
assert(exampleCount >= 6000, "expected example sentences for most cards")
assert(#Dictionary.categoryOrder >= 12, "expected the original categories plus Vocabulary")

local seen = {}
local levels = { N5 = 0, N4 = 0, N3 = 0, N2 = 0, N1 = 0 }
local expectedLevels = { N5 = 677, N4 = 630, N3 = 1641, N2 = 1734, N1 = 3052 }
for _, word in ipairs(Dictionary.words) do
    assert(not seen[word.id], "duplicate word id: " .. word.id)
    seen[word.id] = true
    assert(word.kana and word.kana ~= "", "word has kana: " .. word.id)
    assert(word.romaji and word.romaji ~= "", "word has romaji: " .. word.id)
    assert(word.english and word.english ~= "", "word has english: " .. word.id)
    assert(levels[word.jlpt], "word has a valid JLPT level: " .. word.id)
    levels[word.jlpt] = levels[word.jlpt] + 1
    if word.kanji then
        assert(word.kanji ~= "", "kanji is not empty: " .. word.id)
    end
    if word.example then
        assert(word.example.jp and word.example.en, "word example is complete: " .. word.id)
    end
end
for level, count in pairs(levels) do
    assert(count == expectedLevels[level], level .. " has " .. expectedLevels[level] .. " words, got " .. count)
end

for _, category in ipairs(Dictionary.categoryOrder) do
    assert(#Dictionary.categories[category].words >= 2, "category has at least 2 words: " .. category)
end

math.randomseed(12345)
for index = 1, #Dictionary.words, 25 do
    local word = Dictionary.words[index]
    local distractors = Dictionary.randomDistractors(word, 3)
    assert(#distractors == 3, "three distractors generated for " .. word.id)
    local ids = { [word.id] = true }
    for _, candidate in ipairs(distractors) do
        assert(candidate.id ~= word.id, "distractor is not the answer")
        assert(not ids[candidate.id], "distractors are unique")
        assert(candidate.english ~= word.english, "distractors have different meanings")
        ids[candidate.id] = true
    end
end

for _, script in ipairs({ "hiragana", "katakana" }) do
    local data = KanaData[script]
    assert(#data.basic == 46, script .. " has 46 basic kana")
    assert(#data.variant == 25, script .. " has 25 variants")
    assert(#data.combination == 33, script .. " has 33 combinations")
    local ids = {}
    for _, entry in ipairs(data.all) do
        assert(not ids[entry.id], "duplicate kana id: " .. entry.id)
        ids[entry.id] = true
        assert(entry.kana and entry.kana ~= "", "kana has a character")
        assert(entry.romaji and entry.romaji ~= "", "kana has romaji")
    end
end

assert(#Packs == 157, "expected 157 merchant decks")
local allSerials = {}
local allWords = {}
local packWords = 0
for _, pack in ipairs(Packs) do
    assert(#pack.wordIds >= 1 and #pack.wordIds <= 50, "deck has 1-50 cards: " .. pack.id)
    assert(pack.jlpt, "deck has a JLPT level: " .. pack.id)
    packWords = packWords + #pack.wordIds
    for index, wordId in ipairs(pack.wordIds) do
        assert(Dictionary.get(wordId), "deck word exists: " .. wordId)
        assert(not allWords[wordId], "deck words are unique across decks: " .. wordId)
        allWords[wordId] = true
        local serial = pack.serialPrefix .. "-" .. string.format("%03d", index)
        assert(not allSerials[serial], "serial is unique: " .. serial)
        allSerials[serial] = true
    end
end
assert(packWords == 7734, "all 7,734 words belong to a merchant deck")
assert(Packs[1].id == "N5-01" and Packs[1].price == 0, "the first N5 deck is the free starter")

assert(#Decks == 5, "five JLPT decks are defined")
local deckOrder = { "N5", "N4", "N3", "N2", "N1" }
local deckWords = {}
for index, deck in ipairs(Decks) do
    assert(deck.id == deckOrder[index], "deck order is N5 to N1")
    assert(#deck.wordIds == expectedLevels[deck.id],
        "collection deck has " .. expectedLevels[deck.id] .. " cards: " .. deck.id)
    for _, wordId in ipairs(deck.wordIds) do
        assert(Dictionary.get(wordId), "deck word exists: " .. wordId)
        assert(not deckWords[wordId], "deck words are unique: " .. wordId)
        deckWords[wordId] = deck.id
    end
end
for _, word in ipairs(Dictionary.words) do
    assert(deckWords[word.id], "every word belongs to a deck: " .. word.id)
end

assert(#Particles.order >= 10, "particle palette covers the main particles")
local particleGlyphs = {}
for _, particle in ipairs(Particles.order) do
    assert(particle.glyph and particle.glyph ~= "", "particle has a glyph")
    assert(not particleGlyphs[particle.glyph], "particle glyph is unique: " .. particle.glyph)
    particleGlyphs[particle.glyph] = true
    assert(type(particle.colorValue) == "table" and #particle.colorValue == 4, "particle has a color")
end

local function plainMarkup(markup)
    local plain = markup:gsub("%[%[(.-)%]%]", "%1")
    plain = plain:gsub("{(.-)}", "%1")
    return plain
end

for _, word in ipairs(Dictionary.words) do
    assert(CardIcons.forWord(word) and CardIcons.forWord(word) ~= "", "word has a card icon: " .. word.id)
    local markup = CardExamples[word.id]
    if markup then
        assert(word.example, "curated card markup has an example: " .. word.id)
        assert(plainMarkup(markup) == word.example.jp,
            "card-back markup preserves the example: " .. word.id)
        assert(select(2, markup:gsub("%[%[", "")) == 1, "exactly one card word highlight: " .. word.id)
        assert(select(2, markup:gsub("%[%[", "")) == select(2, markup:gsub("%]%]", "")),
            "target markup is balanced: " .. word.id)
        assert(select(2, markup:gsub("{", "")) == select(2, markup:gsub("}", "")),
            "particle markup is balanced: " .. word.id)
    end
end

return true
