local Cards = require("src.cards")
local Dictionary = require("src.dictionary")
local SRS = require("src.srs")
local Util = require("src.util")

local Farm = {}

Farm.GRID_COLS = 6
Farm.GRID_ROWS = 6
Farm.SLOT_COUNT = 36
Farm.STARTING_SLOTS = 7
Farm.CANTEIRO_COLS = 3
Farm.CANTEIRO_ROWS = 3
Farm.CANTEIRO_COUNT = 9
Farm.DRY_SECONDS = 4 * 60 * 60
Farm.HARVEST_SUNLIGHT = 10
Farm.HARVEST_XP = 5
Farm.MAX_CAN = 30

local CAN_UPGRADES = {
    { capacity = 15, cost = 80 },
    { capacity = 20, cost = 160 },
    { capacity = 25, cost = 320 },
    { capacity = 30, cost = 640 },
}

local unplantedCache = setmetatable({}, { __mode = "k" })
local unplantedEntryCache = setmetatable({}, { __mode = "k" })

function Farm.canteiroOf(row, col)
    local canteiroRow = math.floor((row - 1) / 2)
    local canteiroCol = math.floor((col - 1) / 2)
    return canteiroRow * Farm.CANTEIRO_COLS + canteiroCol + 1
end

local function newSlot(index)
    local col = ((index - 1) % Farm.GRID_COLS) + 1
    local row = math.floor((index - 1) / Farm.GRID_COLS) + 1
    return {
        id = index,
        row = row,
        col = col,
        canteiro = Farm.canteiroOf(row, col),
        unlocked = index <= Farm.STARTING_SLOTS,
        serial = nil,
    }
end

function Farm.ensure(save)
    save.farm = save.farm or {}
    save.farm.slots = save.farm.slots or {}
    save.farm.canCapacity = Util.clamp(tonumber(save.farm.canCapacity) or 10, 10, Farm.MAX_CAN)
    save.farm.water = Farm.waterLevel(save)
    if save.farm.plantingMode ~= "auto" then
        save.farm.plantingMode = "manual"
    end
    save.level = math.max(1, tonumber(save.level) or Farm.levelForXp(tonumber(save.xp) or 0))
    save.xp = math.max(0, tonumber(save.xp) or 0)

    -- Automatic sprinklers were removed from the game. Drop any installation
    -- left in old saves so canteiros stop being watered for free.
    save.farm.sprinklers = nil

    if #save.farm.slots < Farm.SLOT_COUNT then
        for index = #save.farm.slots + 1, Farm.SLOT_COUNT do
            save.farm.slots[index] = newSlot(index)
        end
    end
    for index = 1, Farm.SLOT_COUNT do
        local slot = save.farm.slots[index]
        if type(slot) ~= "table" then
            slot = newSlot(index)
            save.farm.slots[index] = slot
        end
        slot.id = index
        slot.row = math.floor((index - 1) / Farm.GRID_COLS) + 1
        slot.col = ((index - 1) % Farm.GRID_COLS) + 1
        slot.canteiro = Farm.canteiroOf(slot.row, slot.col)
        slot.unlocked = slot.unlocked == true
        -- Per-slot irrigation was removed. Water now comes only from the can,
        -- and the well is the only place that refills it.
        slot.irrigation = nil
        slot.serial = type(slot.serial) == "string" and slot.serial or nil
    end

    -- New gardens start with seven plantable slots. Existing saves receive
    -- the same opening space when they load, while slots 8-36 stay purchasable.
    for index = 1, Farm.STARTING_SLOTS do
        save.farm.slots[index].unlocked = true
    end

    -- Migrate the flat v2 garden into the 6x6 farm.
    if type(save.garden) == "table" and #save.garden > 0 then
        local used = {}
        for index = 1, Farm.SLOT_COUNT do
            if save.farm.slots[index].serial then
                used[save.farm.slots[index].serial] = true
            end
        end
        for _, serial in ipairs(save.garden) do
            if save.cards[serial] and not used[serial] then
                local target
                for index = 1, Farm.SLOT_COUNT do
                    local slot = save.farm.slots[index]
                    if not slot.serial and slot.unlocked then
                        target = slot
                        break
                    end
                end
                if not target then
                    for index = 1, Farm.SLOT_COUNT do
                        local slot = save.farm.slots[index]
                        if not slot.serial then
                            slot.unlocked = true
                            target = slot
                            break
                        end
                    end
                end
                if target then
                    target.serial = serial
                    used[serial] = true
                    Cards.ensureProgress(save, save.cards[serial].wordId)
                end
            end
        end
        save.garden = {}
    end

    -- Remove invalid planted cards.
    for index = 1, Farm.SLOT_COUNT do
        local slot = save.farm.slots[index]
        if slot.serial and (not save.cards[slot.serial] or save.cards[slot.serial].harvested) then
            slot.serial = nil
        end
        if slot.serial then
            Cards.ensureProgress(save, save.cards[slot.serial].wordId)
        end
    end

    if save.farm.plantingMode == "auto" then
        Farm.autoPlantAll(save)
    end

    save.level = Farm.levelForXp(save.xp)
    return save.farm
