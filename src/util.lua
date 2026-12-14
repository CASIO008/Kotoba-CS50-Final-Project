local Util = {}

local okUtf8, utf8lib = pcall(require, "utf8")
local utf8 = okUtf8 and utf8lib or nil

function Util.clamp(value, low, high)
    if value < low then
        return low
    elseif value > high then
        return high
    end
    return value
end

function Util.lerp(a, b, t)
    return a + (b - a) * t
end

function Util.round(value)
    return math.floor(value + 0.5)
end

function Util.pointInRect(px, py, x, y, w, h)
    return px >= x and px <= x + w and py >= y and py <= y + h
end

function Util.shuffle(list, rng)
    rng = rng or math.random
    for i = #list, 2, -1 do
        local j = rng(i)
        list[i], list[j] = list[j], list[i]
    end
    return list
end

function Util.randomChoice(list, rng)
    rng = rng or math.random
    if #list == 0 then
        return nil
    end
    return list[rng(#list)]
end

function Util.dateKey(timestamp)
    return os.date("%Y-%m-%d", timestamp or os.time())
end

function Util.dateKeyOffset(timestamp, days)
    return os.date("%Y-%m-%d", (timestamp or os.time()) + days * 86400)
end

function Util.pad2(value)
    return string.format("%02d", value)
end

function Util.formatNumber(value)
    local text = tostring(math.floor(value or 0))
    local result = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if result:sub(1, 1) == "," then
        result = result:sub(2)
    end
    return result
end

function Util.easeOutCubic(t)
    local f = 1 - t
    return 1 - f * f * f
end

function Util.easeInOutQuad(t)
    if t < 0.5 then
        return 2 * t * t
    end
    return 1 - ((-2 * t + 2) ^ 2) / 2
end

function Util.utf8Length(text)
    if utf8 and utf8.len then
        return utf8.len(text) or #text
    end
    return #text
end

function Util.utf8RemoveLast(text)
    text = text or ""
    if text == "" then
        return text
    end
    if utf8 and utf8.len and utf8.offset then
        local length = utf8.len(text)
        if length and length > 0 then
            local offset = utf8.offset(text, length)
            if offset then
                return text:sub(1, offset - 1)
            end
        end
    end
    local index = #text
    while index > 1 do
        local byte = text:byte(index)
        if byte and byte >= 0x80 and byte < 0xC0 then
            index = index - 1
        else
            break
        end
    end
    return text:sub(1, index - 1)
end

function Util.truncateUtf8(text, maxChars)
    if not utf8 or not utf8.len then
        if #text <= maxChars then
            return text
        end
        return text
    end
    local length = utf8.len(text)
    if not length or length <= maxChars then
        return text
    end
    local offset = utf8.offset(text, maxChars + 1)
    if not offset then
        return text
    end
    return text:sub(1, offset - 1) .. "..."
end

function Util.countKeys(tbl)
    local count = 0
    for _ in pairs(tbl or {}) do
        count = count + 1
    end
    return count
end

return Util
