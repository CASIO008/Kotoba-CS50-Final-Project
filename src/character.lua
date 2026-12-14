local Theme = require("src.theme")
local Util = require("src.util")

local Character = {}

function Character.new(x, y)
    return setmetatable({
        x = x or 0,
        y = y or 0,
        direction = "down",
        moving = false,
        walkTime = 0,
        time = 0,
    }, { __index = Character })
end

function Character:update(dt, dx, dy, speed, blocked)
    self.time = self.time + dt
    local length = math.sqrt(dx * dx + dy * dy)
    if length > 0 then
        dx = dx / length
        dy = dy / length
        local step = (speed or 150) * dt
        local nextX = self.x + dx * step
        local nextY = self.y + dy * step
        if blocked then
            -- Axis-separated movement lets the character slide along walls.
            -- If it somehow starts inside a collider, it can still walk out.
            local stuck = blocked(self.x, self.y)
            if stuck or not blocked(nextX, self.y) then
                self.x = nextX
            end
            if stuck or not blocked(self.x, nextY) then
                self.y = nextY
            end
        else
            self.x = nextX
            self.y = nextY
        end
        self.moving = true
        self.walkTime = self.walkTime + dt
        if math.abs(dx) > math.abs(dy) then
            self.direction = dx > 0 and "right" or "left"
        else
            self.direction = dy > 0 and "down" or "up"
        end
    else
        self.moving = false
        self.walkTime = 0
    end
end

function Character:moveToward(targetX, targetY, dt, speed, blocked)
    local dx = targetX - self.x
    local dy = targetY - self.y
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance <= (speed or 150) * dt + 4 then
        if not blocked or not blocked(targetX, targetY) then
            self.x = targetX
            self.y = targetY
        end
        self:update(dt, 0, 0, speed, blocked)
        return true
    end
    self:update(dt, dx, dy, speed, blocked)
    return false
end

function Character:draw(watering, alpha)
    local x, y = self.x, self.y
    local bob = self.moving and math.abs(math.sin(self.walkTime * 12)) * 1.8 or math.sin(self.time * 2.2) * 0.8
    local legSwing = self.moving and math.sin(self.walkTime * 12) * 3 or 0

    love.graphics.setColor(0.05, 0.13, 0.13, 0.16 * (alpha or 1))
    love.graphics.ellipse("fill", x, y + 2, 15, 5)

    Theme.setColor(Theme.colors.brownDark, alpha)
    love.graphics.setLineWidth(3)
    love.graphics.line(x - 4, y - 12, x - 4 + legSwing, y)
    love.graphics.line(x + 4, y - 12, x + 4 - legSwing, y)

    Theme.setColor(Theme.withAlpha(Theme.colors.teal, alpha))
    love.graphics.rectangle("fill", x - 10, y - 32 - bob, 20, 22, 8, 8)

    Theme.setColor(Theme.withAlpha(Theme.colors.peach, alpha))
    love.graphics.circle("fill", x, y - 42 - bob, 10)

    Theme.setColor(Theme.withAlpha(Theme.colors.brownDark, alpha))
    love.graphics.circle("fill", x, y - 47 - bob, 10)
    love.graphics.rectangle("fill", x - 12, y - 50 - bob, 24, 5, 3, 3)

    Theme.setColor(Theme.withAlpha(Theme.colors.gold, alpha))
    love.graphics.ellipse("fill", x, y - 51 - bob, 16, 5)
    love.graphics.rectangle("fill", x - 13, y - 55 - bob, 26, 7, 4, 4)

    Theme.setColor(Theme.withAlpha(Theme.colors.ink, alpha))
    love.graphics.circle("fill", x - 3, y - 43 - bob, 1.3)
    love.graphics.circle("fill", x + 3, y - 43 - bob, 1.3)

    Theme.setColor(Theme.withAlpha(Theme.colors.tealDark, alpha))
    love.graphics.setLineWidth(2.5)
    local armSwing = self.moving and math.sin(self.walkTime * 12) * 2.5 or 0
    love.graphics.line(x - 9, y - 27 - bob, x - 15, y - 18 - bob + armSwing)
    love.graphics.line(x + 9, y - 27 - bob, x + 15, y - 18 - bob - armSwing)

    if watering then
        Theme.setColor(Theme.withAlpha(Theme.colors.gold, alpha))
        love.graphics.rectangle("fill", x + 10, y - 23 - bob, 16, 12, 4, 4)
        love.graphics.line(x + 14, y - 23 - bob, x + 10, y - 13 - bob)
        Theme.setColor(Theme.withAlpha(Theme.colors.teal, 0.75 * (alpha or 1)))
        love.graphics.circle("fill", x + 27, y - 14 - bob, 2)
        love.graphics.circle("fill", x + 31, y - 8 - bob, 1.6)
    end
end

return Character
