-- Small, dependency-free JSON encoder/decoder used for save files.
-- Supports objects, arrays, strings, numbers, booleans and null.

local json = {}

local escapes = {
    ['"'] = '\\"',
    ["\\"] = "\\\\",
    ["\b"] = "\\b",
    ["\f"] = "\\f",
    ["\n"] = "\\n",
    ["\r"] = "\\r",
    ["\t"] = "\\t",
}

local function encodeString(value)
    local escaped = value:gsub('[%z\1-\31\\"]', function(char)
        local mapped = escapes[char]
        if mapped then
            return mapped
        end
        return string.format("\\u%04x", string.byte(char))
    end)
    return '"' .. escaped .. '"'
end

local function isArray(value)
    local count = 0
    local max = 0
    for key in pairs(value) do
        if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then
            return false
        end
        count = count + 1
        if key > max then
            max = key
        end
    end
    return count > 0 and max == count
end

local function encodeValue(value, seen)
    local kind = type(value)

    if value == nil then
        return "null"
    elseif kind == "boolean" then
        return value and "true" or "false"
    elseif kind == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
            return "null"
        end
        if value % 1 == 0 then
            return string.format("%d", value)
        end
        return string.format("%.14g", value)
    elseif kind == "string" then
        return encodeString(value)
    elseif kind == "table" then
        if seen[value] then
            error("cannot encode circular table")
        end
        seen[value] = true

        local parts = {}
        if isArray(value) then
            for i = 1, #value do
                parts[i] = encodeValue(value[i], seen)
            end
            seen[value] = nil
            return "[" .. table.concat(parts, ",") .. "]"
        end

        for key, item in pairs(value) do
            if type(key) ~= "string" and type(key) ~= "number" then
                error("JSON object keys must be strings or numbers")
            end
            parts[#parts + 1] = encodeString(tostring(key)) .. ":" .. encodeValue(item, seen)
        end
        seen[value] = nil
        return "{" .. table.concat(parts, ",") .. "}"
    end

    error("cannot encode value of type " .. kind)
end

function json.encode(value)
    return encodeValue(value, {})
end

local Parser = {}
Parser.__index = Parser

local function utf8char(codepoint)
    if codepoint < 0x80 then
        return string.char(codepoint)
    elseif codepoint < 0x800 then
        return string.char(
            0xC0 + math.floor(codepoint / 0x40),
            0x80 + codepoint % 0x40
        )
    elseif codepoint < 0x10000 then
        return string.char(
            0xE0 + math.floor(codepoint / 0x1000),
            0x80 + math.floor(codepoint / 0x40) % 0x40,
            0x80 + codepoint % 0x40
        )
    end
    return string.char(
        0xF0 + math.floor(codepoint / 0x40000),
        0x80 + math.floor(codepoint / 0x1000) % 0x40,
        0x80 + math.floor(codepoint / 0x40) % 0x40,
        0x80 + codepoint % 0x40
    )
end

function Parser:error(message)
    error(string.format("JSON error at byte %d: %s", self.pos, message), 0)
end

function Parser:skipWhitespace()
    local _, finish = self.text:find("^[ \t\r\n]*", self.pos)
    self.pos = (finish or self.pos - 1) + 1
end

function Parser:parseString()
    if self.text:sub(self.pos, self.pos) ~= '"' then
        self:error("expected string")
    end
    self.pos = self.pos + 1

    local parts = {}
    local start = self.pos

    while self.pos <= self.length do
        local char = self.text:sub(self.pos, self.pos)

        if char == '"' then
            parts[#parts + 1] = self.text:sub(start, self.pos - 1)
            self.pos = self.pos + 1
            return table.concat(parts)
        elseif char == "\\" then
            parts[#parts + 1] = self.text:sub(start, self.pos - 1)
            self.pos = self.pos + 1
            local escape = self.text:sub(self.pos, self.pos)

            if escape == '"' or escape == "\\" or escape == "/" then
                parts[#parts + 1] = escape
                self.pos = self.pos + 1
            elseif escape == "b" then
                parts[#parts + 1] = "\b"
                self.pos = self.pos + 1
            elseif escape == "f" then
                parts[#parts + 1] = "\f"
                self.pos = self.pos + 1
            elseif escape == "n" then
                parts[#parts + 1] = "\n"
                self.pos = self.pos + 1
            elseif escape == "r" then
                parts[#parts + 1] = "\r"
                self.pos = self.pos + 1
            elseif escape == "t" then
                parts[#parts + 1] = "\t"
                self.pos = self.pos + 1
            elseif escape == "u" then
                local hex = self.text:sub(self.pos + 1, self.pos + 4)
                if not hex:match("^%x%x%x%x$") then
                    self:error("invalid unicode escape")
                end
                local codepoint = tonumber(hex, 16)
                self.pos = self.pos + 5

                if codepoint >= 0xD800 and codepoint <= 0xDBFF then
                    local lowHex = self.text:sub(self.pos + 1, self.pos + 6)
                    if lowHex:match("^\\u%x%x%x%x$") then
                        local low = tonumber(lowHex:sub(3), 16)
                        if low >= 0xDC00 and low <= 0xDFFF then
                            codepoint = 0x10000 + (codepoint - 0xD800) * 0x400 + (low - 0xDC00)
                            self.pos = self.pos + 6
                        end
                    end
                end
                parts[#parts + 1] = utf8char(codepoint)
            else
                self:error("invalid escape sequence")
            end
            start = self.pos
        elseif string.byte(char) < 32 then
            self:error("control character in string")
        else
            self.pos = self.pos + 1
        end
    end

    self:error("unterminated string")
end

function Parser:parseNumber()
    local numberText = self.text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", self.pos)
    if not numberText or numberText == "" then
        self:error("invalid number")
    end
    local value = tonumber(numberText)
    if not value then
        self:error("invalid number")
    end
    self.pos = self.pos + #numberText
    return value
end

function Parser:parseArray()
    self.pos = self.pos + 1
    local result = {}
    self:skipWhitespace()

    if self.text:sub(self.pos, self.pos) == "]" then
        self.pos = self.pos + 1
        return result
    end

    while true do
        result[#result + 1] = self:parseValue()
        self:skipWhitespace()
        local char = self.text:sub(self.pos, self.pos)
        if char == "]" then
            self.pos = self.pos + 1
            return result
        elseif char == "," then
            self.pos = self.pos + 1
            self:skipWhitespace()
        else
            self:error("expected ',' or ']'")
        end
    end
end

function Parser:parseObject()
    self.pos = self.pos + 1
    local result = {}
    self:skipWhitespace()

    if self.text:sub(self.pos, self.pos) == "}" then
        self.pos = self.pos + 1
        return result
    end

    while true do
        local key = self:parseString()
        self:skipWhitespace()
        if self.text:sub(self.pos, self.pos) ~= ":" then
            self:error("expected ':'")
        end
        self.pos = self.pos + 1
        self:skipWhitespace()
        result[key] = self:parseValue()
        self:skipWhitespace()

        local char = self.text:sub(self.pos, self.pos)
        if char == "}" then
            self.pos = self.pos + 1
            return result
        elseif char == "," then
            self.pos = self.pos + 1
            self:skipWhitespace()
        else
            self:error("expected ',' or '}'")
        end
    end
end

function Parser:parseValue()
    self:skipWhitespace()
    local char = self.text:sub(self.pos, self.pos)

    if char == "{" then
        return self:parseObject()
    elseif char == "[" then
        return self:parseArray()
    elseif char == '"' then
        return self:parseString()
    elseif char == "t" and self.text:sub(self.pos, self.pos + 3) == "true" then
        self.pos = self.pos + 4
        return true
    elseif char == "f" and self.text:sub(self.pos, self.pos + 4) == "false" then
        self.pos = self.pos + 5
        return false
    elseif char == "n" and self.text:sub(self.pos, self.pos + 3) == "null" then
        self.pos = self.pos + 4
        return nil
    elseif char == "-" or char:match("%d") then
        return self:parseNumber()
    end

    self:error("unexpected token")
end

function json.decode(text)
    if type(text) ~= "string" then
        error("JSON decode expects a string", 2)
    end

    local parser = setmetatable({
        text = text,
        pos = 1,
        length = #text,
    }, Parser)

    parser:skipWhitespace()
    local value = parser:parseValue()
    parser:skipWhitespace()

    if parser.pos <= parser.length then
        parser:error("trailing characters")
    end

    return value
end

return json
