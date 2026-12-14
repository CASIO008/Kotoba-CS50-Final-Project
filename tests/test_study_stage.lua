local StudyStage = require("src.study_stage")

local word = {
    id = "gakkou",
    kana = "がっこう",
    kanji = "学校",
    english = "school",
}

local noKanji = {
    id = "ringo",
    kana = "りんご",
    english = "apple",
    kanaAliases = { "リンゴ" },
}

assert(StudyStage.forStars(0, 10) == 1, "seed uses the kana format")
assert(StudyStage.forStars(4, 10) == 1, "sprout still uses the kana format")
assert(StudyStage.forStars(5, 10) == 2, "sapling uses furigana")
assert(StudyStage.forStars(7, 10) == 2, "young sapling still uses furigana")
assert(StudyStage.forStars(8, 10) == 3, "young tree uses kanji only")
assert(StudyStage.forStars(9, 10) == 3, "young tree stays on kanji only")
assert(StudyStage.forStars(10, 10) == 3, "a mature word remains on the final format")

assert(StudyStage.forStars(2, 5) == 1, "a five-star target keeps early stars in kana")
assert(StudyStage.forStars(3, 5) == 2, "a five-star target moves to furigana at 3")
assert(StudyStage.forStars(4, 5) == 3, "a five-star target moves to kanji at 4")

local prompt = StudyStage.prompt(word, 1)
assert(prompt.kind == "kana" and prompt.text == "がっこう", "stage one prompts with kana")

prompt = StudyStage.prompt(word, 2)
assert(prompt.kind == "furigana", "stage two prompts with furigana")
assert(prompt.text == "学校" and prompt.ruby == "がっこう", "furigana carries the reading")

prompt = StudyStage.prompt(word, 3)
assert(prompt.kind == "kanji" and prompt.text == "学校", "stage three prompts with kanji only")
assert(prompt.ruby == nil, "stage three does not expose the reading in the prompt")

assert(StudyStage.optionKind(1) == "english", "early choices are English")
assert(StudyStage.optionKind(2) == "english", "furigana choices are English")
assert(StudyStage.optionKind(3) == "kana", "final choices are kana")
assert(StudyStage.inputKind(1) == "english", "early typing is English")
assert(StudyStage.inputKind(2) == "english", "furigana typing is English")
assert(StudyStage.inputKind(3) == "kana", "final typing is kana")

prompt = StudyStage.prompt(noKanji, 2)
assert(prompt.kind == "kana" and prompt.text == "りんご", "no-kanji words keep kana at stage two")

prompt = StudyStage.prompt(noKanji, 3)
assert(prompt.kind == "english" and prompt.text == "apple", "no-kanji words fall back to English at stage three")
assert(StudyStage.optionKind(3) == "kana", "fallback stage three still accepts kana")

local accepted = StudyStage.acceptedKana(noKanji)
assert(accepted[1] == "りんご" and accepted[2] == "リンゴ", "accepted readings include aliases")
assert(StudyStage.direction(3) == "kanji_to_kana", "stage three has an explicit direction")
assert(StudyStage.label(2) == "Furigana to English", "stage labels describe the task")
assert(StudyStage.label(3, "kanji") == "Kanji to Kana", "the kanji stage label is explicit")
assert(StudyStage.label(3, "english") == "English to Kana", "the fallback label is explicit")
assert(StudyStage.label(2, "kana") == "Kana to English", "a no-kanji sapling keeps the kana label")

return true
