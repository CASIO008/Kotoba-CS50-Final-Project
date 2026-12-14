local WordSearch = {}

local function normalize(text)
    if type(text) ~= "string" then
        return ""
    end
    text = text:gsub("%s+", " ")
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    return text:lower()
end

local function isAscii(text)
    return not text:find("[\128-\255]")
end

-- Optimal string alignment distance (Levenshtein plus adjacent swaps).
local function distance(a, b)
    local la, lb = #a, #b
    if la == 0 then
        return lb
    end
    if lb == 0 then
        return la
    end

    local d = {}
    for i = 0, la do
        d[i] = { [0] = i }
    end
    for j = 0, lb do
        d[0][j] = j
    end

    for i = 1, la do
        for j = 1, lb do
            local cost = a:byte(i) == b:byte(j) and 0 or 1
            local value = math.min(
                d[i - 1][j] + 1,
                d[i][j - 1] + 1,
                d[i - 1][j - 1] + cost
            )
            if i > 1 and j > 1
                and a:byte(i) == b:byte(j - 1)
                and a:byte(i - 1) == b:byte(j)
            then
                value = math.min(value, d[i - 2][j - 2] + 1)
            end
            d[i][j] = value
        end
    end

    return d[la][lb]
end

local function matchValue(query, value, allowFuzzy)
    if value == "" then
        return nil
    end
    if value == query then
        return 1000, 100, value
    end
    if #query <= #value and value:sub(1, #query) == query then
        return 900, 94, value
    end
    if value:find(query, 1, true) then
        return 800, 88, value
    end
    if allowFuzzy and #query >= 2 and isAscii(query) and isAscii(value) then
        local maxLength = math.max(#query, #value)
        local similarity = maxLength > 0 and (1 - distance(query, value) / maxLength) or 0
        if similarity >= 0.55 then
            return math.floor(400 + similarity * 400), math.floor(40 + similarity * 50), value
        end
    end
    return nil
end

local function matchField(query, value, allowFuzzy, splitSegments)
    if type(value) ~= "string" or value == "" then
        return nil
    end

    local bestScore, bestPercent, bestValue
    local function consider(candidate)
        candidate = normalize(candidate)
        local score, percent, matched = matchValue(query, candidate, allowFuzzy)
        if score and (not bestScore or score > bestScore) then
            bestScore, bestPercent, bestValue = score, percent, matched
        end
    end

    consider(value)
    if splitSegments then
        for segment in value:gmatch("[^/,;]+") do
            consider(segment)
        end
    end

    return bestScore, bestPercent, bestValue
end

local FIELDS = {
    { key = "kanji", fuzzy = false, segments = false },
    { key = "kana", fuzzy = false, segments = false },
    { key = "romaji", fuzzy = true, segments = false },
    { key = "english", fuzzy = true, segments = true },
    { key = "id", fuzzy = true, segments = false },
}

function WordSearch.search(query, words, limit)
    query = normalize(query)
    if query == "" then
        return {}
    end

    local results = {}
    for _, word in ipairs(words or {}) do
        local bestScore, bestPercent, bestField, bestText
        for _, field in ipairs(FIELDS) do
            local score, percent, matched = matchField(query, word[field.key], field.fuzzy, field.segments)
            if score and (not bestScore or score > bestScore) then
                bestScore, bestPercent, bestField, bestText = score, percent, field.key, matched
            end
        end
        if bestScore then
            results[#results + 1] = {
                word = word,
                score = bestScore,
                percent = bestPercent,
                field = bestField,
                matched = bestText,
            }
        end
    end

    local function commonPrefix(a, b)
        local length = math.min(#a, #b)
        local index = 0
        while index < length and a:byte(index + 1) == b:byte(index + 1) do
            index = index + 1
        end
        return index
    end

    table.sort(results, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end

        -- Equal-confidence matches: prefer similar length and a shared prefix
        -- so "ine" prefers "inu" over unrelated three-letter words.
        local aLength = math.abs(#(a.matched or "") - #query)
        local bLength = math.abs(#(b.matched or "") - #query)
        if aLength ~= bLength then
            return aLength < bLength
        end

        local aPrefix = commonPrefix(query, a.matched or "")
        local bPrefix = commonPrefix(query, b.matched or "")
        if aPrefix ~= bPrefix then
            return aPrefix > bPrefix
        end

        return (a.word.index or 0) < (b.word.index or 0)
    end)

    if limit and #results > limit then
        for index = #results, limit + 1, -1 do
            results[index] = nil
        end
    end

    return results
end

return WordSearch
