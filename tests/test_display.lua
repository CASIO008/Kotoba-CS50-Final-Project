local Display = require("src.display")
local SRS = require("src.srs")

local word = { kana = "あさ", kanji = "朝", romaji = "asa", english = "morning" }
local settings = { kanji = "after_half", starTargetWord = 10 }

local progress = SRS.newProgress(0, 10)
assert(not Display.kanjiRevealed(progress, settings), "kanji is hidden at zero stars")
assert(Display.primary(word, progress, settings) == "あさ", "kana is primary while kanji is hidden")
assert(Display.optionText(word, progress, settings) == "あさ", "quiz options use kana while hidden")
assert(Display.secondary(word, progress, settings) == nil, "no secondary kana is needed while hidden")

progress.stars = 4
assert(not Display.kanjiRevealed(progress, settings), "kanji is still hidden below 50%")

progress.stars = 5
assert(Display.kanjiRevealed(progress, settings), "kanji appears at 50%")
assert(Display.primary(word, progress, settings) == "朝", "kanji becomes primary")
assert(Display.secondary(word, progress, settings) == "あさ", "kana becomes support text")

settings.kanji = "hidden"
assert(not Display.kanjiRevealed(progress, settings), "hidden mode always hides kanji")
settings.kanji = "always"
assert(Display.kanjiRevealed(progress, settings), "always mode reveals kanji immediately")

return true
