local KanaData = require("src.data.kana")
local SRS = require("src.srs")
local Util = require("src.util")

local Kana = {
    data = KanaData,
    scripts = { "hiragana", "katakana" },
    TYPES = { "basic", "variant", "combination" },
    TARGET = 10,
}

local TYPE_LABELS = {
    basic = "Basic",
    variant = "Variants",
    combination = "Combinations",
}

local SCRIPT_LABELS = {
    hiragana = "Hiragana",
    katakana = "Katakana",
}

function Kana.label(script)
    return SCRIPT_LABELS[script] or script
end

function Kana.typeLabel(kind)
    return TYPE_LABELS[kind] or kind
end

function Kana.ensure(save)
    save.kana = save.kana or { target = Kana.TARGET, progress = { hiragana = {}, katakana = {} } }
    save.kana.progress = save.kana.progress or { hiragana = {}, katakana = {} }
    for _, script in ipairs(Kana.scripts) do
        save.kana.progress[script] = save.kana.progress[script] or {}
        for _, progress in pairs(save.kana.progress[script]) do
            -- Kana learned under the old five-star target keep their progress.
            if progress.learned and (progress.stars or 0) < Kana.TARGET then
                progress.stars = Kana.TARGET
            end
            progress.target = Kana.TARGET
        end
    end
    save.kana.target = Kana.TARGET
    return save.kana
end

function Kana.get(save, id)
    return KanaData.byId[id]
end

function Kana.getProgress(save, id)
    Kana.ensure(save)
    local entry = KanaData.byId[id]
    if not entry then
        return nil
    end
    local bucket = save.kana.progress[entry.script]
    if not bucket[id] then
        bucket[id] = SRS.newProgress(0, save.kana.target)
    end
    local progress = bucket[id]
    progress.target = save.kana.target
    return progress
end

function Kana.peekProgress(save, id)
    Kana.ensure(save)
    local entry = KanaData.byId[id]
    if not entry then
        return nil
    end
    return save.kana.progress[entry.script][id]
end

function Kana.record(save, id, correct, now)
    local entry = KanaData.byId[id]
    if not entry then
        return nil
    end
    local progress = Kana.getProgress(save, id)
    local wasLearned = SRS.isLearned(progress, save.kana.target)
    SRS.grade(progress, correct, now, save.kana.target)
    local learned = SRS.isLearned(progress, save.kana.target)
    return progress, (not wasLearned and learned), entry
end

function Kana.markScriptKnown(save, script, now)
    Kana.ensure(save)
    now = now or os.time()
    local target = save.kana.target
    local scriptData = KanaData[script]
    if not scriptData then
        return
    end
    for _, entry in ipairs(scriptData.basic) do
        local progress = Kana.getProgress(save, entry.id)
        progress.stars = target
        progress.target = target
        progress.learned = true
        progress.correct = math.max(progress.correct or 0, target)
        progress.box = math.max(progress.box or 0, 2)
        progress.stage = SRS.MAX_STAGE
        progress.lastSeen = now
        progress.nextReview = now + SRS.INTERVALS[2]
    end
end

function Kana.markAllKnown(save, now)
    Kana.markScriptKnown(save, "hiragana", now)
    Kana.markScriptKnown(save, "katakana", now)
end

function Kana.learnedCount(save, script, kind)
    Kana.ensure(save)
    kind = kind or "basic"
    local entries = KanaData[script] and KanaData[script][kind] or {}
    local count = 0
    local target = save.kana.target
    local bucket = save.kana.progress[script] or {}
    for _, entry in ipairs(entries) do
        local progress = bucket[entry.id]
        if progress and SRS.isLearned(progress, target) then
            count = count + 1
        end
    end
    return count
end

function Kana.isScriptComplete(save, script, kind)
    kind = kind or "basic"
    local entries = KanaData[script] and KanaData[script][kind] or {}
    return #entries > 0 and Kana.learnedCount(save, script, kind) >= #entries
end

function Kana.isComplete(save)
    return Kana.isScriptComplete(save, "hiragana", "basic")
        and Kana.isScriptComplete(save, "katakana", "basic")
end

function Kana.completion(save, script, kind)
    kind = kind or "basic"
    local entries = KanaData[script] and KanaData[script][kind] or {}
    local total = #entries
    local learned = Kana.learnedCount(save, script, kind)
    return learned, total, total > 0 and learned / total or 0
end

function Kana.totalCompletion(save)
    local learned = 0
    local total = 0
    for _, script in ipairs(Kana.scripts) do
        local l, t = Kana.completion(save, script, "basic")
        learned = learned + l
        total = total + t
    end
    return learned, total, total > 0 and learned / total or 0
end

