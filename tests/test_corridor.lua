local Corridor = require("src.review_corridor")
local SRS = require("src.srs")

local function item(slotIndex, stars, priority, lastWatered)
    return {
        slotIndex = slotIndex,
        wordId = "word" .. slotIndex,
        progress = {
            stars = stars or 0,
            priority = priority or 0,
            target = 10,
            lastWatered = lastWatered or 0,
            correct = 0,
            wrong = 0,
            learned = false,
        },
    }
end

local pool = {}
for index = 1, 20 do
    pool[#pool + 1] = item(index, 0, 0, index)
end

local corridor = Corridor.new(pool, 7, 100)
assert(corridor:remainingCount() == 7, "corridor holds seven words")
assert(corridor:reserveCount() == 13, "reserve holds the rest")

local first = corridor:next()
assert(first, "corridor returns a current word")
-- The second item should have the highest priority after a wrong answer.
local result = corridor:answer(false, 200)
assert(result.stars == 0, "wrong answer does not go below zero")
assert(result.priority == 1, "wrong answer raises priority")
assert(not result.learned, "wrong answer does not learn")
assert(corridor:remainingCount() == 7, "wrong answer keeps corridor size")

-- Choose a different item and learn it.
local current = corridor:next()
while current and current.slotIndex == first.slotIndex do
    current = corridor:next()
end
assert(current, "another item is selected")
for _ = 1, 10 do
    corridor.current = current
    local learned = corridor:answer(true, 300)
    if learned.learned then
        break
    end
end
assert(current.progress.learned, "ten correct answers learn the word")
assert(corridor:reserveCount() == 12, "reserve loses one word when a word is learned")
assert(corridor:remainingCount() == 7, "corridor refills from reserve")

local learnedItem = current
local nextItem = corridor:next()
assert(nextItem, "there is always a next item while corridor is not empty")
assert(learnedItem.progress.stars == 10, "learned word has ten stars")

return true
