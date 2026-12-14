local Dictionary = require("src.dictionary")
local StudyStage = require("src.study_stage")
local Util = require("src.util")

local StudyQuestion = {}

local function optionValue(word, kind)
    return kind == "kana" and word.kana or word.english
end

local function buildOptions(word, kind)
    local options = { word }
    local seen = { [optionValue(word, kind)] = true }

    local function add(candidate)
        if #options >= 3 or not candidate or candidate.id == word.id then
            return
        end
        local value = optionValue(candidate, kind)
        if not value or seen[value] then
            return
        end
        seen[value] = true
        options[#options + 1] = candidate
    end

    for _, distractor in ipairs(Dictionary.randomDistractors(word, 12)) do
        add(distractor)
    end

    if #options < 3 then
        local pool = {}
        for _, candidate in ipairs(Dictionary.words) do
            local value = optionValue(candidate, kind)
            if candidate.id ~= word.id and value and not seen[value] then
                pool[#pool + 1] = candidate
            end
        end
        Util.shuffle(pool)
        for _, candidate in ipairs(pool) do
            if #options >= 3 then
                break
            end
            add(candidate)
        end
    end

    Util.shuffle(options)
    local correctIndex = 1
    for index, option in ipairs(options) do
        if option.id == word.id then
            correctIndex = index
            break
        end
    end
    return options, correctIndex
end

function StudyQuestion.build(save, word, progress)
    if not word then
        return nil
    end
    local stage = StudyStage.forProgress(progress, save.settings)
    local optionKind = StudyStage.optionKind(stage)
    local options, correctIndex = buildOptions(word, optionKind)
    return {
        stage = stage,
        direction = StudyStage.direction(stage),
        prompt = StudyStage.prompt(word, stage),
        optionKind = optionKind,
        inputKind = StudyStage.inputKind(stage),
        options = options,
        correctIndex = correctIndex,
        sentence = word.example and word.example.jp or nil,
    }
end

return StudyQuestion
