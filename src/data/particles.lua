-- One stable color per Japanese grammatical particle. The card back uses these
-- colors for particle segments in example sentences.

local function hex(value)
    return {
        tonumber(value:sub(2, 3), 16) / 255,
        tonumber(value:sub(4, 5), 16) / 255,
        tonumber(value:sub(6, 7), 16) / 255,
        1,
    }
end

local Particles = {
    order = {},
    byGlyph = {},
}

local DATA = {
    { glyph = "は", label = "topic", color = "#D95A4E" },
    { glyph = "が", label = "subject", color = "#C79A2E" },
    { glyph = "を", label = "object", color = "#178F8B" },
    { glyph = "に", label = "destination / time", color = "#6FA36B" },
    { glyph = "で", label = "place / means", color = "#4B8FC9" },
    { glyph = "へ", label = "direction", color = "#8A6FC9" },
    { glyph = "と", label = "and / with", color = "#D9824B" },
    { glyph = "も", label = "also", color = "#D86A9C" },
    { glyph = "の", label = "possession", color = "#9A6B50" },
    { glyph = "か", label = "question", color = "#A23B8C" },
    { glyph = "から", label = "from / because", color = "#C26A55" },
    { glyph = "まで", label = "until", color = "#5F8F8A" },
    { glyph = "より", label = "than", color = "#7C6FA8" },
    { glyph = "や", label = "and others", color = "#B08A3C" },
    { glyph = "ね", label = "right?", color = "#C26A9D" },
    { glyph = "よ", label = "emphasis", color = "#3F8C8D" },
}

for _, entry in ipairs(DATA) do
    entry.colorValue = hex(entry.color)
    Particles.byGlyph[entry.glyph] = entry
    Particles.order[#Particles.order + 1] = entry
end

function Particles.get(glyph)
    return Particles.byGlyph[glyph]
end

function Particles.color(glyph, fallback)
    local entry = Particles.byGlyph[glyph]
    return entry and entry.colorValue or fallback
end

function Particles.label(glyph)
    local entry = Particles.byGlyph[glyph]
    return entry and entry.label or nil
end

return Particles
