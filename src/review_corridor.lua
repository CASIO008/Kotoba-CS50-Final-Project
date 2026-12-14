local SRS = require("src.srs")
local Util = require("src.util")

local Corridor = {}
Corridor.__index = Corridor

local function sortItems(items)
    table.sort(items, function(a, b)
        local pa = a.progress.priority or 0
        local pb = b.progress.priority or 0
        if pa ~= pb then
            return pa > pb
        end
        local sa = a.progress.stars or 0
        local sb = b.progress.stars or 0
        if sa ~= sb then
            return sa < sb
        end
        local la = a.progress.lastWatered or 0
        local lb = b.progress.lastWatered or 0
        if la ~= lb then
            return la < lb
        end
        return (a.slotIndex or 0) < (b.slotIndex or 0)
    end)
end

function Corridor.new(pool, size, now)
    local self = setmetatable({}, Corridor)
    self.size = size or 7
    self.corridor = {}
    self.reserve = {}
    self.lastId = nil
    self.current = nil

    local copy = {}
    for _, item in ipairs(pool) do
        copy[#copy + 1] = item
    end
    sortItems(copy)

    for index, item in ipairs(copy) do
        if index <= self.size then
            self.corridor[#self.corridor + 1] = item
        else
            self.reserve[#self.reserve + 1] = item
        end
    end
    sortItems(self.reserve)
    return self
end

function Corridor:isEmpty()
    return #self.corridor == 0
end

function Corridor:next()
    if #self.corridor == 0 then
        self.current = nil
        return nil
    end

    local sorted = {}
    for _, item in ipairs(self.corridor) do
        sorted[#sorted + 1] = item
    end
    sortItems(sorted)

    local choice = sorted[1]
    if #sorted > 1 and choice.progress and choice.slotIndex == self.lastId then
        choice = sorted[2]
    end

    self.current = choice
    self.lastId = choice.slotIndex
    return choice
end

function Corridor:answer(correct, now)
    local item = self.current
    if not item then
        return nil
    end
    now = now or os.time()
    local progress = item.progress
    local target = progress.target or 10

    progress.stars = Util.clamp((progress.stars or 0) + (correct and 1 or -1), 0, target)
    progress.priority = math.max(0, (progress.priority or 0) + (correct and -1 or 1))
    progress.lastWatered = now
    progress.lastSeen = now
    progress.learned = progress.stars >= target
    progress.stage = SRS.stageFor(progress, target)
    if correct then
        progress.correct = (progress.correct or 0) + 1
    else
        progress.wrong = (progress.wrong or 0) + 1
    end

    local learned = progress.learned
    if learned then
        for index = #self.corridor, 1, -1 do
            if self.corridor[index].slotIndex == item.slotIndex then
                table.remove(self.corridor, index)
                break
            end
        end
        if #self.reserve > 0 then
            sortItems(self.reserve)
            local replacement = table.remove(self.reserve, 1)
            self.corridor[#self.corridor + 1] = replacement
        end
    end

    return {
        correct = correct,
        learned = learned,
        stars = progress.stars,
        priority = progress.priority,
        item = item,
    }
end

function Corridor:items()
    return self.corridor
end

function Corridor:remainingCount()
    return #self.corridor
end

function Corridor:reserveCount()
    return #self.reserve
end

return Corridor
