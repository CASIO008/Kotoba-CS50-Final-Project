local Util = require("src.util")
local Words = require("src.data.words")
local Grammar = require("src.data.grammar")

local Dictionary = {
    words = Words,
    grammar = Grammar,
    byId = {},
    categories = {},
    categoryOrder = {},
    ready = false,
}

local CATEGORY_LABELS = {
    greetings = "Greetings",
    numbers = "Numbers",
    food = "Food & drink",
    family = "People & family",
    time = "Time",
    places = "Places",
    verbs = "Verbs",
    adjectives = "Adjectives",
    adverbs = "Adverbs",
    colors = "Colors",
    nature = "Nature",
    body = "Body",
    pronouns = "Pronouns",
    expressions = "Expressions",
    general = "Vocabulary",
}

function Dictionary.init()
    if Dictionary.ready then
        return Dictionary
    end

    Dictionary.byId = {}
    Dictionary.categories = {}
    Dictionary.categoryOrder = {}

    for index, word in ipairs(Dictionary.words) do
        word.index = index
        Dictionary.byId[word.id] = word

        if not Dictionary.categories[word.category] then
            Dictionary.categories[word.category] = { words = {} }
            Dictionary.categoryOrder[#Dictionary.categoryOrder + 1] = word.category
        end
        Dictionary.categories[word.category].words[#Dictionary.categories[word.category].words + 1] = word
    end

    table.sort(Dictionary.categoryOrder)
    Dictionary.ready = true
    return Dictionary
end

function Dictionary.get(id)
    return Dictionary.byId[id]
end

function Dictionary.label(category)
    return CATEGORY_LABELS[category] or category
end

function Dictionary.randomDistractors(word, count, rng)
    count = count or 3
    local seen = { [word.id] = true }
    local result = {}

    local function add(list)
        Util.shuffle(list, rng)
        for _, candidate in ipairs(list) do
            if #result >= count then
                return
            end
            if not seen[candidate.id] and candidate.english ~= word.english then
                seen[candidate.id] = true
                result[#result + 1] = candidate
            end
        end
    end

    -- Prefer words from the same JLPT band. This keeps distractors plausible
    -- now that the dictionary spans the full imported collection.
    local sameCategory = {}
    local sameLevel = {}
    local leftovers = {}
    for _, candidate in ipairs(Dictionary.words) do
        if candidate.id ~= word.id and candidate.english ~= word.english then
            local levelMatch = candidate.jlpt == word.jlpt
            if levelMatch and candidate.category == word.category then
                sameCategory[#sameCategory + 1] = candidate
            elseif levelMatch then
                sameLevel[#sameLevel + 1] = candidate
            else
                leftovers[#leftovers + 1] = candidate
            end
        end
    end

    add(sameCategory)
    add(sameLevel)
    add(leftovers)
    return result
end

function Dictionary.acceptedEnglish(word)
    local variants = {}
    local seen = {}
    local function add(value)
        value = tostring(value or "")
        value = value:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
        value = value:lower()
        if value ~= "" and not seen[value] then
            seen[value] = true
            variants[#variants + 1] = value
        end
    end
    if word then
        for part in tostring(word.english or ""):gmatch("[^/]+") do
            add(part)
            add(part:gsub("%s*%b()%s*", " "))
            add(part:gsub("^%s*[Tt][Oo]%s+", ""))
        end
        for _, alias in ipairs(word.englishAliases or {}) do
            add(alias)
            add(alias:gsub("%s*%b()%s*", " "))
            add(alias:gsub("^%s*[Tt][Oo]%s+", ""))
        end
    end
    return variants
end

function Dictionary.validate()
    local errors = {}
    local ids = {}

    for index, word in ipairs(Dictionary.words) do
        local prefix = "word " .. index .. ": "
        if type(word.id) ~= "string" or word.id == "" then
            errors[#errors + 1] = prefix .. "missing id"
        elseif ids[word.id] then
            errors[#errors + 1] = prefix .. "duplicate id " .. word.id
        else
            ids[word.id] = true
        end

        if type(word.kana) ~= "string" or word.kana == "" then
            errors[#errors + 1] = prefix .. "missing kana"
        end
        if type(word.romaji) ~= "string" or word.romaji == "" then
            errors[#errors + 1] = prefix .. "missing romaji"
        end
        if type(word.english) ~= "string" or word.english == "" then
            errors[#errors + 1] = prefix .. "missing english"
        end
        if word.englishAliases and type(word.englishAliases) ~= "table" then
            errors[#errors + 1] = prefix .. "invalid english aliases"
        end
        if type(word.category) ~= "string" or word.category == "" then
            errors[#errors + 1] = prefix .. "missing category"
        end
        if type(word.jlpt) ~= "string" or not word.jlpt:match("^N[1-5]$") then
            errors[#errors + 1] = prefix .. "missing JLPT level"
        end
        if word.example and (type(word.example.jp) ~= "string" or type(word.example.en) ~= "string") then
            errors[#errors + 1] = prefix .. "invalid example"
        end
    end

    for category, entry in pairs(Dictionary.categories) do
        if #entry.words < 2 then
            errors[#errors + 1] = "category " .. category .. " needs at least 2 words"
        end
    end

    for index, note in ipairs(Dictionary.grammar) do
        local prefix = "grammar " .. index .. ": "
        if type(note.id) ~= "string" or note.id == "" then
            errors[#errors + 1] = prefix .. "missing id"
        end
        if type(note.title) ~= "string" or note.title == "" then
            errors[#errors + 1] = prefix .. "missing title"
        end
        if type(note.body) ~= "string" or note.body == "" then
            errors[#errors + 1] = prefix .. "missing body"
        end
        if type(note.examples) ~= "table" or #note.examples == 0 then
            errors[#errors + 1] = prefix .. "missing examples"
        end
        if note.exercises ~= nil then
            if type(note.exercises) ~= "table" or #note.exercises == 0 then
                errors[#errors + 1] = prefix .. "invalid exercises"
            else
                for exerciseIndex, exercise in ipairs(note.exercises) do
                    local exercisePrefix = prefix .. "exercise " .. exerciseIndex .. ": "
                    if type(exercise.before) ~= "string" or type(exercise.after) ~= "string" then
                        errors[#errors + 1] = exercisePrefix .. "missing sentence frame"
                    end
                    if type(exercise.answer) ~= "string" or exercise.answer == "" then
                        errors[#errors + 1] = exercisePrefix .. "missing answer"
                    end
                    if type(exercise.choices) ~= "table" or #exercise.choices < 2 then
                        errors[#errors + 1] = exercisePrefix .. "needs choices"
                    else
                        local hasAnswer = false
                        for _, choice in ipairs(exercise.choices) do
                            if choice == exercise.answer then
                                hasAnswer = true
                            end
                        end
                        if not hasAnswer then
                            errors[#errors + 1] = exercisePrefix .. "choices do not include the answer"
                        end
                    end
                    if type(exercise.translation) ~= "string" or exercise.translation == "" then
                        errors[#errors + 1] = exercisePrefix .. "missing translation"
                    end
                end
            end
        end
    end

    return errors
end

Dictionary.init()

return Dictionary
