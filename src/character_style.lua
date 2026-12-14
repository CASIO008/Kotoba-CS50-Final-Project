local CharacterStyle = {}

CharacterStyle.DEFAULT_COLOR = "green"

CharacterStyle.COLORS = {
    { id = "green", label = "Green", swatch = { 0 / 255, 242 / 255, 155 / 255 }, body = "character_green" },
    { id = "blue", label = "Blue", swatch = { 36 / 255, 179 / 255, 255 / 255 }, body = "character_blue" },
    { id = "pinky", label = "Pink", swatch = { 255 / 255, 130 / 255, 199 / 255 }, body = "character_pinky" },
    { id = "red", label = "Red", swatch = { 255 / 255, 2 / 255, 47 / 255 }, body = "character_red" },
    { id = "yellow", label = "Yellow", swatch = { 255 / 255, 205 / 255, 0 / 255 }, body = "character_yellow" },
}

CharacterStyle.EXPRESSIONS = { "idle", "sad", "angry", "what", "ohhhh" }

local byId = {}
for _, color in ipairs(CharacterStyle.COLORS) do
    byId[color.id] = color
end

function CharacterStyle.isValidColor(id)
    return byId[id] ~= nil
end

function CharacterStyle.color(id)
    return byId[id] or byId[CharacterStyle.DEFAULT_COLOR]
end

function CharacterStyle.bodyAsset(id)
    local color = CharacterStyle.color(id)
    return color.body
end

function CharacterStyle.faceAsset(expression)
    return "face_" .. (expression or "idle")
end

return CharacterStyle