end

function Farm.levelForXp(xp)
    return 1 + math.floor(math.max(0, xp or 0) / 100)
end

function Farm.addXp(save, amount)
    save.xp = math.max(0, (save.xp or 0) + (amount or 0))
    save.level = Farm.levelForXp(save.xp)
    return save.level
end

function Farm.slot(save, index)
    return save.farm and save.farm.slots and save.farm.slots[index]
end

function Farm.slots(save)
    return save.farm and save.farm.slots or {}
end

function Farm.slotForSerial(save, serial)
    for index = 1, Farm.SLOT_COUNT do
        local slot = Farm.slot(save, index)
        if slot and slot.serial == serial then
            return slot
        end
    end
    return nil
end

function Farm.cardForSlot(save, index)
    local slot = Farm.slot(save, index)
    return slot and slot.serial and save.cards[slot.serial] or nil
end

function Farm.wordForSlot(save, index)
    return Cards.wordForCard(Farm.cardForSlot(save, index))
end

function Farm.progressForSlot(save, index)
    local card = Farm.cardForSlot(save, index)
    if not card then
        return nil
    end
    return Cards.ensureProgress(save, card.wordId)
end

function Farm.starsForSlot(save, index)
    local progress = Farm.progressForSlot(save, index)
    return progress and (progress.stars or 0) or 0
end

function Farm.stageForSlot(save, index)
    local progress = Farm.progressForSlot(save, index)
    return SRS.stageFor(progress, (save.settings and save.settings.starTargetWord) or 10)
end

function Farm.isMature(save, index)
    local progress = Farm.progressForSlot(save, index)
    return progress and SRS.isLearned(progress, (save.settings and save.settings.starTargetWord) or 10) or false
end

function Farm.isDry(save, index, now)
    local progress = Farm.progressForSlot(save, index)
    if not progress or progress.learned then
        return false
    end
    now = now or os.time()
    return (progress.lastWatered or 0) == 0 or now - progress.lastWatered > Farm.DRY_SECONDS
end

function Farm.unlockedCount(save)
    local count = 0
    for index = 1, Farm.SLOT_COUNT do
        local slot = Farm.slot(save, index)
        if slot and slot.unlocked then
            count = count + 1
        end
    end
    return count
end

function Farm.plantedCount(save)
    local count = 0
    for index = 1, Farm.SLOT_COUNT do
        local slot = Farm.slot(save, index)
        if slot and slot.serial then
            count = count + 1
        end
    end
    return count
end

function Farm.matureCount(save)
    local count = 0
    for index = 1, Farm.SLOT_COUNT do
        if Farm.isMature(save, index) then
            count = count + 1
        end
    end
    return count
end

function Farm.freeSlot(save)
    for index = 1, Farm.SLOT_COUNT do
        local slot = Farm.slot(save, index)
        if slot and slot.unlocked and not slot.serial then
            return index
        end
    end
    return nil
end

