local json = require("lib.json")
local Util = require("src.util")
local CharacterStyle = require("src.character_style")
local PracticeFonts = require("src.practice_fonts")

local Save = {}

Save.FILE = "save.json"
Save.VERSION = 5
Save.lastLoadError = nil

local function previousDateKey(now)
    local t = os.date("*t", now)
    return os.date("%Y-%m-%d", os.time({
        year = t.year,
        month = t.month,
        day = t.day - 1,
        hour = 12,
        min = 0,
        sec = 0,
    }))
end

function Save.new()
    local now = os.time()
    return {
        version = Save.VERSION,
        createdAt = now,
        updatedAt = now,
        sunlight = 0,
        level = 1,
        xp = 0,
        streak = 0,
        lastStudyDate = nil,
        studyDays = {},
        settings = {
            romaji = true,
            sfx = true,
            music = true,
            kanji = "after_half",
            starTargetKana = 10,
            starTargetWord = 10,
            characterColor = CharacterStyle.DEFAULT_COLOR,
            answerMode = "choosing",
            practiceFont = PracticeFonts.DEFAULT,
            studyBackground = "light",
        },
        onboarding = {
            done = false,
            kanaPath = nil,
            legacyBypass = false,
            gardenUnlocked = false,
        },
        kana = {
            target = 10,
            progress = {
                hiragana = {},
                katakana = {},
            },
        },
        packs = {},
        cards = {},
        progress = {},
        garden = {},
        shop = {
            rotation = 0,
        },
        farm = {
            slots = {},
            canCapacity = 10,
            water = 10,
            plantingMode = "manual",
        },
        needsCardMigration = false,
        needsDeckMigration = false,
    }
end

function Save.exists()
    return love.filesystem.getInfo(Save.FILE) ~= nil
end

local function normalizeProgress(progress, target)
    target = target or 10
    progress.box = Util.clamp(tonumber(progress.box) or 0, 0, 5)
    progress.stage = Util.clamp(tonumber(progress.stage) or 0, 0, 4)
    progress.target = Util.clamp(tonumber(progress.target) or target, 1, 20)

    if progress.stars == nil then
        progress.stars = math.floor(progress.stage / 4 * progress.target + 0.5)
    end
    progress.stars = Util.clamp(tonumber(progress.stars) or 0, 0, progress.target)
    progress.learned = progress.learned == true or progress.stars >= progress.target
    progress.priority = math.max(0, tonumber(progress.priority) or 0)
    progress.lastWatered = tonumber(progress.lastWatered) or 0
    progress.nextReview = tonumber(progress.nextReview) or 0
    progress.correct = math.max(0, tonumber(progress.correct) or 0)
    progress.wrong = math.max(0, tonumber(progress.wrong) or 0)
    progress.lastSeen = tonumber(progress.lastSeen) or 0
    return progress
end

