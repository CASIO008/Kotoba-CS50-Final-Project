local Dictionary = require("src.dictionary")
local GrammarQuiz = require("src.states.grammar_quiz")

local patterns = 0
local exercises = 0
for _, note in ipairs(Dictionary.grammar) do
    assert(note.exercises and #note.exercises >= 6, "grammar note has exercises: " .. note.id)
    patterns = patterns + 1
    for _, exercise in ipairs(note.exercises) do
        exercises = exercises + 1
        assert(exercise.before and exercise.before ~= "", "exercise has a sentence start")
        assert(exercise.after and exercise.after ~= "", "exercise has a sentence end")
        assert(exercise.answer and exercise.answer ~= "", "exercise has an answer")
        assert(exercise.translation and exercise.translation ~= "", "exercise has a translation")
        assert(exercise.explanation and exercise.explanation ~= "", "exercise has an explanation")
        local found = false
        for _, choice in ipairs(exercise.choices or {}) do
            if choice == exercise.answer then
                found = true
            end
        end
        assert(found, "exercise choices include the answer: " .. exercise.answer)
    end
end
assert(patterns == 8, "expected eight grammar patterns")
assert(exercises == 48, "expected forty-eight grammar exercises")

local save = {
    settings = {
        answerMode = "choosing",
        studyBackground = "light",
        practiceFont = "noto",
    },
}
GrammarQuiz:enter(save)
assert(GrammarQuiz.isOpen, "grammar session opens")
assert(#GrammarQuiz.queue == 16, "grammar session samples two exercises per pattern")
local seen = {}
for _, item in ipairs(GrammarQuiz.queue) do
    seen[item.note.id] = (seen[item.note.id] or 0) + 1
end
for _, note in ipairs(Dictionary.grammar) do
    assert(seen[note.id] == 2, "every pattern appears twice: " .. note.id)
end

local function correctIndex()
    for index, option in ipairs(GrammarQuiz.questionOptions) do
        if option == GrammarQuiz.exercise.answer then
            return index
        end
    end
    return nil
end

assert(correctIndex(), "the correct form is available")
GrammarQuiz:leave()
return true
