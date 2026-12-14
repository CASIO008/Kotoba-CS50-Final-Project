local PackData = require("src.data.packs")
local DeckData = require("src.data.decks")
local Dictionary = require("src.dictionary")
local SRS = require("src.srs")
local Util = require("src.util")

local Cards = {
    PACKS = PackData,
    DECKS = DeckData,
    SLOTS = 9,
    HARVEST_REWARD = 10,
    STARTER_DECK = "N5-01",
    WORDS_VERSION = 2,
}

local LEVEL_ORDER = { N5 = 1, N4 = 2, N3 = 3, N2 = 4, N1 = 5 }
local LEVEL_BY_NUMBER = { "N5", "N4", "N3", "N2", "N1" }

local packById = {}
local packOrder = {}
local packPosition = {}
local firstPackByLevel = {}
local wordOrder = {}
local nextWordOrder = 0
for index, pack in ipairs(PackData) do
    packById[pack.id] = pack
    packOrder[#packOrder + 1] = pack.id
    packPosition[pack.id] = index
    pack.total = #pack.wordIds
    firstPackByLevel[pack.jlpt] = firstPackByLevel[pack.jlpt] or pack.id
    for _, wordId in ipairs(pack.wordIds) do
        if not wordOrder[wordId] then
            nextWordOrder = nextWordOrder + 1
            wordOrder[wordId] = nextWordOrder
        end
    end
end

local deckById = {}
local deckOrder = {}
local wordDeck = {}
for _, deck in ipairs(DeckData) do
    deckById[deck.id] = deck
    deckOrder[#deckOrder + 1] = deck.id
    deck.total = #deck.wordIds
    for _, wordId in ipairs(deck.wordIds) do
        wordDeck[wordId] = deck.id
    end
end

local saveCaches = setmetatable({}, { __mode = "k" })

local function cacheFor(save)
    local cache = saveCaches[save]
    if not cache then
        cache = {
            version = 0,
            cardByWord = nil,
            slotBySerial = nil,
            ownedLists = {},
            deckEntryLists = {},
        }
        saveCaches[save] = cache
    end
    return cache
end

function Cards.invalidate(save)
    if not save then
        return
    end
    local cache = cacheFor(save)
    cache.version = (cache.version or 0) + 1
    cache.cardByWord = nil
    cache.slotBySerial = nil
    cache.ownedLists = {}
    cache.deckEntryLists = {}
end

function Cards.version(save)
    return cacheFor(save).version or 0
end

local function buildCache(save)
    local cache = cacheFor(save)
    if cache.cardByWord and cache.slotBySerial then
        return cache
    end
    cache.cardByWord = {}
    cache.slotBySerial = {}
    for serial, card in pairs(save.cards or {}) do
        if card and card.wordId then
            if not card.serial then
                card.serial = serial
            end
            cache.cardByWord[card.wordId] = card
        end
    end
    for index, slot in ipairs(save.farm and save.farm.slots or {}) do
        if slot and slot.serial then
            cache.slotBySerial[slot.serial] = index
        end
    end
    for index = 1, Cards.SLOTS do
        local serial = save.garden and save.garden[index]
        if serial then
            cache.slotBySerial[serial] = index
        end
    end
    cache.ownedLists = {}
    cache.deckEntryLists = {}
    return cache
end

function Cards.levelNumber(level)
    return LEVEL_ORDER[level] or 1
end

function Cards.levelName(number)
    return LEVEL_BY_NUMBER[number] or "N5"
end

function Cards.wordLevel(wordId)
    return wordDeck[wordId]
end

function Cards.pack(packId)
    return packById[packId]
end

function Cards.deck(deckId)
    return deckById[deckId]
end

function Cards.decks()
    return DeckData
end

function Cards.deckOrder()
    return deckOrder
end

function Cards.deckForWordId(wordId)
    return wordDeck[wordId]
end

function Cards.deckForCard(card)
    return card and wordDeck[card.wordId] or nil
end

function Cards.deckProgress(save, deckId)
    local deck = deckById[deckId]
    if not deck then
        return 0, 0
    end
    Cards.ensure(save)
    local cache = buildCache(save)
    local owned = 0
    for _, wordId in ipairs(deck.wordIds) do
        if cache.cardByWord[wordId] then
            owned = owned + 1
        end
    end
    return owned, #deck.wordIds
end

function Cards.deckEntries(save, deckId)
    Cards.ensure(save)
    local deck = deckById[deckId]
    if not deck then
        return {}
    end
    local cache = buildCache(save)
    local cached = cache.deckEntryLists[deckId]
    if cached then
        return cached
    end

    local entries = {}
    for _, wordId in ipairs(deck.wordIds) do
        local word = Dictionary.get(wordId)
        local card = cache.cardByWord[wordId]
        local progress = card and Cards.progressForCard(save, card) or nil
        local slot = card and cache.slotBySerial[card.serial] or nil
        entries[#entries + 1] = {
            word = word,
            card = card,
            progress = progress,
            owned = card ~= nil,
            slot = slot,
            mature = card and Cards.isMature(card, progress, save) or false,
        }
    end
    cache.deckEntryLists[deckId] = entries
    return entries
end

function Cards.deckMasteredCount(save, deckId)
    local count = 0
    local target = (save.settings and save.settings.starTargetWord) or 10
    for _, wordId in ipairs((deckById[deckId] or {}).wordIds or {}) do
        local progress = save.progress and save.progress[wordId]
        if progress and SRS.isLearned(progress, target) then
            count = count + 1
        end
    end
    return count
end

-- Statistics: learned words grouped by their JLPT collection level. Progress
-- is keyed by word id, so every word is counted at most once.
function Cards.learnedCountsByLevel(save)
    local target = (save.settings and save.settings.starTargetWord) or 10
    local counts = { N5 = 0, N4 = 0, N3 = 0, N2 = 0, N1 = 0 }
    local total = 0
    for wordId, progress in pairs(save.progress or {}) do
        if SRS.isLearned(progress, target) then
            local level = wordDeck[wordId]
            if level and counts[level] ~= nil then
                counts[level] = counts[level] + 1
                total = total + 1
            end
        end
    end
    return counts, total
end

function Cards.serialFor(packId, index)
    local pack = packById[packId]
    if not pack then
        return nil
    end
    return pack.serialPrefix .. "-" .. string.format("%03d", index)
end

function Cards.packCardSerials(packId)
    local pack = packById[packId]
    if not pack then
        return {}
    end
    local serials = {}
    for index = 1, #pack.wordIds do
        serials[index] = Cards.serialFor(packId, index)
    end
    return serials
end

local function addDeckCards(save, packId)
    local pack = packById[packId]
    if not pack then
        return {}
    end
    save.packs[packId] = save.packs[packId] or { owned = false }
    save.packs[packId].owned = true

    local granted = {}
    for index, wordId in ipairs(pack.wordIds) do
        local serial = Cards.serialFor(packId, index)
        if not save.cards[serial] then
            save.cards[serial] = {
                serial = serial,
                wordId = wordId,
                packId = packId,
                acquiredAt = os.time(),
                harvested = false,
            }
        end
        granted[#granted + 1] = save.cards[serial]
    end
    return granted
end

local function pruneMissingWords(save)
    local removed = false
    for serial, card in pairs(save.cards or {}) do
        if not card or not card.wordId or not Dictionary.get(card.wordId) then
            save.cards[serial] = nil
            removed = true
            for _, slot in ipairs(save.farm and save.farm.slots or {}) do
                if slot.serial == serial then
                    slot.serial = nil
                end
            end
            for index = 1, #(save.garden or {}) do
                if save.garden[index] == serial then
                    save.garden[index] = nil
                end
            end
        end
    end
    for wordId in pairs(save.progress or {}) do
        if not Dictionary.get(wordId) then
            save.progress[wordId] = nil
            removed = true
        end
    end
    return removed
end

-- When the vocabulary is rebuilt, keep the decks a player already owns full.
-- Progress for words that still exist is preserved; words that left the
-- collection are pruned first, then the new deck members are granted.
local function regrantOwnedPacks(save)
    local cardByWord = {}
    for _, card in pairs(save.cards or {}) do
        if card and card.wordId then
            cardByWord[card.wordId] = card
        end
    end
    for _, pack in ipairs(PackData) do
        if save.packs[pack.id] and save.packs[pack.id].owned then
            for index, wordId in ipairs(pack.wordIds) do
                if not cardByWord[wordId] then
                    local serial = Cards.serialFor(pack.id, index)
                    if save.cards[serial] then
                        local suffix = 1
                        repeat
                            serial = Cards.serialFor(pack.id, index) .. "-migrated-" .. tostring(suffix)
                            suffix = suffix + 1
                        until not save.cards[serial]
                    end
                    local card = {
                        serial = serial,
                        wordId = wordId,
                        packId = pack.id,
                        acquiredAt = os.time(),
                        harvested = false,
                    }
                    save.cards[serial] = card
                    cardByWord[wordId] = card
                end
            end
        end
    end
end

function Cards.ensure(save)
    save.packs = save.packs or {}
    save.cards = save.cards or {}
    save.garden = save.garden or {}
    save.progress = save.progress or {}

    for _, pack in ipairs(PackData) do
        if not save.packs[pack.id] then
            save.packs[pack.id] = { owned = false }
        end
    end

    if save.needsCardMigration then
        save.needsCardMigration = false
        Cards.migrateLegacy(save)
    end

    if save.needsDeckMigration then
        save.needsDeckMigration = false
        Cards.migrateV5(save)
    end

    if save.wordsVersion ~= Cards.WORDS_VERSION then
        pruneMissingWords(save)
        regrantOwnedPacks(save)
        save.wordsVersion = Cards.WORDS_VERSION
    end

    Cards.validateGarden(save)
    buildCache(save)
    return save
end

function Cards.migrateLegacy(save)
    local oldGarden = {}
    for _, value in ipairs(save.garden or {}) do
        if Dictionary.get(value) then
            oldGarden[#oldGarden + 1] = value
        end
    end

    for _, deckId in ipairs({ "N5-01", "N5-02", "N5-03" }) do
        addDeckCards(save, deckId)
    end
    local serialByWord = {}
    for serial, card in pairs(save.cards) do
        serialByWord[card.wordId] = serial
    end

    save.garden = {}
    for _, wordId in ipairs(oldGarden) do
        local serial = serialByWord[wordId]
        if serial and #save.garden < Cards.SLOTS then
            save.garden[#save.garden + 1] = serial
        end
    end

    Cards.autoPlant(save)
    Cards.invalidate(save)
    save.needsCardMigration = false
end

function Cards.migrateV5(save)
    local oldToNew = {
        P01 = "N5-01",
        P02 = "N5-02",
        P03 = "N5-03",
    }
    local newCards = {}
    local serialMap = {}
    local legacyOwned = {}
    for oldId, newId in pairs(oldToNew) do
        legacyOwned[oldId] = save.packs and save.packs[oldId] and save.packs[oldId].owned == true
        if legacyOwned[oldId] then
            save.packs[newId] = save.packs[newId] or { owned = false }
            save.packs[newId].owned = true
        end
    end

    local function findSerialForWord(packId, wordId)
        local pack = packById[packId]
        if not pack then
            return nil
        end
        for index, id in ipairs(pack.wordIds) do
            if id == wordId then
                return Cards.serialFor(packId, index)
            end
        end
        return nil
    end

    for serial, card in pairs(save.cards or {}) do
        if card and card.wordId then
            local targetId = oldToNew[card.packId]
            if not targetId then
                local level = wordDeck[card.wordId]
                targetId = level and firstPackByLevel[level] or nil
            end
            local targetSerial = targetId and findSerialForWord(targetId, card.wordId) or nil
            if targetSerial then
                card.serial = targetSerial
                card.packId = targetId
                newCards[targetSerial] = card
                serialMap[serial] = targetSerial
                save.packs[targetId] = save.packs[targetId] or { owned = false }
                save.packs[targetId].owned = true
            end
        end
    end

    save.cards = newCards
    save.packs.P01 = nil
    save.packs.P02 = nil
    save.packs.P03 = nil

    for _, slot in ipairs(save.farm and save.farm.slots or {}) do
        if slot and slot.serial then
            slot.serial = serialMap[slot.serial]
        end
    end
    for index = 1, #(save.garden or {}) do
        local serial = save.garden[index]
        if serial then
            save.garden[index] = serialMap[serial]
        end
    end

    for _, packId in ipairs({ "N5-01", "N5-02", "N5-03" }) do
        if save.packs[packId] and save.packs[packId].owned then
            addDeckCards(save, packId)
        end
    end

    Cards.validateGarden(save)
    Cards.invalidate(save)
end

function Cards.grantPack(save, packId)
    Cards.ensure(save)
    local granted = addDeckCards(save, packId)
    Cards.invalidate(save)
    return granted
end

function Cards.buyPack(save, packId)
    Cards.ensure(save)
    local pack = packById[packId]
    if not pack then
        return nil, "Unknown pack."
    end
    if save.packs[packId] and save.packs[packId].owned then
        return nil, "You already own this pack."
    end
    local price = pack.price or 0
    if (save.sunlight or 0) < price then
        return nil, "Not enough sunlight."
    end

    if price > 0 then
        save.sunlight = save.sunlight - price
    end
    local granted = Cards.grantPack(save, packId)
    Cards.advanceShop(save)
    return granted, nil
end

function Cards.isOwned(save, packId)
    return save.packs and save.packs[packId] and save.packs[packId].owned == true
end

-- The merchant follows the level the player is actually studying:
-- the lowest JLPT band with an owned word that is not learned yet. If every
-- owned word is learned, the next band with an unowned deck becomes current.
function Cards.learningBand(save)
    Cards.ensure(save)
    local target = (save.settings and save.settings.starTargetWord)
        or SRS.DEFAULT_WORD_TARGET
    local lowest = nil
    for _, card in pairs(save.cards or {}) do
        local progress = save.progress and save.progress[card.wordId]
        if not (progress and SRS.isLearned(progress, target)) then
            local level = Cards.wordLevel(card.wordId)
            local number = Cards.levelNumber(level)
            if not lowest or number < lowest then
                lowest = number
            end
        end
    end
    if lowest then
        return Cards.levelName(lowest)
    end
    for _, pack in ipairs(PackData) do
        if not Cards.isOwned(save, pack.id) then
            return pack.jlpt
        end
    end
    return "N1"
end

function Cards.packLevel(packId)
    local pack = packById[packId]
    return pack and pack.jlpt or "N5"
end

-- Three stable offers for the merchant. Owned decks never enter this list.
-- The first two slots prefer the current level and the third prefers the next
-- level, so an N5 learner sees N5 and N4 decks, never N1.
function Cards.shopOffers(save, count)
    Cards.ensure(save)
    count = count or 3
    local band = Cards.learningBand(save)
    local bandNumber = Cards.levelNumber(band)
    local current = {}
    local upcoming = {}
    for _, pack in ipairs(PackData) do
        if not Cards.isOwned(save, pack.id) then
            local level = Cards.levelNumber(pack.jlpt)
            if level == bandNumber then
                current[#current + 1] = pack
            elseif level == bandNumber + 1 then
                upcoming[#upcoming + 1] = pack
            end
        end
    end

    local rotation = (save.shop and save.shop.rotation or 0)
    local function rotate(list, offset)
        local result = {}
        for index = 1, #list do
            result[index] = list[((offset + index - 2) % #list) + 1]
        end
        return result
    end
    local currentOrder = rotate(current, rotation + 1)
    local upcomingOrder = rotate(upcoming, rotation + 1)

    local offers = {}
    local seen = {}
    local function push(pack)
        if pack and not seen[pack.id] and #offers < count then
            seen[pack.id] = true
            offers[#offers + 1] = pack
        end
    end

    push(currentOrder[1])
    push(currentOrder[2])
    push(upcomingOrder[1])
    for index = 1, math.max(#currentOrder, #upcomingOrder) do
        push(currentOrder[index])
        push(upcomingOrder[index])
    end
    return offers, band
end

function Cards.advanceShop(save)
    save.shop = save.shop or { rotation = 0 }
    save.shop.rotation = (save.shop.rotation or 0) + 1
end

function Cards.ownedList(save, filter)
    Cards.ensure(save)
    local cache = buildCache(save)
    local key = filter or "all"
    if cache.ownedLists[key] then
        return cache.ownedLists[key]
    end

    local list = {}
    for serial, card in pairs(save.cards or {}) do
        if card and card.wordId then
            local plantedSlot = cache.slotBySerial[serial]
            local progress = Cards.progressForCard(save, card)
            local mature = Cards.isMature(card, progress, save)
            local include = true
            if filter == "planted" then
                include = plantedSlot ~= nil
            elseif filter == "unplanted" then
                include = plantedSlot == nil and not card.harvested
            elseif filter == "mature" then
                include = mature
            elseif filter == "harvested" then
                include = card.harvested == true
            end
            if include then
                list[#list + 1] = {
                    card = card,
                    slot = plantedSlot,
                    progress = progress,
                    mature = mature,
                }
            end
        end
    end
    table.sort(list, function(a, b)
        local oa = wordOrder[a.card.wordId] or math.huge
        local ob = wordOrder[b.card.wordId] or math.huge
        if oa ~= ob then
            return oa < ob
        end
        return tostring(a.card.serial) < tostring(b.card.serial)
    end)
    cache.ownedLists[key] = list
    return list
end

function Cards.slotForSerial(save, serial)
    if not save or not serial then
        return nil
    end
    local cache = buildCache(save)
    return cache.slotBySerial[serial]
end

function Cards.cardAtSlot(save, slot)
    if save.farm and save.farm.slots and save.farm.slots[slot] then
        local farmSlot = save.farm.slots[slot]
        return farmSlot.serial and save.cards[farmSlot.serial] or nil
    end
    local serial = save.garden and save.garden[slot]
    if not serial then
        return nil
    end
    return save.cards[serial]
end

function Cards.wordForCard(card)
    return card and Dictionary.get(card.wordId) or nil
end

function Cards.cardForWord(save, wordId)
    if not save or not wordId then
        return nil
    end
    local cache = buildCache(save)
    return cache.cardByWord[wordId]
end

function Cards.ensureProgress(save, wordId)
    local target = (save.settings and save.settings.starTargetWord) or SRS.DEFAULT_WORD_TARGET
    if not save.progress[wordId] then
        save.progress[wordId] = SRS.newProgress(0, target)
    end
    save.progress[wordId].target = target
    return save.progress[wordId]
end

function Cards.progressForCard(save, card)
    if not card then
        return nil
    end
    return Cards.ensureProgress(save, card.wordId)
end

function Cards.starsForCard(save, card)
    local progress = Cards.progressForCard(save, card)
    return progress and (progress.stars or 0) or 0
end

function Cards.stageForCard(save, card)
    local progress = Cards.progressForCard(save, card)
    return SRS.stageFor(progress, (save.settings and save.settings.starTargetWord) or 10)
end

function Cards.isMature(card, progress, save)
    local target = (save.settings and save.settings.starTargetWord) or 10
    return progress and SRS.isLearned(progress, target) or false
end

function Cards.freeSlot(save)
    for index = 1, Cards.SLOTS do
        if not save.garden[index] then
            return index
        end
    end
    return nil
end

function Cards.plantedCount(save)
    local count = 0
    for index = 1, Cards.SLOTS do
        if Cards.cardAtSlot(save, index) then
            count = count + 1
        end
    end
    return count
end

function Cards.plant(save, serial, slot)
    Cards.ensure(save)
    local card = save.cards[serial]
    if not card then
        return nil, "Card not found."
    end
    if card.harvested then
        return nil, "This tree was already harvested."
    end
    if Cards.slotForSerial(save, serial) then
        return nil, "This card is already planted."
    end

    slot = slot or Cards.freeSlot(save)
    if not slot then
        return nil, "No free plot. Harvest a mature tree first."
    end
    if slot < 1 or slot > Cards.SLOTS then
        return nil, "Invalid plot."
    end
    if save.garden[slot] then
        return nil, "That plot is occupied."
    end

    save.garden[slot] = serial
    Cards.invalidate(save)
    return slot, nil
end

function Cards.autoPlant(save, cardList)
    Cards.ensure(save)
    local planted = 0
    if cardList then
        for _, card in ipairs(cardList) do
            if card and not card.harvested and not Cards.slotForSerial(save, card.serial) then
                local slot = Cards.plant(save, card.serial)
                if slot then
                    planted = planted + 1
                end
            end
        end
    else
        for _, entry in ipairs(Cards.ownedList(save, "unplanted")) do
            local slot = Cards.plant(save, entry.card.serial)
            if slot then
                planted = planted + 1
            end
            if not Cards.freeSlot(save) then
                break
            end
        end
    end
    return planted
end

function Cards.unplant(save, slot)
    if save.garden and save.garden[slot] then
        local serial = save.garden[slot]
        save.garden[slot] = nil
        Cards.invalidate(save)
        return serial
    end
    return nil
end

function Cards.harvest(save, slot)
    local card = Cards.cardAtSlot(save, slot)
    if not card then
        return nil, "There is no card in this plot."
    end
    local progress = Cards.progressForCard(save, card)
    if not Cards.isMature(card, progress, save) then
        return nil, "This tree is not mature yet."
    end

    card.harvested = true
    save.garden[slot] = nil
    save.sunlight = (save.sunlight or 0) + Cards.HARVEST_REWARD
    Cards.invalidate(save)
    return card, nil
end

function Cards.matureCount(save)
    local count = 0
    for _, entry in ipairs(Cards.ownedList(save, "mature")) do
        if not entry.card.harvested then
            count = count + 1
        end
    end
    return count
end

function Cards.ownedCount(save)
    local count = 0
    for _ in pairs(save.cards or {}) do
        count = count + 1
    end
    return count
end

function Cards.totalCards()
    local count = 0
    for _, pack in ipairs(PackData) do
        count = count + #pack.wordIds
    end
    return count
end

function Cards.packOwnedCount(save)
    local count = 0
    for _, pack in ipairs(PackData) do
        if Cards.isOwned(save, pack.id) then
            count = count + 1
        end
    end
    return count
end

function Cards.dueEntries(save, now)
    Cards.ensure(save)
    now = now or os.time()
    local due = {}
    for _, entry in ipairs(Cards.ownedList(save)) do
        if not entry.card.harvested and SRS.isDue(entry.progress, now) then
            due[#due + 1] = entry
        end
    end
    return due
end

function Cards.ownedWords(save)
    local seen = {}
    local words = {}
    for _, entry in ipairs(Cards.ownedList(save)) do
        local word = Cards.wordForCard(entry.card)
        if word and not seen[word.id] then
            seen[word.id] = true
            words[#words + 1] = word
        end
    end
    return words
end

function Cards.validateGarden(save)
    if type(save.garden) ~= "table" then
        save.garden = {}
    end
    local used = {}
    for index = 1, Cards.SLOTS do
        local serial = save.garden[index]
        local card = serial and save.cards[serial]
        if not card or card.harvested or used[serial] then
            save.garden[index] = nil
        else
            used[serial] = true
        end
    end
    for index = #save.garden, Cards.SLOTS + 1, -1 do
        save.garden[index] = nil
    end
end

function Cards.packProgress(save, packId)
    local pack = packById[packId]
    if not pack then
        return 0, 0
    end
    local owned = 0
    for index = 1, #pack.wordIds do
        if save.cards[Cards.serialFor(packId, index)] then
            owned = owned + 1
        end
    end
    return owned, #pack.wordIds
end

function Cards.serialLabel(card)
    return card and card.serial or "—"
end

return Cards
