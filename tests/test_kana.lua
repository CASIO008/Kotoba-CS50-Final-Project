local Kana = require("src.kana")
local SRS = require("src.srs")

local save = {
    settings = { starTargetWord = 10, starTargetKana = 10 },
    kana = { target = 10, progress = { hiragana = {}, katakana = {} } },
}

Kana.ensure(save)
assert(save.kana.target == 10, "kana target is set")

local hLearned, hTotal = Kana.completion(save, "hiragana", "basic")
assert(hLearned == 0 and hTotal == 46, "hiragana starts at 0/46")

local entry = Kana.data.hiragana.basic[1]
local progress = Kana.getProgress(save, entry.id)
assert(progress.stars == 0, "kana starts with zero stars")

local now = os.time()
for index = 1, 10 do
    local _, justLearned = Kana.record(save, entry.id, true, now + index)
    if index < 10 then
        assert(not justLearned, "kana is not learned before the target")
    else
        assert(justLearned, "kana is learned on the target star")
    end
end
assert(Kana.getProgress(save, entry.id).learned, "kana progress is learned")
assert(Kana.learnedCount(save, "hiragana", "basic") == 1, "learned counter works")

local queue = Kana.queue(save, "hiragana", "basic", 10)
assert(#queue == 10, "practice queue has ten entries")
assert(queue[1].id ~= entry.id, "learned kana is not first in the fresh queue")

local fresh = {
    settings = {},
    kana = { target = 10, progress = { hiragana = {}, katakana = {} } },
}
Kana.ensure(fresh)
local ordered = Kana.queue(fresh, "hiragana", "basic", 10)
for index = 1, 10 do
    assert(ordered[index].id == Kana.data.hiragana.basic[index].id,
        "learning session follows gojuon order")
end

local pool = Kana.learningPool(fresh, "hiragana", "basic")
assert(#pool == 46, "the learning pool contains every unlearned kana")
for index = 1, 10 do
    assert(pool[index].id == Kana.data.hiragana.basic[index].id,
        "the learning pool keeps gojuon order")
end
for _ = 1, 10 do
    Kana.record(fresh, pool[1].id, true, now)
end
local afterLearn = Kana.learningPool(fresh, "hiragana", "basic")
assert(#afterLearn == 45, "learned kana leave the learning pool")
assert(afterLearn[1].id == pool[2].id, "the next kana is promoted after a kana is learned")

local question = Kana.buildQuestion(save, Kana.data.hiragana.basic[2], "basic")
assert(#question.options == 3, "kana question has three options")
assert(question.correctIndex >= 1 and question.correctIndex <= 3, "kana question has a correct index")

Kana.markScriptKnown(save, "hiragana")
assert(Kana.isScriptComplete(save, "hiragana", "basic"), "hiragana can be marked known")
assert(not Kana.isComplete(save), "garden gate still waits for katakana")

Kana.markScriptKnown(save, "katakana")
assert(Kana.isComplete(save), "both scripts complete the gate")

local allQueue = Kana.queue(save, "hiragana", "basic", 10, { review = true })
assert(#allQueue > 0, "review queue still returns practiced kana")

return true