function Kana.dueCount(save, script, kind, now)
    Kana.ensure(save)
    kind = kind or "basic"
    local entries = KanaData[script] and KanaData[script][kind] or {}
    local bucket = save.kana.progress[script] or {}
    local count = 0
    now = now or os.time()
    for _, entry in ipairs(entries) do
        local progress = bucket[entry.id]
        if progress and SRS.isLearned(progress, save.kana.target) and SRS.isDue(progress, now) then
            count = count + 1
        end
    end
    return count
end

-- Learning follows the planting model: the session starts with an active group
-- of seven kana and only promotes the next unlearned kana when one is learned.
function Kana.learningPool(save, script, kind, focusId)
    Kana.ensure(save)
    kind = kind or "basic"
    local entries = KanaData[script] and KanaData[script][kind] or {}
    local bucket = save.kana.progress[script] or {}
    local target = save.kana.target
    local pool = {}
    local focusEntry = nil

    for _, entry in ipairs(entries) do
        local progress = bucket[entry.id]
        if not (progress and SRS.isLearned(progress, target)) then
            if entry.id == focusId then
                focusEntry = entry
            else
                pool[#pool + 1] = entry
            end
        end
    end

    if focusEntry then
        table.insert(pool, 1, focusEntry)
    end
    return pool
end

function Kana.queue(save, script, kind, count, options)
    Kana.ensure(save)
    kind = kind or "basic"
    options = options or {}
    count = count or 10

    local scriptData = KanaData[script]
    if not scriptData then
        return {}
    end

    local entries = scriptData[kind] or {}
    local target = save.kana.target
    local now = os.time()
    local candidates = {}
    local bucket = save.kana.progress[script] or {}
    local focusId = options.focusId

    for index, entry in ipairs(entries) do
        local progress = bucket[entry.id]
        local learned = progress and SRS.isLearned(progress, target)
        local due = progress and SRS.isDue(progress, now)
        if (not learned) or options.review or due then
            candidates[#candidates + 1] = {
                entry = entry,
                index = index,
                progress = progress,
                learned = learned or false,
                due = due or false,
            }
        end
    end

    if #candidates == 0 then
        for index, entry in ipairs(entries) do
            candidates[#candidates + 1] = {
                entry = entry,
                index = index,
                progress = bucket[entry.id],
                learned = true,
                due = false,
            }
        end
    end

    -- Learning sessions follow the gojuon order (a, i, u, e, o; ka, ki, ku,
    -- ke, ko; ...). Ties keep the data order so the families are introduced in
    -- sequence instead of being shuffled.
    table.sort(candidates, function(a, b)
        if a.entry.id == focusId then
            return true
        elseif b.entry.id == focusId then
            return false
        end
        if options.review and a.due ~= b.due then
            return a.due
        end
        local sa = a.progress and (a.progress.stars or 0) or 0
        local sb = b.progress and (b.progress.stars or 0) or 0
        if sa ~= sb then
            return sa < sb
        end
        return a.index < b.index
    end)

    local result = {}
    for index = 1, math.min(count, #candidates) do
        result[#result + 1] = candidates[index].entry
    end

    return result
end

function Kana.nextUnmastered(save, script, kind, exclude)
    kind = kind or "basic"
    exclude = exclude or {}
    local target = save.kana.target
    local bucket = save.kana.progress[script] or {}
    local entries = KanaData[script] and KanaData[script][kind] or {}
    for _, entry in ipairs(entries) do
        local progress = bucket[entry.id]
        if not exclude[entry.id] and not (progress and SRS.isLearned(progress, target)) then
            return entry
        end
    end
    return nil
end

function Kana.optionPool(script, kind, direction)
    local entries = KanaData[script] and KanaData[script][kind] or {}
    if direction == "romaji_to_kana" then
        local unique = {}
        local seen = {}
        for _, entry in ipairs(entries) do
            if not seen[entry.romaji] then
                seen[entry.romaji] = true
                unique[#unique + 1] = entry
            end
        end
        return unique
    end
    return entries
end

function Kana.buildQuestion(save, entry, kind)
    local progress = Kana.getProgress(save, entry.id)
    local direction = (progress.stars or 0) >= 2 and "romaji_to_kana" or "kana_to_romaji"
    local pool = Kana.optionPool(entry.script, kind, direction)
    local options = { entry }
    local seen = { [entry.romaji] = true }
    local candidates = {}

    for _, candidate in ipairs(pool) do
        if candidate.id ~= entry.id and not seen[candidate.romaji] then
            -- Avoid duplicate visible kana for the same romaji.
            candidates[#candidates + 1] = candidate
        end
    end

    Util.shuffle(candidates)
    for _, candidate in ipairs(candidates) do
        if #options >= 3 then
            break
        end
        options[#options + 1] = candidate
        seen[candidate.romaji] = true
    end

    Util.shuffle(options)
    local correctIndex = 1
    for index, option in ipairs(options) do
        if option.id == entry.id then
            correctIndex = index
            break
        end
    end

    return {
        direction = direction,
        options = options,
        correctIndex = correctIndex,
    }
end

return Kana
