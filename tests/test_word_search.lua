local WordSearch = require("src.word_search")

local words = {
    {
        id = "inu",
        kanji = "犬",
        kana = "いぬ",
        romaji = "inu",
        english = "dog",
        category = "nature",
        index = 1,
    },
    {
        id = "mizu",
        kanji = "水",
        kana = "みず",
        romaji = "mizu",
        english = "water",
        category = "food",
        index = 2,
    },
    {
        id = "ohayou",
        kana = "おはよう",
        romaji = "ohayou",
        english = "good morning",
        category = "greetings",
        index = 3,
    },
}

local exactKanji = WordSearch.search("犬", words, 5)
assert(#exactKanji > 0, "kanji search returns a result")
assert(exactKanji[1].word.id == "inu", "kanji exact match finds inu")
assert(exactKanji[1].percent == 100, "kanji exact match is 100%")

local exactKana = WordSearch.search("いぬ", words, 5)
assert(exactKana[1].word.id == "inu" and exactKana[1].percent == 100, "kana exact match is 100%")

local exactRomaji = WordSearch.search("inu", words, 5)
assert(exactRomaji[1].word.id == "inu" and exactRomaji[1].percent == 100, "romaji exact match is 100%")

local fuzzyRomaji = WordSearch.search("ine", words, 5)
assert(fuzzyRomaji[1].word.id == "inu", "fuzzy input finds the closest romaji")
assert(fuzzyRomaji[1].percent > 50 and fuzzyRomaji[1].percent < 100, "fuzzy matches show partial confidence")

local longVowel = WordSearch.search("ohayo", words, 5)
assert(longVowel[1].word.id == "ohayou", "short romaji finds the long-vowel spelling")

local english = WordSearch.search("water", words, 5)
assert(english[1].word.id == "mizu" and english[1].percent == 100, "English exact match finds mizu")

local fuzzyEnglish = WordSearch.search("watre", words, 5)
assert(fuzzyEnglish[1].word.id == "mizu", "transposed English spelling finds water")

local segmented = WordSearch.search("morning", words, 5)
assert(#segmented > 0 and segmented[1].word.id == "ohayou", "English slash segments are searchable")

local empty = WordSearch.search("", words, 5)
assert(#empty == 0, "empty query returns no results")

local none = WordSearch.search("zzzz", words, 5)
assert(#none == 0, "unrelated input returns no results")
