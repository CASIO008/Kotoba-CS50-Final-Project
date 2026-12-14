-- Placeholder card-back icons. A real image can be dropped into
-- assets/images/cards/icons/<word.id>.png at any time; the card renderer
-- prefers that file over these symbols.

local CATEGORY_SYMBOLS = {
    greetings = "♪",
    numbers = "数",
    food = "食",
    family = "家",
    time = "時",
    places = "町",
    verbs = "動",
    adjectives = "形",
    colors = "色",
    nature = "☀",
    body = "体",
    general = "語",
}

local BY_WORD = {
    ohayou = "☀",
    konnichiwa = "♪",
    konbanwa = "夜",
    arigatou = "♥",
    sumimasen = "!",
    sayounara = "✿",
    ichi = "一",
    ni = "二",
    san = "三",
    yon = "四",
    go = "五",
    roku = "六",
    nana = "七",
    hachi = "八",
    tabemono = "食",
    mizu = "水",
    ocha = "茶",
    gohan = "飯",
    sakana = "魚",
    ringo = "果",
    watashi = "私",
    anata = "貴",
    kazoku = "家",
    okaasan = "母",
    otousan = "父",
    tomodachi = "友",
    ima = "今",
    kyou = "日",
    ashita = "明",
    kinou = "昨",
    asa = "朝",
    yoru = "夜",
    ie = "家",
    gakkou = "学",
    eki = "駅",
    mise = "店",
    kouen = "園",
    nihon = "日",
    taberu = "食",
    nomu = "飲",
    iku = "行",
    miru = "見",
    hanasu = "話",
    ookii = "大",
    chiisai = "小",
    atsui = "暑",
    samui = "寒",
    oishii = "味",
    densha = "電",
    kuruma = "車",
    aka = "赤",
    ao = "青",
    shiro = "白",
    kuro = "黒",
    ame = "雨",
    kaze = "風",
    me = "目",
    te = "手",
    yomu = "読",
    kaku = "書",
}

local CardIcons = {}

function CardIcons.forWord(word)
    if not word then
        return "?"
    end
    return BY_WORD[word.id] or CATEGORY_SYMBOLS[word.category] or "?"
end

function CardIcons.byWord()
    return BY_WORD
end

return CardIcons
