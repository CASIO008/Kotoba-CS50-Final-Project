local Cards = require("src.cards")
local Farm = require("src.farm")
local SRS = require("src.srs")

local STARTER_PACK = "N5-01"

local save = {
    sunlight = 500,
    level = 1,
    xp = 0,
    packs = {},
    cards = {},
    garden = {},
    progress = {},
    farm = { slots = {}, canCapacity = 10, plantingMode = "manual" },
    settings = { starTargetWord = 10 },
    onboarding = { done = true, gardenUnlocked = true },
}

Cards.ensure(save)
Farm.ensure(save)
assert(#save.farm.slots == 36, "farm creates 36 slots")
assert(save.farm.slots[1].unlocked, "slot 1 starts unlocked")
assert(save.farm.slots[Farm.STARTING_SLOTS].unlocked, "the seventh slot starts unlocked")
assert(not save.farm.slots[Farm.STARTING_SLOTS + 1].unlocked, "slot 8 starts locked")
assert(Farm.unlockedCount(save) == Farm.STARTING_SLOTS, "seven slots start unlocked")
assert(save.farm.plantingMode == "manual", "manual planting is the default")
assert(save.farm.water == save.farm.canCapacity, "a new can is full")

local starterPack = Cards.pack(STARTER_PACK)
assert(starterPack, "the starter deck exists")
local granted = Cards.grantPack(save, STARTER_PACK)
assert(#granted == #starterPack.wordIds, "the starter deck fills the collection")
local serial = Cards.serialFor(STARTER_PACK, 1)
local slot, errorMessage = Farm.plantSlot(save, 1, serial)
assert(slot == 1, "card is planted in slot 1")
assert(not errorMessage, "planting has no error")
assert(Farm.plantedCount(save) == 1, "one slot is planted")
assert(Farm.unplantedCards(save)[1], "remaining cards are unplanted")

local progress = Farm.progressForSlot(save, 1)
for _ = 1, 10 do
    SRS.grade(progress, true, os.time(), 10)
end
assert(Farm.isMature(save, 1), "ten stars mature the tree")
assert(#save.farm.slots[1].serial > 0, "mature tree still occupies the slot")

local beforeSunlight = save.sunlight
local card, harvestError = Farm.harvestSlot(save, 1)
assert(card and not harvestError, "harvest succeeds")
assert(save.sunlight == beforeSunlight + Farm.HARVEST_SUNLIGHT, "harvest awards sunlight")
assert(save.farm.slots[1].serial == nil, "harvest empties the slot")
assert(card.harvested, "card is marked harvested")

local firstPrice = Farm.slotPrice(save)
assert(firstPrice == 30 + 15 * Farm.unlockedCount(save) + 20 * (Farm.levelForXp(save.xp) - 1), "slot price formula")
local nextSlot = Farm.STARTING_SLOTS + 1
local bought = Farm.buySlot(save, nextSlot)
assert(bought, "the first locked slot can be bought")
assert(save.farm.slots[nextSlot].unlocked, "the purchased slot is unlocked")
assert(Farm.slotPrice(save) > firstPrice, "slot price increases with slots")

-- Limited water: the can only holds the current capacity, and the well is the
-- only place that fills it back up.
local canUpgrade = Farm.nextCanUpgrade(save)
save.farm.water = 3
local can, canError = Farm.buyCanUpgrade(save)
assert(can and not canError, "can upgrades")
assert(save.farm.canCapacity == canUpgrade.capacity, "can capacity increases")
assert(save.farm.water == 3, "a can upgrade keeps the remaining water")
assert(Farm.waterLevel(save) == 3, "waterLevel keeps the remaining water")

Farm.useWater(save, 1)
assert(Farm.waterLevel(save) == 2, "questions consume water")
Farm.refillCan(save)
assert(Farm.waterLevel(save) == save.farm.canCapacity, "the well refills the can")
Farm.useWater(save, 999)
assert(Farm.waterLevel(save) == 0, "water never drops below zero")
Farm.refillCan(save)
assert(Farm.waterLevel(save) == save.farm.canCapacity, "the well can refill an empty can")

save.farm.plantingMode = "auto"
local autoCard = Farm.autoPlantSlot(save, 1)
assert(autoCard, "auto-plant finds a card")
assert(save.farm.slots[1].serial == autoCard.serial, "auto-plant fills the slot")

local function freshFarmSave(sunlight)
    local fresh = {
        sunlight = sunlight or 1000,
        level = 1,
        xp = 0,
        packs = {},
        cards = {},
        garden = {},
        progress = {},
        farm = { slots = {}, canCapacity = 10, plantingMode = "manual" },
        settings = { starTargetWord = 10 },
        onboarding = { done = true, gardenUnlocked = true },
    }
    Cards.ensure(fresh)
    Farm.ensure(fresh)
    return fresh
end

-- The well review sees every growing word, regardless of its 2x2 plot group.
local poolSave = freshFarmSave(1000)
Cards.grantPack(poolSave, STARTER_PACK)
Farm.plantSlot(poolSave, 1, Cards.serialFor(STARTER_PACK, 1))
Farm.plantSlot(poolSave, 2, Cards.serialFor(STARTER_PACK, 2))
poolSave.farm.slots[10].unlocked = true
Farm.plantSlot(poolSave, 10, Cards.serialFor(STARTER_PACK, 3))
local pool = Farm.sessionPool(poolSave)
assert(#pool == 3, "the well pool contains every growing word")
assert(pool[1].slotIndex == 1 and pool[2].slotIndex == 2,
    "the well pool is not limited to a canteiro")
assert(pool[1].irrigated == nil, "irrigated water flags are gone")

-- Old saves that still contain sprinklers or per-slot irrigation are cleaned
-- on load so water only comes from the can.
local legacySave = freshFarmSave(1000)
legacySave.farm.sprinklers = { [1] = true }
legacySave.farm.slots[1].irrigation = true
Farm.ensure(legacySave)
assert(legacySave.farm.sprinklers == nil, "legacy sprinkler data is removed")
assert(legacySave.farm.slots[1].irrigation == nil, "legacy irrigation is removed")

return true
