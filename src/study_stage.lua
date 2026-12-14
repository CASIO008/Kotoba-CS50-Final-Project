-- Word study presentation for the watering quiz.
-- The first two plant stages keep the Japanese word readable (kana, then
-- furigana). The young-tree stage removes the furigana and asks for the kana
-- reading instead, in both choosing and typing modes.

local SRS = require("src.srs")

local StudyStage = {}

local LABELS = {
    [1] = "Kana to English",
    [2] = "Furigana to English",
    [3] = "Kanji to Kana",
}

local DIRECTIONS = {
    [1] = "kana_to_english",
    [2] = "furigana_to_english",
    [3] = "kanji_to_kana",
}

function StudyStage.forProgress(progress, settings)
    local target = (progress and progress.target)
        or (settings and settings.starTargetWord)
        or SRS.DEFAULT_WORD_TARGET
    local visualStage = SRS.stageFor(progress, target)
    if visualStage <= 1 then
        return 1
    elseif visualStage == 2 then
        return 2
    end
    return 3
end

function StudyStage.forStars(stars, target)
    target = target or SRS.DEFAULT_WORD_TARGET
    return StudyStage.forProgress({ stars = stars or 0, target = target }, { starTargetWord = target })
end

function StudyStage.prompt(word, stage)
    stage = stage or 1
    if stage == 1 then
        return { kind = "kana", text = word.kana }
    elseif stage == 2 then
        if word.kanji then
            return { kind = "furigana", text = word.kanji, ruby = word.kana }
        end
        return { kind = "kana", text = word.kana }
    end

    if word.kanji then
        return { kind = "kanji", text = word.kanji }
    end
    -- Defensive fallback for future words that do not have a kanji form yet.
    return { kind = "english", text = word.english }
end

function StudyStage.optionKind(stage)
    return (stage or 1) >= 3 and "kana" or "english"
end

function StudyStage.inputKind(stage)
    return (stage or 1) >= 3 and "kana" or "english"
end

local function formatKey(stage)
    stage = stage or 1
    if stage >= 3 then
        return 3
    elseif stage == 2 then
        return 2
    end
    return 1
end

function StudyStage.direction(stage)
    return DIRECTIONS[formatKey(stage)]
end

function StudyStage.label(stage, promptKind)
    stage = stage or 1
    if stage >= 3 and promptKind == "english" then
        return "English to Kana"
    elseif stage == 2 and promptKind == "kana" then
        return "Kana to English"
    end
    return LABELS[formatKey(stage)]
end

function StudyStage.instruction(stage, answerMode)
    stage = stage or 1
    if stage >= 3 then
        return answerMode == "typing" and "Type the reading in kana" or "Choose the kana reading"
    end
    return answerMode == "typing" and "Type the English meaning" or "Choose the English meaning"
end

function StudyStage.hint(stage, answerMode)
    stage = stage or 1
    if stage >= 3 and answerMode == "typing" then
        return "Romaji is converted live · Japanese IME also works · Enter to check"
    elseif stage >= 3 then
        return "Click a reading or press 1–4"
    end
    return answerMode == "typing" and "Type your answer and press Enter" or "Click an answer or press 1–4"
end

function StudyStage.acceptedKana(word)
    local result = {}
    local seen = {}
    if word and word.kana and word.kana ~= "" then
        result[#result + 1] = word.kana
        seen[word.kana] = true
    end
    for _, alternative in ipairs(word and word.kanaAliases or {}) do
        if not seen[alternative] then
            result[#result + 1] = alternative
            seen[alternative] = true
        end
    end
    return result
end

return StudyStage
