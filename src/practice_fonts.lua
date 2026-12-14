local PracticeFonts = {}

PracticeFonts.DEFAULT = "noto"

-- The practice font styles Japanese study text only: the prompt in the
-- watering quiz, the kana in kana practice, and the Japanese preview in
-- Settings. English labels, instructions and answers always use the Noto Sans
-- JP UI fonts from Theme.font / Theme.boldFont, so choosing a practice font
-- can never change the English side of a question.
--
-- Every selectable practice font must use Unicode Japanese glyphs, because
-- LÖVE cannot map Unicode Japanese text to kana-shaped fonts with custom
-- ASCII cmaps.
PracticeFonts.FONTS = {
    {
        id = "noto",
        label = "Noto Sans JP",
        short = "NOTO",
        path = "assets/fonts/NotoSansJP-Bold.ttf",
    },
    {
        id = "yusei",
        label = "Yusei Magic",
        short = "YUSEI",
        path = "assets/fonts/practice/YuseiMagic-Regular.ttf",
    },
    {
        id = "zenmaru",
        label = "Zen Maru Gothic",
        short = "ZEN MARU",
        path = "assets/fonts/practice/ZenMaruGothic-Regular.ttf",
    },
    {
        id = "yomogi",
        label = "Yomogi",
        short = "YOMOGI",
        path = "assets/fonts/practice/Yomogi-Regular.ttf",
    },
    {
        id = "dotgothic",
        label = "DotGothic16",
        short = "DOT",
        path = "assets/fonts/practice/DotGothic16-Regular.ttf",
    },
    -- Adobe Fonts are licensed separately. Drop the exported files in
    -- assets/fonts/practice/ with these names to make them selectable.
    {
        id = "haku",
        label = "AH Haku Ouyang Xun",
        short = "HAKU",
        path = "assets/fonts/practice/AH-Haku-Ouyang-Xun-Style-W1.otf",
        optional = true,
    },
    {
        id = "takumi",
        label = "TK Takumi Hanamaru Memo",
        short = "TAKUMI",
        path = "assets/fonts/practice/TK-takumiHanamaruMemo-L.otf",
        optional = true,
    },
}

local byId = {}
for _, font in ipairs(PracticeFonts.FONTS) do
    byId[font.id] = font
end

function PracticeFonts.get(id)
    return byId[id] or byId[PracticeFonts.DEFAULT]
end

function PracticeFonts.isValid(id)
    return byId[id] ~= nil
end

function PracticeFonts.path(id)
    return PracticeFonts.get(id).path
end

local function fontFileExists(path)
    if love and love.filesystem and love.filesystem.getInfo then
        return love.filesystem.getInfo(path) ~= nil
    end
    return true
end

function PracticeFonts.available()
    local list = {}
    for _, font in ipairs(PracticeFonts.FONTS) do
        if not font.optional or fontFileExists(font.path) then
            list[#list + 1] = font
        end
    end
    return list
end

function PracticeFonts.next(id)
    local list = PracticeFonts.available()
    if #list == 0 then
        return PracticeFonts.DEFAULT
    end
    local index = 1
    for position, font in ipairs(list) do
        if font.id == id then
            index = position
            break
        end
    end
    return list[index % #list + 1].id
end

return PracticeFonts
