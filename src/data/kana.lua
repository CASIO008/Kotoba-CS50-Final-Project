-- Hiragana and katakana data.
-- Basic kana are required for the Kana Academy gate. Variants and combinations
-- are included for the optional "Extra kana" review track.

local HIRAGANA_BASIC = {
    { "あ", "a", "a" },
    { "い", "i", "a" },
    { "う", "u", "a" },
    { "え", "e", "a" },
    { "お", "o", "a" },
    { "か", "ka", "k" },
    { "き", "ki", "k" },
    { "く", "ku", "k" },
    { "け", "ke", "k" },
    { "こ", "ko", "k" },
    { "さ", "sa", "s" },
    { "し", "shi", "s" },
    { "す", "su", "s" },
    { "せ", "se", "s" },
    { "そ", "so", "s" },
    { "た", "ta", "t" },
    { "ち", "chi", "t" },
    { "つ", "tsu", "t" },
    { "て", "te", "t" },
    { "と", "to", "t" },
    { "な", "na", "n" },
    { "に", "ni", "n" },
    { "ぬ", "nu", "n" },
    { "ね", "ne", "n" },
    { "の", "no", "n" },
    { "は", "ha", "h" },
    { "ひ", "hi", "h" },
    { "ふ", "fu", "h" },
    { "へ", "he", "h" },
    { "ほ", "ho", "h" },
    { "ま", "ma", "m" },
    { "み", "mi", "m" },
    { "む", "mu", "m" },
    { "め", "me", "m" },
    { "も", "mo", "m" },
    { "や", "ya", "y" },
    { "ゆ", "yu", "y" },
    { "よ", "yo", "y" },
    { "ら", "ra", "r" },
    { "り", "ri", "r" },
    { "る", "ru", "r" },
    { "れ", "re", "r" },
    { "ろ", "ro", "r" },
    { "わ", "wa", "w" },
    { "を", "wo", "w" },
    { "ん", "n", "n-final" },
}

local KATAKANA_BASIC = {
    { "ア", "a", "a" },
    { "イ", "i", "a" },
    { "ウ", "u", "a" },
    { "エ", "e", "a" },
    { "オ", "o", "a" },
    { "カ", "ka", "k" },
    { "キ", "ki", "k" },
    { "ク", "ku", "k" },
    { "ケ", "ke", "k" },
    { "コ", "ko", "k" },
    { "サ", "sa", "s" },
    { "シ", "shi", "s" },
    { "ス", "su", "s" },
    { "セ", "se", "s" },
    { "ソ", "so", "s" },
    { "タ", "ta", "t" },
    { "チ", "chi", "t" },
    { "ツ", "tsu", "t" },
    { "テ", "te", "t" },
    { "ト", "to", "t" },
    { "ナ", "na", "n" },
    { "ニ", "ni", "n" },
    { "ヌ", "nu", "n" },
    { "ネ", "ne", "n" },
    { "ノ", "no", "n" },
    { "ハ", "ha", "h" },
    { "ヒ", "hi", "h" },
    { "フ", "fu", "h" },
    { "ヘ", "he", "h" },
    { "ホ", "ho", "h" },
    { "マ", "ma", "m" },
    { "ミ", "mi", "m" },
    { "ム", "mu", "m" },
    { "メ", "me", "m" },
    { "モ", "mo", "m" },
    { "ヤ", "ya", "y" },
    { "ユ", "yu", "y" },
    { "ヨ", "yo", "y" },
    { "ラ", "ra", "r" },
    { "リ", "ri", "r" },
    { "ル", "ru", "r" },
    { "レ", "re", "r" },
    { "ロ", "ro", "r" },
    { "ワ", "wa", "w" },
    { "ヲ", "wo", "w" },
    { "ン", "n", "n-final" },
}

local HIRAGANA_VARIANTS = {
    { "が", "ga", "g" }, { "ぎ", "gi", "g" }, { "ぐ", "gu", "g" }, { "げ", "ge", "g" }, { "ご", "go", "g" },
    { "ざ", "za", "z" }, { "じ", "ji", "z" }, { "ず", "zu", "z" }, { "ぜ", "ze", "z" }, { "ぞ", "zo", "z" },
    { "だ", "da", "d" }, { "ぢ", "ji", "d" }, { "づ", "zu", "d" }, { "で", "de", "d" }, { "ど", "do", "d" },
    { "ば", "ba", "b" }, { "び", "bi", "b" }, { "ぶ", "bu", "b" }, { "べ", "be", "b" }, { "ぼ", "bo", "b" },
    { "ぱ", "pa", "p" }, { "ぴ", "pi", "p" }, { "ぷ", "pu", "p" }, { "ぺ", "pe", "p" }, { "ぽ", "po", "p" },
}

