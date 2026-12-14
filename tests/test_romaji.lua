local Romaji = require("src.romaji")
local Dictionary = require("src.dictionary")

local function expect(input, expected)
    local kana, pending = Romaji.toKana(input, true)
    assert(kana == expected, input .. " should convert to " .. expected .. ", got " .. kana)
    assert(pending == "", input .. " should not leave a pending tail, got " .. pending)
end

expect("gakkou", "がっこう")
expect("senpai", "せんぱい")
expect("kan'i", "かんい")
expect("matte", "まって")
expect("shashin", "しゃしん")
expect("tsunami", "つなみ")
expect("ji", "じ")
expect("fu", "ふ")
expect("-", "ー")
expect("nihon", "にほん")
expect("konnichiha", "こんにちは")
expect("nn", "ん")
expect("nna", "んな")

local kana, pending = Romaji.toKana("sh", false)
assert(kana == "" and pending == "sh", "incomplete sh stays pending")

kana, pending = Romaji.toKana("nihon", false)
assert(kana == "にほ" and pending == "n", "a final n stays pending until Enter")

assert(Romaji.normalizeKana(" ガッコウ。 ") == "がっこう", "katakana and punctuation normalize to hiragana")
assert(Romaji.normalizeKana("あめ") == "あめ", "kana ending in め survives normalization")
assert(Romaji.normalizeKana("かぜ") == "かぜ", "kana ending in ぜ survives normalization")
for _, word in ipairs(Dictionary.words) do
    assert(Romaji.normalizeKana(word.kana) ~= "", "kana normalization keeps a reading: " .. word.id)
end
assert(Romaji.isRomajiText("gakkou"), "latin input is recognized")
assert(Romaji.isRomajiText("-"), "the long-vowel mark is recognized as romaji input")
assert(not Romaji.isRomajiText("がっこう"), "japanese input is not treated as romaji")

for _, word in ipairs(Dictionary.words) do
    local converted = Romaji.toKana(word.romaji, true)
    local accepted = Romaji.normalizeKana(converted) == Romaji.normalizeKana(word.kana)
    if not accepted then
        for _, alias in ipairs(word.kanaAliases or {}) do
            if Romaji.normalizeKana(converted) == Romaji.normalizeKana(alias) then
                accepted = true
                break
            end
        end
    end
    assert(accepted, word.id .. " romaji should match its kana: " .. word.romaji .. " -> " .. converted)
end

return true