function Save.normalize(data)
    local base = Save.new()
    if type(data) ~= "table" then
        return base
    end

    local oldVersion = tonumber(data.version) or 1
    local isLegacy = oldVersion < 2
    local legacyPoints = isLegacy and tonumber(data.points) or nil
    local needsDeckMigration = oldVersion < 5

    for key, value in pairs(base) do
        if data[key] == nil then
            data[key] = value
        end
    end

    data.version = Save.VERSION
    data.needsDeckMigration = needsDeckMigration
    data.createdAt = tonumber(data.createdAt) or base.createdAt
    data.updatedAt = tonumber(data.updatedAt) or base.updatedAt
    if isLegacy then
        data.sunlight = math.max(0, legacyPoints or tonumber(data.sunlight) or 0)
    else
        data.sunlight = math.max(0, tonumber(data.sunlight) or 0)
    end
    data.points = nil
    data.level = math.max(1, tonumber(data.level) or 1)
    data.xp = math.max(0, tonumber(data.xp) or 0)
    data.streak = math.max(0, tonumber(data.streak) or 0)
    data.streak = math.max(0, tonumber(data.streak) or 0)

    if type(data.settings) ~= "table" then
        data.settings = base.settings
    else
        data.settings.romaji = data.settings.romaji ~= false
        data.settings.sfx = data.settings.sfx ~= false
        data.settings.music = data.settings.music ~= false
        if data.settings.kanji ~= "hidden" then
            data.settings.kanji = "after_half"
        end
        data.settings.starTargetKana = Util.clamp(tonumber(data.settings.starTargetKana) or 5, 3, 10)
        data.settings.starTargetWord = Util.clamp(tonumber(data.settings.starTargetWord) or 10, 5, 10)
        if not CharacterStyle.isValidColor(data.settings.characterColor) then
            data.settings.characterColor = CharacterStyle.DEFAULT_COLOR
        end
        if data.settings.answerMode ~= "typing" then
            data.settings.answerMode = "choosing"
        end
        if not PracticeFonts.isValid(data.settings.practiceFont) then
            data.settings.practiceFont = PracticeFonts.DEFAULT
        end
        data.settings.studyLayout = nil
        if data.settings.studyBackground ~= "dark" then
            data.settings.studyBackground = "light"
        end
    end

    if isLegacy then
        data.onboarding = {
            done = true,
            kanaPath = "legacy",
            legacyBypass = true,
            gardenUnlocked = true,
        }
        data.needsCardMigration = true
    else
        if type(data.onboarding) ~= "table" then
            data.onboarding = base.onboarding
        else
            data.onboarding.done = data.onboarding.done == true
            data.onboarding.legacyBypass = data.onboarding.legacyBypass == true
            data.onboarding.gardenUnlocked = data.onboarding.gardenUnlocked == true
            if type(data.onboarding.kanaPath) ~= "string" then
                data.onboarding.kanaPath = nil
            end
        end
    end

    if type(data.kana) ~= "table" then
        data.kana = base.kana
    else
        data.kana.target = Util.clamp(tonumber(data.kana.target) or data.settings.starTargetKana or 5, 3, 10)
        if type(data.kana.progress) ~= "table" then
            data.kana.progress = { hiragana = {}, katakana = {} }
        end
        for _, script in ipairs({ "hiragana", "katakana" }) do
            if type(data.kana.progress[script]) ~= "table" then
                data.kana.progress[script] = {}
            end
            for id, progress in pairs(data.kana.progress[script]) do
                if type(id) ~= "string" or type(progress) ~= "table" then
                    data.kana.progress[script][id] = nil
                else
                    normalizeProgress(progress, data.kana.target)
                end
            end
        end
    end

    if type(data.studyDays) ~= "table" then
        data.studyDays = {}
    end
    for key, value in pairs(data.studyDays) do
        if type(key) ~= "string" or not value then
            data.studyDays[key] = nil
        end
    end

    if type(data.progress) ~= "table" then
        data.progress = {}
    end
    for wordId, progress in pairs(data.progress) do
        if type(wordId) ~= "string" or type(progress) ~= "table" then
            data.progress[wordId] = nil
        else
            normalizeProgress(progress, data.settings.starTargetWord)
        end
    end

    if type(data.packs) ~= "table" then
        data.packs = {}
    end
    for packId, state in pairs(data.packs) do
        if type(packId) ~= "string" or type(state) ~= "table" then
            data.packs[packId] = nil
        else
            state.owned = state.owned == true
        end
    end

    if type(data.cards) ~= "table" then
        data.cards = {}
    end
    for serial, card in pairs(data.cards) do
        if type(serial) ~= "string" or type(card) ~= "table" or type(card.wordId) ~= "string" then
            data.cards[serial] = nil
        else
            card.packId = type(card.packId) == "string" and card.packId or "LEGACY"
            card.acquiredAt = tonumber(card.acquiredAt) or os.time()
            card.harvested = card.harvested == true
        end
    end

    if type(data.garden) ~= "table" then
        data.garden = {}
    end
    for index = #data.garden, 1, -1 do
        if type(data.garden[index]) ~= "string" then
            table.remove(data.garden, index)
        end
    end

    if type(data.farm) ~= "table" then
        data.farm = { slots = {}, canCapacity = 10, water = 10, plantingMode = "manual" }
    end
    if type(data.farm.slots) ~= "table" then
        data.farm.slots = {}
    end
    -- Sprinklers and per-slot irrigation were removed; water is limited to the
    -- can and the well refills it.
    data.farm.sprinklers = nil
    data.farm.canCapacity = Util.clamp(tonumber(data.farm.canCapacity) or 10, 10, 30)
    data.farm.water = Util.clamp(tonumber(data.farm.water) or data.farm.canCapacity, 0, data.farm.canCapacity)
    for index = 1, #data.farm.slots do
        local slot = data.farm.slots[index]
        if type(slot) == "table" then
            slot.irrigation = nil
        end
    end
    if data.farm.plantingMode ~= "auto" then
        data.farm.plantingMode = "manual"
    end

    if type(data.shop) ~= "table" then
        data.shop = { rotation = 0 }
    end
    data.shop.rotation = math.max(0, tonumber(data.shop.rotation) or 0)

    if type(data.lastStudyDate) ~= "string" then
        data.lastStudyDate = nil
    end

    return data
