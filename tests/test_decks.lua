local Cards = require("src.cards")
local SRS = require("src.srs")

local save = {
    sunlight = 0,
    packs = {},
    cards = {},
    garden = {},
    progress = {},
    settings = { starTargetWord = 10 },
    onboarding = { done = true, gardenUnlocked = true },
}

Cards.ensure(save)
Cards.grantPack(save, Cards.STARTER_DECK)

local decks = Cards.decks()
assert(#decks == 5, "five decks")
assert(decks[1].id == "N5" and decks[5].id == "N1", "deck order is N5 to N1")
assert(#decks[1].wordIds == 677 and #decks[5].wordIds == 3052,
    "the collection follows the imported deck sizes")

local owned, total = Cards.deckProgress(save, "N5")
assert(owned == 50 and total == 677, "N5 receives the 50-card starter")
owned, total = Cards.deckProgress(save, "N4")
assert(owned == 0 and total == 630, "N4 starts empty")

local entries = Cards.deckEntries(save, "N5")
assert(#entries == 677, "N5 exposes all its collection slots")
for index = 1, 50 do
    assert(entries[index].word, "deck entry has a word")
    assert(entries[index].owned, "starter deck cards are owned")
    assert(entries[index].card and entries[index].progress, "deck entry has card and progress")
end

local first = entries[1]
for _ = 1, 10 do
    SRS.grade(first.progress, true, os.time(), 10)
end
assert(Cards.deckMasteredCount(save, "N5") == 1, "mastered cards are counted by deck")
assert(Cards.deckForWordId(first.word.id) == "N5", "word maps back to the N5 deck")

local learnedCounts, learnedTotal = Cards.learnedCountsByLevel(save)
assert(learnedTotal == 1, "learned words are counted once")
assert(learnedCounts.N5 == 1, "learned words are grouped under N5")
assert(learnedCounts.N4 == 0 and learnedCounts.N3 == 0, "empty levels stay at zero")

local offers = Cards.shopOffers(save, 3)
assert(#offers == 3, "the merchant has three offers")
local seen = {}
for _, pack in ipairs(offers) do
    assert(not Cards.isOwned(save, pack.id), "owned decks never appear as offers")
    assert(pack.jlpt == "N5" or pack.jlpt == "N4", "an N5 learner only sees N5/N4 decks")
    assert(not seen[pack.id], "offers are unique")
    seen[pack.id] = true
end

return true