local KATAKANA_VARIANTS = {
    { "ガ", "ga", "g" }, { "ギ", "gi", "g" }, { "グ", "gu", "g" }, { "ゲ", "ge", "g" }, { "ゴ", "go", "g" },
    { "ザ", "za", "z" }, { "ジ", "ji", "z" }, { "ズ", "zu", "z" }, { "ゼ", "ze", "z" }, { "ゾ", "zo", "z" },
    { "ダ", "da", "d" }, { "ヂ", "ji", "d" }, { "ヅ", "zu", "d" }, { "デ", "de", "d" }, { "ド", "do", "d" },
    { "バ", "ba", "b" }, { "ビ", "bi", "b" }, { "ブ", "bu", "b" }, { "ベ", "be", "b" }, { "ボ", "bo", "b" },
    { "パ", "pa", "p" }, { "ピ", "pi", "p" }, { "プ", "pu", "p" }, { "ペ", "pe", "p" }, { "ポ", "po", "p" },
}

local HIRAGANA_COMBINATIONS = {
    { "きゃ", "kya", "k" }, { "きゅ", "kyu", "k" }, { "きょ", "kyo", "k" },
    { "しゃ", "sha", "s" }, { "しゅ", "shu", "s" }, { "しょ", "sho", "s" },
    { "ちゃ", "cha", "t" }, { "ちゅ", "chu", "t" }, { "ちょ", "cho", "t" },
    { "にゃ", "nya", "n" }, { "にゅ", "nyu", "n" }, { "にょ", "nyo", "n" },
    { "ひゃ", "hya", "h" }, { "ひゅ", "hyu", "h" }, { "ひょ", "hyo", "h" },
    { "みゃ", "mya", "m" }, { "みゅ", "myu", "m" }, { "みょ", "myo", "m" },
    { "りゃ", "rya", "r" }, { "りゅ", "ryu", "r" }, { "りょ", "ryo", "r" },
    { "ぎゃ", "gya", "g" }, { "ぎゅ", "gyu", "g" }, { "ぎょ", "gyo", "g" },
    { "じゃ", "ja", "j" }, { "じゅ", "ju", "j" }, { "じょ", "jo", "j" },
    { "びゃ", "bya", "b" }, { "びゅ", "byu", "b" }, { "びょ", "byo", "b" },
    { "ぴゃ", "pya", "p" }, { "ぴゅ", "pyu", "p" }, { "ぴょ", "pyo", "p" },
}

local KATAKANA_COMBINATIONS = {
    { "キャ", "kya", "k" }, { "キュ", "kyu", "k" }, { "キョ", "kyo", "k" },
    { "シャ", "sha", "s" }, { "シュ", "shu", "s" }, { "ショ", "sho", "s" },
    { "チャ", "cha", "t" }, { "チュ", "chu", "t" }, { "チョ", "cho", "t" },
    { "ニャ", "nya", "n" }, { "ニュ", "nyu", "n" }, { "ニョ", "nyo", "n" },
    { "ヒャ", "hya", "h" }, { "ヒュ", "hyu", "h" }, { "ヒョ", "hyo", "h" },
    { "ミャ", "mya", "m" }, { "ミュ", "myu", "m" }, { "ミョ", "myo", "m" },
    { "リャ", "rya", "r" }, { "リュ", "ryu", "r" }, { "リョ", "ryo", "r" },
    { "ギャ", "gya", "g" }, { "ギュ", "gyu", "g" }, { "ギョ", "gyo", "g" },
    { "ジャ", "ja", "j" }, { "ジュ", "ju", "j" }, { "ジョ", "jo", "j" },
    { "ビャ", "bya", "b" }, { "ビュ", "byu", "b" }, { "ビョ", "byo", "b" },
    { "ピャ", "pya", "p" }, { "ピュ", "pyu", "p" }, { "ピョ", "pyo", "p" },
}

local function buildScript(script, prefix, basic, variants, combinations)
    local result = {
        script = script,
        prefix = prefix,
        basic = {},
        variant = {},
        combination = {},
        all = {},
        byId = {},
    }

    local function add(type, source, typePrefix)
        local target = result[type]
        for index, item in ipairs(source) do
            local entry = {
                id = prefix .. "-" .. typePrefix .. string.format("%02d", index),
                script = script,
                type = type,
                kana = item[1],
                romaji = item[2],
                group = item[3],
                index = index,
            }
            target[#target + 1] = entry
            result.all[#result.all + 1] = entry
            result.byId[entry.id] = entry
        end
    end

    add("basic", basic, "b")
    add("variant", variants, "v")
    add("combination", combinations, "c")

    result.basicCount = #result.basic
    result.extraCount = #result.variant + #result.combination
    return result
end

local KanaData = {
    hiragana = buildScript("hiragana", "hira", HIRAGANA_BASIC, HIRAGANA_VARIANTS, HIRAGANA_COMBINATIONS),
    katakana = buildScript("katakana", "kata", KATAKANA_BASIC, KATAKANA_VARIANTS, KATAKANA_COMBINATIONS),
}

KanaData.scripts = { KanaData.hiragana, KanaData.katakana }
KanaData.all = {}
KanaData.byId = {}

for _, script in ipairs(KanaData.scripts) do
    for _, entry in ipairs(script.all) do
        KanaData.all[#KanaData.all + 1] = entry
        KanaData.byId[entry.id] = entry
    end
end

return KanaData