end

function Save.load()
    Save.lastLoadError = nil

    if not Save.exists() then
        return Save.new()
    end

    local contents = love.filesystem.read(Save.FILE)
    if not contents or contents == "" then
        Save.lastLoadError = "The save file was empty."
        return Save.new()
    end

    local ok, decoded = pcall(json.decode, contents)
    if not ok or type(decoded) ~= "table" then
        Save.lastLoadError = tostring(decoded)
        pcall(love.filesystem.write, "save_corrupt.json.bak", contents)
        return Save.new()
    end

    return Save.normalize(decoded)
end

function Save.write(save)
    save.updatedAt = os.time()
    local ok, encoded = pcall(json.encode, save)
    if not ok then
        return false, encoded
    end
    local written, message = love.filesystem.write(Save.FILE, encoded)
    return written, message
end

function Save.reset()
    pcall(love.filesystem.remove, Save.FILE)
    pcall(love.filesystem.remove, "save_corrupt.json.bak")
    return Save.new()
end

function Save.path()
    if love.filesystem.getSaveDirectory then
        return love.filesystem.getSaveDirectory() .. "/" .. Save.FILE
    end
    return Save.FILE
end

function Save.recordStudy(save, now)
    now = now or os.time()
    local today = Util.dateKey(now)

    if save.lastStudyDate ~= today then
        if save.lastStudyDate and save.lastStudyDate == previousDateKey(now) then
            save.streak = (save.streak or 0) + 1
        else
            save.streak = 1
        end
        save.lastStudyDate = today
        save.studyDays[today] = true
    elseif (save.streak or 0) < 1 then
        save.streak = 1
    end

    return today
end

function Save.dayCount(save)
    local count = Util.countKeys(save.studyDays or {})
    if count < 1 then
        return 1
    end
    return count
end

function Save.hasProgress(save)
    if (save.sunlight or 0) > 0 or (save.streak or 0) > 0 then
        return true
    end
    if next(save.cards or {}) ~= nil then
        return true
    end
    if save.onboarding and (save.onboarding.done or save.onboarding.gardenUnlocked) then
        return true
    end
    for _, progress in pairs(save.progress or {}) do
        if (progress.correct or 0) + (progress.wrong or 0) > 0 or (progress.stars or 0) > 0 then
            return true
        end
    end
    for _, script in pairs(save.kana and save.kana.progress or {}) do
        for _, progress in pairs(script) do
            if (progress.correct or 0) + (progress.wrong or 0) > 0 or (progress.stars or 0) > 0 then
                return true
            end
        end
    end
    return false
end

function Save.award(save, coins)
    save.sunlight = math.max(0, (save.sunlight or 0) + (coins or 0))
    return save.sunlight
end

function Save.consume(save, coins)
    save.sunlight = math.max(0, (save.sunlight or 0) - (coins or 0))
    return save.sunlight
end

return Save