function Farm.unplantedCards(save)
    local version = Cards.version(save)
    local cached = unplantedCache[save]
    if cached and cached.version == version then
        return cached.list
    end
    local list = {}
    for _, entry in ipairs(Cards.ownedList(save, "all")) do
        if not entry.slot and not entry.card.harvested then
            list[#list + 1] = entry.card
        end
    end
    unplantedCache[save] = { version = version, list = list }
    return list
end

function Farm.unplantedEntries(save)
    local version = Cards.version(save)
    local cached = unplantedEntryCache[save]
    if cached and cached.version == version then
        return cached.list
    end
    local list = {}
    for _, card in ipairs(Farm.unplantedCards(save)) do
        local word = Cards.wordForCard(card)
        if word then
            list[#list + 1] = { card = card, word = word }
        end
    end
    unplantedEntryCache[save] = { version = version, list = list }
    return list
end

function Farm.plantSlot(save, index, serial)
    local slot = Farm.slot(save, index)
    if not slot or not slot.unlocked then
        return nil, "This slot is still locked."
    end
    if slot.serial then
        return nil, "This slot already has a card."
    end
    local card = save.cards[serial]
    if not card then
        return nil, "Card not found."
    end
    if card.harvested then
        return nil, "This card was already harvested."
    end
    if Farm.slotForSerial(save, serial) then
        return nil, "This card is already planted."
    end

    slot.serial = serial
    Cards.ensureProgress(save, card.wordId)
    Cards.invalidate(save)
    return index, nil
end

function Farm.autoPlantSlot(save, index)
    local list = Farm.unplantedCards(save)
    if #list == 0 then
        return nil
    end
    local slot, errorMessage = Farm.plantSlot(save, index, list[1].serial)
    if not slot then
        return nil, errorMessage
    end
    return list[1]
end

function Farm.autoPlantAll(save)
    local planted = 0
    while true do
        local index = Farm.freeSlot(save)
        if not index then
            break
        end
        local card = Farm.autoPlantSlot(save, index)
        if not card then
            break
        end
        planted = planted + 1
    end
    return planted
end

function Farm.harvestSlot(save, index)
    local card = Farm.cardForSlot(save, index)
    if not card then
        return nil, "There is no card here."
    end
    local progress = Cards.ensureProgress(save, card.wordId)
    if not SRS.isLearned(progress, (save.settings and save.settings.starTargetWord) or 10) then
        return nil, "This tree is not mature yet."
    end

    card.harvested = true
    local slot = Farm.slot(save, index)
    slot.serial = nil
    Cards.invalidate(save)
    save.sunlight = (save.sunlight or 0) + Farm.HARVEST_SUNLIGHT
    Farm.addXp(save, Farm.HARVEST_XP)

    local nextCard
    if save.farm.plantingMode == "auto" then
        nextCard = Farm.autoPlantSlot(save, index)
    end

    return card, nil, nextCard
end

function Farm.slotPrice(save)
    local unlocked = Farm.unlockedCount(save)
    local level = Farm.levelForXp(save.xp or 0)
    return 30 + 15 * unlocked + 20 * (level - 1)
end

function Farm.buySlot(save, index)
    local slot = Farm.slot(save, index)
    if not slot then
        return nil, "Invalid slot."
    end
    if slot.unlocked then
        return nil, "This slot is already unlocked."
    end
    local price = Farm.slotPrice(save)
    if (save.sunlight or 0) < price then
        return nil, "Not enough sunlight."
    end
    save.sunlight = save.sunlight - price
    slot.unlocked = true
    Farm.addXp(save, 5)
    return true, nil
end

function Farm.nextLockedSlot(save)
    for index = 1, Farm.SLOT_COUNT do
        local slot = Farm.slot(save, index)
        if slot and not slot.unlocked then
            return index
        end
    end
    return nil
end

function Farm.waterLevel(save)
    local capacity = Util.clamp(tonumber(save.farm and save.farm.canCapacity) or 10, 10, Farm.MAX_CAN)
    return Util.clamp(tonumber(save.farm and save.farm.water) or capacity, 0, capacity)
end

function Farm.refillCan(save)
    local capacity = Util.clamp(tonumber(save.farm and save.farm.canCapacity) or 10, 10, Farm.MAX_CAN)
    save.farm.water = capacity
    return capacity
end

function Farm.useWater(save, amount)
    local water = math.max(0, Farm.waterLevel(save) - (amount or 1))
    save.farm.water = water
    return water
end

function Farm.nextCanUpgrade(save)
    local capacity = save.farm.canCapacity or 10
    for _, upgrade in ipairs(CAN_UPGRADES) do
        if upgrade.capacity > capacity then
            return upgrade
        end
    end
    return nil
end

function Farm.buyCanUpgrade(save)
    local upgrade = Farm.nextCanUpgrade(save)
    if not upgrade then
        return nil, "The watering can is fully upgraded."
    end
    if (save.sunlight or 0) < upgrade.cost then
        return nil, "Not enough sunlight."
    end
    save.sunlight = save.sunlight - upgrade.cost
    save.farm.canCapacity = upgrade.capacity
    save.farm.water = math.min(Farm.waterLevel(save), upgrade.capacity)
    return upgrade, nil
end

function Farm.sessionPool(save)
    local pool = {}
    local target = (save.settings and save.settings.starTargetWord) or 10
    for index = 1, Farm.SLOT_COUNT do
        local slot = Farm.slot(save, index)
        if slot and slot.unlocked and slot.serial then
            local card = save.cards[slot.serial]
            local word = Cards.wordForCard(card)
            local progress = Cards.ensureProgress(save, card.wordId)
            if word and not SRS.isLearned(progress, target) then
                pool[#pool + 1] = {
                    slotIndex = index,
                    slot = slot,
                    card = card,
                    word = word,
                    wordId = word.id,
                    progress = progress,
                }
            end
        end
    end
    return pool
end

function Farm.setPlantingMode(save, mode)
    save.farm.plantingMode = mode == "auto" and "auto" or "manual"
end

function Farm.totalStars(save)
    local total = 0
    for _, progress in pairs(save.progress or {}) do
        total = total + (progress.stars or 0)
    end
    return total
end

return Farm
