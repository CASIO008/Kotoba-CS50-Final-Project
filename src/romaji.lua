-- Self-contained romaji-to-hiragana conversion for the vocabulary quiz.
-- The game keeps a small pending latin buffer while the player types, so
-- incomplete syllables such as "k", "sh" or a final "n" stay visible until
-- the next character (or Enter) resolves them.

local okUtf8, utf8lib = pcall(require, "utf8")

local Romaji = {}

local MAP = {
    -- Three characters
    kya = "きゃ", kyu = "きゅ", kyo = "きょ",
    sha = "しゃ", shi = "し", shu = "しゅ", sho = "しょ",
    cha = "ちゃ", chi = "ち", chu = "ちゅ", cho = "ちょ",
    nya = "にゃ", nyu = "にゅ", nyo = "にょ",
    hya = "ひゃ", hyu = "ひゅ", hyo = "ひょ",
    mya = "みゃ", myu = "みゅ", myo = "みょ",
    rya = "りゃ", ryu = "りゅ", ryo = "りょ",
    gya = "ぎゃ", gyu = "ぎゅ", gyo = "ぎょ",
    bya = "びゃ", byu = "びゅ", byo = "びょ",
    pya = "ぴゃ", pyu = "ぴゅ", pyo = "ぴょ",
    jya = "じゃ", jyu = "じゅ", jyo = "じょ",
    tsu = "つ", dzu = "づ",
    -- Two characters
    ka = "か", ki = "き", ku = "く", ke = "け", ko = "こ",
    sa = "さ", si = "し", su = "す", se = "せ", so = "そ",
    ta = "た", ti = "ち", tu = "つ", te = "て", to = "と",
    na = "な", ni = "に", nu = "ぬ", ne = "ね", no = "の",
    ha = "は", hi = "ひ", fu = "ふ", hu = "ふ", he = "へ", ho = "ほ",
    ma = "ま", mi = "み", mu = "む", me = "め", mo = "も",
    ya = "や", yu = "ゆ", yo = "よ",
    ra = "ら", ri = "り", ru = "る", re = "れ", ro = "ろ",
    wa = "わ", wo = "を",
    ga = "が", gi = "ぎ", gu = "ぐ", ge = "げ", go = "ご",
    za = "ざ", zi = "じ", ji = "じ", zu = "ず", ze = "ぜ", zo = "ぞ",
    da = "だ", di = "ぢ", du = "づ", de = "で", ["do"] = "ど",
    ba = "ば", bi = "び", bu = "ぶ", be = "べ", bo = "ぼ",
    pa = "ぱ", pi = "ぴ", pu = "ぷ", pe = "ぺ", po = "ぽ",
    ja = "じゃ", ju = "じゅ", jo = "じょ",
    -- Small-kana loanword combinations. These are common in the imported
    -- vocabulary even though they are not part of the basic kana chart.
    fa = "ふぁ", fi = "ふぃ", fe = "ふぇ", fo = "ふぉ",
    she = "しぇ", che = "ちぇ", je = "じぇ",
    thi = "てぃ", dhi = "でぃ", twu = "とぅ", dwu = "どぅ",
    tsa = "つぁ", tsi = "つぃ", tse = "つぇ", tso = "つぉ",
    wi = "うぃ", we = "うぇ",
    -- One character
    a = "あ", i = "い", u = "う", e = "え", o = "お",
    ["-"] = "ー",
}

local VOWELS = { a = true, i = true, u = true, e = true, o = true }

-- Prefixes such as "k", "sh" and "ky" are not complete syllables yet. They
-- stay in the pending buffer so the live display can keep showing them.
local PREFIXES = {}
for key in pairs(MAP) do
    for index = 1, #key - 1 do
        PREFIXES[key:sub(1, index)] = true
    end
end

local function longestMatch(buffer)
    for length = 3, 1, -1 do
        if #buffer >= length then
            local chunk = buffer:sub(1, length)
            local kana = MAP[chunk]
            if kana then
                return kana, length
            end
        end
    end
    return nil
end

-- Converts the latin buffer. Returns the converted kana and any unresolved
-- tail. With final=true a trailing "n" becomes ん, which is what Enter does.
function Romaji.toKana(text, final)
    text = (text or ""):lower()
    local output = {}
    local buffer = text

    while #buffer > 0 do
        local first = buffer:sub(1, 1)
        if first:match("%s") then
            buffer = buffer:sub(2)
        else
            local kana, length = longestMatch(buffer)
            if kana then
                output[#output + 1] = kana
                buffer = buffer:sub(length + 1)
            else
                local second = buffer:sub(2, 2)
                local handled = false

                if first == "n" then
                    if second == "'" then
                        output[#output + 1] = "ん"
                        buffer = buffer:sub(3)
                        handled = true
                    elseif second == "n" then
                        local third = buffer:sub(3, 3)
                        local thirdPair = buffer:sub(3, 4)
                        if VOWELS[third] or thirdPair == "ya" or thirdPair == "yu" or thirdPair == "yo" then
                            -- n + n + vowel: the first n is ん and the second
                            -- starts a normal syllable (konnichiwa -> こんにち...).
                            output[#output + 1] = "ん"
                            buffer = buffer:sub(2)
                        else
                            -- nn at the end, or before a consonant, is one ん.
                            output[#output + 1] = "ん"
                            buffer = buffer:sub(3)
                        end
                        handled = true
                    elseif second ~= "" and not VOWELS[second] and second ~= "y" then
                        -- n before a consonant is ん (senpai -> せんぱい).
                        output[#output + 1] = "ん"
                        buffer = buffer:sub(2)
                        handled = true
                    elseif second == "" and final then
                        output[#output + 1] = "ん"
                        buffer = ""
                        handled = true
                    end
                end

                if not handled and #buffer >= 2 then
                    local nextChar = buffer:sub(2, 2)
                    if first == nextChar and first:match("%a") and first ~= "n" then
                        -- Double consonant: sokuon, without consuming the
                        -- consonant that starts the next syllable.
                        output[#output + 1] = "っ"
                        buffer = buffer:sub(2)
                        handled = true
                    elseif first == "t" and buffer:sub(2, 3) == "ch" then
                        output[#output + 1] = "っ"
                        buffer = buffer:sub(2)
                        handled = true
                    end
                end

                if not handled then
                    -- Incomplete syllable or unsupported character. Keep the
                    -- tail visible instead of silently dropping the input.
                    return table.concat(output), buffer
                end
            end
        end
    end

    return table.concat(output), ""
end

local function utf8Char(code)
    if code < 0x800 then
        return string.char(
            0xC0 + math.floor(code / 0x40),
            0x80 + (code % 0x40)
        )
    end
    return string.char(
        0xE0 + math.floor(code / 0x1000),
        0x80 + math.floor((code % 0x1000) / 0x40),
        0x80 + (code % 0x40)
    )
end

local KATAKANA_TO_HIRAGANA = {}
for code = 0x30A1, 0x30F6 do
    KATAKANA_TO_HIRAGANA[code] = utf8Char(code - 0x60)
end

-- Optional katakana normalization for players whose IME is in katakana mode.
local function katakanaToHiragana(text)
    if not okUtf8 or not utf8lib or not utf8lib.codes then
        return text
    end
    local result = {}
    for _, code in utf8lib.codes(text) do
        local replacement = KATAKANA_TO_HIRAGANA[code]
        if replacement then
            result[#result + 1] = replacement
        else
            result[#result + 1] = utf8lib.char(code)
        end
    end
    return table.concat(result)
end

function Romaji.normalizeKana(text)
    text = (text or ""):gsub("%s+", ""):gsub("　", "")
    -- Keep multi-byte punctuation out of Lua character classes. A class such
    -- as [%。] is byte-based and can accidentally turn the UTF-8 bytes into a
    -- range that matches ordinary kana.
    text = text:gsub("[%.%,%!%?]+$", "")
    text = text:gsub("。$", ""):gsub("、$", ""):gsub("！$", ""):gsub("？$", "")
    text = katakanaToHiragana(text)
    return text
end

function Romaji.isRomajiText(text)
    return text ~= nil
        and text:match("^[%a'%s%-]+$") ~= nil
        and (text:match("%a") ~= nil or text:match("%-") ~= nil)
end

return Romaji
