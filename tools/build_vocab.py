#!/usr/bin/env python3
"""Build the JLPT vocabulary and merchant deck data.

Source:
  tools/data/anki-jlpt-vocab.json
  Pinned snapshot of the supplied JLPT_N5_to_N1_Japanese_Vocabulary.apkg deck.

The Anki deck is the curated source of truth for the word list. It supplies a
reading, grammar tags, English definitions and example sentences, and its
per-level order is kept. The old P01/P02/P03 curated cards are kept so existing
saves keep their starter decks and card ids.
"""

from __future__ import annotations

import json
import re
import subprocess
from pathlib import Path

from pykakasi import kakasi

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "tools" / "data"
OUT = ROOT / "src" / "data"
VOCAB = OUT / "vocab"

LEVELS = ["N5", "N4", "N3", "N2", "N1"]
DECK_SIZE = 50
ART = {"N5": "5.png", "N4": "2.png", "N3": "3.png", "N2": "4.png", "N1": "1.png"}
ACCENT = {
    "N5": "#178F8B",
    "N4": "#F2B84B",
    "N3": "#F4796B",
    "N2": "#7C8FC9",
    "N1": "#9B78C9",
}

KANJI_RE = re.compile(r"[\u3005\u3400-\u9fff\uf900-\ufaff]")
KANA_RE = re.compile(r"[\u3040-\u30ff]")

GREETING_WORDS = (
    "hello", "good morning", "good afternoon", "good evening", "good night",
    "goodbye", "thank", "thanks", "sorry", "excuse me", "welcome", "please",
    "yes", "no", "nice to meet", "how are you",
)
FOOD_WORDS = (
    "food", "drink", "water", "tea", "coffee", "rice", "bread", "meat", "fish",
    "fruit", "vegetable", "apple", "banana", "orange", "lemon", "milk", "sake",
    "beer", "wine", "soup", "noodle", "egg", "chicken", "beef", "pork", "salt",
    "sugar", "sauce", "meal", "breakfast", "lunch", "dinner", "cake",
    "chocolate", "cheese", "butter", "cooking", "eat", "delicious", "stomach",
)
FAMILY_WORDS = (
    "mother", "father", "parent", "family", "brother", "sister", "child",
    "son", "daughter", "grandmother", "grandfather", "husband", "wife",
    "baby", "uncle", "aunt", "cousin",
)
TIME_WORDS = (
    "time", "hour", "minute", "second", "day", "week", "month", "year",
    "morning", "afternoon", "evening", "night", "today", "tomorrow",
    "yesterday", "now", "before", "after", "future", "past", "spring",
    "summer", "autumn", "fall", "winter", "season", "date", "calendar",
    "birthday", "holiday", "vacation", "weekday", "weekend", "clock",
)
PLACE_WORDS = (
    "school", "station", "shop", "store", "park", "city", "town", "village",
    "country", "room", "house", "home", "building", "office", "library",
    "hospital", "restaurant", "cafe", "bank", "post office", "airport",
    "road", "street", "bridge", "temple", "shrine", "castle", "museum",
    "zoo", "garden", "farm", "kitchen", "bathroom", "toilet", "door",
    "window", "entrance", "company", "factory", "church", "hotel",
)
NATURE_WORDS = (
    "sky", "weather", "rain", "snow", "wind", "cloud", "sun", "moon",
    "star", "tree", "flower", "grass", "mountain", "river", "sea", "ocean",
    "lake", "forest", "wood", "stone", "rock", "sand", "fire", "earth",
    "world", "nature", "animal", "bird", "dog", "cat", "fish", "insect",
    "bug", "horse", "cow", "pig", "rabbit", "bear", "tiger", "dragon",
    "island", "beach", "wave",
)
BODY_WORDS = (
    "head", "face", "eye", "ear", "nose", "mouth", "tooth", "teeth",
    "tongue", "neck", "shoulder", "arm", "hand", "finger", "chest", "back",
    "stomach", "leg", "foot", "feet", "knee", "skin", "hair", "heart",
    "blood", "body", "bone", "muscle", "voice", "breath", "mind",
)
COLOR_WORDS = (
    "red", "blue", "green", "yellow", "white", "black", "brown", "pink",
    "purple", "orange", "grey", "gray", "color",
)
NUMBER_WORDS = (
    "one", "two", "three", "four", "five", "six", "seven", "eight", "nine",
    "ten", "hundred", "thousand", "ten thousand", "number", "zero", "half",
    "dozen",
)
ADJECTIVE_WORDS = set("""
big small large little hot cold warm cool new old good bad expensive cheap
fast slow early late difficult easy interesting boring beautiful kind scary
strong weak heavy light bright dark delicious sweet spicy salty sour bitter
sad happy fun busy quiet noisy famous healthy important necessary different
same correct wrong dangerous safe wide narrow deep shallow thick thin long
short high low near far young pretty ugly clean dirty full empty
""".split())


def has_kanji(text: str) -> bool:
    return bool(KANJI_RE.search(text or ""))


def has_kana(text: str) -> bool:
    return bool(KANA_RE.search(text or ""))


def clean_text(value) -> str:
    if value is None:
        return ""
    if isinstance(value, list):
        value = next((item for item in value if item), "")
    text = str(value).replace("\r", " ").replace("\n", " ")
    text = re.sub(r"\s+", " ", text).strip()
    return text


def clean_gloss(value: str) -> tuple[str, list[str]]:
    """Return a short primary gloss and all useful answer variants."""
    text = clean_text(value)
    if not text:
        return "", []

    parts: list[str] = []
    for chunk in re.split(r"[;；]", text):
        depth = 0
        current = []
        for char in chunk:
            if char == "(":
                depth += 1
            elif char == ")" and depth:
                depth -= 1
            if char == "," and depth == 0:
                parts.append("".join(current))
                current = []
            else:
                current.append(char)
        parts.append("".join(current))

    variants: list[str] = []
    seen = set()
    for part in parts:
        part = re.sub(r"\s+", " ", part).strip(" .")
        if not part:
            continue
        lowered = part.lower()
        if lowered.startswith(("prefix:", "suffix:", "counter for", "particle:", "auxiliary")):
            continue
        without_paren = re.sub(r"\s*\([^)]*\)\s*", " ", part).strip()
        for candidate in (part, without_paren):
            candidate = candidate.strip(" ,.;:")
            if candidate and candidate.lower() not in seen:
                seen.add(candidate.lower())
                variants.append(candidate)
        for inner in re.findall(r"\(([^)]*)\)", part):
            for candidate in re.split(r"[,;]", inner):
                candidate = candidate.strip(" ,.;:")
                if candidate and candidate.lower() not in seen:
                    seen.add(candidate.lower())
                    variants.append(candidate)

    if not variants:
        return text, [text]
    return variants[0], variants


def romanize(text: str) -> str:
    if "ん" in text:
        parts = text.split("ん")
        output = [romanize(parts[0])]
        for index in range(1, len(parts)):
            right = romanize(parts[index])
            output.append("n")
            if right and right[0] in "aeiouy":
                output.append("'")
            output.append(right)
        return "".join(output)
    result = kakasi().convert(text)
    value = "".join(item.get("hepburn", "") for item in result)
    value = value.replace(" ", "").replace("　", "")
    return value


SMALL_TO_FULL = {
    "ぁ": "あ", "ぃ": "い", "ぅ": "う", "ぇ": "え", "ぉ": "お",
    "ゃ": "や", "ゅ": "ゆ", "ょ": "よ", "っ": "つ",
}
VOWEL_KANA = {"a": "あ", "i": "い", "u": "う", "e": "え", "o": "お"}


def long_vowel_aliases(text: str) -> list[str]:
    hira = "".join(item.get("hira", "") for item in kakasi().convert(text))
    out = []
    for char in hira:
        if char == "ー":
            previous = out[-1] if out else ""
            vowel = ""
            if previous:
                converted = kakasi().convert(previous)
                hepburn = converted[0].get("hepburn", "") if converted else ""
                if hepburn and hepburn[-1] in VOWEL_KANA:
                    vowel = VOWEL_KANA[hepburn[-1]]
            out.append(vowel or "ー")
        else:
            out.append(char)
    base = "".join(out)
    expanded = "".join(SMALL_TO_FULL.get(char, char) for char in out)
    result = []
    for value in (base, expanded):
        if value and value != text and value not in result:
            result.append(value)
    return result


def normalize_kana(value: str) -> str:
    value = (value or "").replace(" ", "").replace("　", "")
    value = re.sub(r"[。、！？]+$", "", value)
    output = []
    for char in value:
        code = ord(char)
        if 0x30A1 <= code <= 0x30F6:
            code -= 0x60
        output.append(chr(code))
    return "".join(output)


def lua_romaji_aliases(words: list[dict]) -> dict[str, str]:
    input_path = DATA / "_romaji_in.json"
    output_path = DATA / "_romaji_out.json"
    payload = {word["id"]: word["romaji"] for word in words}
    input_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
    script = ROOT / "tools" / "_romaji_check.lua"
    script.write_text(
        "\n".join(
            [
                "package.path = './?.lua;./?/init.lua;' .. package.path",
                "local json = require('lib.json')",
                "local Romaji = require('src.romaji')",
                "local input = assert(io.open(arg[1], 'rb'))",
                "local data = json.decode(input:read('*a'))",
                "input:close()",
                "local output = {}",
                "for id, value in pairs(data) do",
                "    local converted = Romaji.toKana(value, true)",
                "    output[id] = converted",
                "end",
                "local out = assert(io.open(arg[2], 'wb'))",
                "out:write(json.encode(output))",
                "out:close()",
            ]
        ),
        encoding="utf-8",
    )
    try:
        subprocess.run(
            ["lua", str(script), str(input_path), str(output_path)],
            cwd=ROOT,
            check=True,
            capture_output=True,
            text=True,
        )
    except (OSError, subprocess.CalledProcessError):
        return {}
    finally:
        input_path.unlink(missing_ok=True)
    if not output_path.exists():
        return {}
    result = json.loads(output_path.read_text(encoding="utf-8"))
    output_path.unlink(missing_ok=True)
    script.unlink(missing_ok=True)
    return result


def slugify(value: str) -> str:
    value = value.lower()
    value = re.sub(r"[^a-z0-9]+", "", value)
    return value or "word"


def lua_string(value: str) -> str:
    value = value or ""
    value = value.replace("\\", "\\\\").replace('"', '\\"')
    value = value.replace("\n", "\\n").replace("\r", "\\r")
    return f'"{value}"'


def lua_table(values: list[str], indent: str = "        ") -> str:
    if not values:
        return "{}"
    inner = ", ".join(lua_string(value) for value in values)
    return "{ " + inner + " }"


def format_word(word: dict) -> str:
    lines = ["    {"]
    order = [
        "id",
        "jlpt",
        "rank",
        "kana",
        "kanji",
        "kanjiAdvanced",
        "romaji",
        "english",
        "englishAliases",
        "kanaAliases",
        "category",
        "pos",
        "example",
    ]
    for key in order:
        if key not in word:
            continue
        value = word[key]
        if value is None or value == "" or value == []:
            continue
        if key == "example":
            lines.append("        example = {")
            lines.append(f"            jp = {lua_string(value.get('jp', ''))},")
            lines.append(f"            en = {lua_string(value.get('en', ''))},")
            lines.append("        },")
        elif isinstance(value, bool):
            lines.append(f"        {key} = {'true' if value else 'false'},")
        elif isinstance(value, int):
            lines.append(f"        {key} = {value},")
        elif isinstance(value, list):
            lines.append(f"        {key} = {lua_table(value)},")
        else:
            lines.append(f"        {key} = {lua_string(str(value))},")
    lines.append("    },")
    return "\n".join(lines)


def load_legacy() -> tuple[list[dict], dict[str, list[str]]]:
    words = json.loads((DATA / "legacy-words.json").read_text(encoding="utf-8"))
    packs = json.loads((DATA / "legacy-packs.json").read_text(encoding="utf-8"))["packs"]
    by_pack = {pack["id"]: list(pack["wordIds"]) for pack in packs}
    return words, by_pack


def has_phrase(text: str, phrases) -> bool:
    for phrase in phrases:
        if re.search(r"(?<![A-Za-z])" + re.escape(phrase) + r"(?![A-Za-z])", text):
            return True
    return False


def classify(primary: str, grammar: str) -> tuple[str, str]:
    """Return a display category and a simple part of speech."""
    lower = (primary or "").lower().strip()
    g = (grammar or "").lower()
    pos = "noun"

    if "verb" in g:
        pos = "verb"
        category = "verbs"
    elif "adjective" in g:
        pos = "adjective"
        category = "adjectives"
    elif "adverb" in g:
        pos = "adverb"
        category = "adverbs"
    elif "conjunction" in g or "interjection" in g or "expression" in g:
        pos = "expression"
        category = "expressions"
    elif "pronoun" in g:
        pos = "pronoun"
        category = "pronouns"
    elif "numeric" in g or "number" in g:
        category = "numbers"
    elif has_phrase(lower, GREETING_WORDS) or lower in ("yes", "no"):
        category = "greetings"
        pos = "expression"
    elif has_phrase(lower, FAMILY_WORDS):
        category = "family"
    elif has_phrase(lower, FOOD_WORDS):
        category = "food"
    elif has_phrase(lower, TIME_WORDS):
        category = "time"
    elif has_phrase(lower, PLACE_WORDS):
        category = "places"
    elif has_phrase(lower, BODY_WORDS):
        category = "body"
    elif has_phrase(lower, COLOR_WORDS):
        category = "colors"
    elif has_phrase(lower, NATURE_WORDS):
        category = "nature"
    elif lower in NUMBER_WORDS or (has_phrase(lower, NUMBER_WORDS) and "'" not in lower):
        category = "numbers"
    else:
        category = "general"

    if lower.startswith("to "):
        pos = "verb"
        category = "verbs"
    elif lower in ADJECTIVE_WORDS:
        pos = "adjective"
        if category == "general":
            category = "adjectives"
    return category, pos


def make_example(word: dict) -> dict | None:
    """Fallback example when the Anki note has no sentence."""
    if word.get("jlpt") not in ("N5", "N4"):
        return None
    primary = (word.get("english") or "").strip()
    lower = primary.lower()
    jp_word = word.get("kanji") or word.get("kana") or ""
    if not jp_word or not primary:
        return None

    if word.get("category") == "greetings":
        return {"jp": jp_word + "。", "en": primary[0].upper() + primary[1:] + "."}
    if word.get("category") == "food":
        return {"jp": jp_word + "が好きです。", "en": "I like " + lower + "."}
    if word.get("category") == "places":
        return {"jp": jp_word + "に行きます。", "en": "I go to " + lower + "."}
    if word.get("category") == "body":
        return {"jp": jp_word + "が痛いです。", "en": "My " + lower + " hurts."}
    if word.get("category") == "colors":
        return {"jp": jp_word + "が好きです。", "en": "I like " + lower + "."}
    if word.get("pos") == "verb":
        safe_verbs = {
            "eat", "drink", "read", "write", "go", "come", "see", "watch",
            "hear", "listen", "speak", "talk", "walk", "run", "study", "work",
            "play", "sleep", "wake up", "buy", "sell", "make", "use", "open",
            "close", "wait", "meet", "help", "learn", "teach", "sing", "dance",
            "cook", "wash", "clean", "sit", "stand", "travel", "return",
            "enter", "leave", "start", "finish", "call", "ask", "answer",
            "think", "know", "understand", "remember", "forget", "like",
            "love", "want", "need", "give", "take", "receive", "send",
            "carry", "put", "cut", "draw", "paint", "swim", "fly", "ride",
            "drive", "turn", "change", "continue", "stop", "live", "laugh",
            "cry", "smile",
        }
        if lower.startswith("to ") and lower[3:] in safe_verbs:
            verb = lower[3:]
            return {"jp": "毎日" + jp_word + "。", "en": "I " + verb + " every day."}
    if word.get("pos") == "adjective" and lower in ADJECTIVE_WORDS:
        return {"jp": "とても" + jp_word + "です。", "en": "It is very " + lower + "."}
    return None


def legacy_record(legacy: dict, rank: int) -> dict:
    word = {
        "id": legacy["id"],
        "jlpt": "N5",
        "rank": rank,
        "kana": legacy.get("kana", ""),
        "romaji": legacy.get("romaji", ""),
        "english": legacy.get("english", ""),
        "englishAliases": [legacy.get("english", "")],
        "category": legacy.get("category", "general"),
        "pos": legacy.get("pos", "word"),
    }
    if legacy.get("kanji"):
        word["kanji"] = legacy["kanji"]
    if legacy.get("kanjiAdvanced"):
        word["kanjiAdvanced"] = True
    if legacy.get("kanaAliases"):
        word["kanaAliases"] = legacy["kanaAliases"]
    if legacy.get("example"):
        word["example"] = legacy["example"]
    return word


def balanced_chunks(items: list, max_size: int = DECK_SIZE) -> list[list]:
    """Split items into full-ish decks; the last deck is never a tiny leftover."""
    if not items:
        return []
    count = (len(items) + max_size - 1) // max_size
    base, extra = divmod(len(items), count)
    chunks = []
    cursor = 0
    for index in range(count):
        size = base + (1 if index < extra else 0)
        chunks.append(items[cursor:cursor + size])
        cursor += size
    return chunks


def main() -> None:
    source = json.loads((DATA / "anki-jlpt-vocab.json").read_text(encoding="utf-8"))
    legacy_words, legacy_packs = load_legacy()
    legacy_by_id = {word["id"]: word for word in legacy_words}

    legacy_keys = set()
    for legacy in legacy_words:
        legacy_kanji = legacy.get("kanji") or legacy.get("kana", "")
        legacy_keys.add((legacy_kanji, legacy.get("kana", "")))

    by_level: dict[str, list[dict]] = {level: [] for level in LEVELS}
    used_keys = set(legacy_keys)
    for entry in source:
        level = entry.get("level")
        if level not in by_level:
            continue
        expression = clean_text(entry.get("expression"))
        reading = clean_text(entry.get("reading"))
        if not expression or not reading or not has_kana(reading):
            continue
        if KANJI_RE.search(reading):
            continue
        kanji = expression if has_kanji(expression) else ""
        key = (kanji or reading, reading)
        if key in used_keys:
            continue
        used_keys.add(key)

        primary, aliases = clean_gloss(entry.get("definition"))
        if not primary:
            continue
        extra_primary, extra_aliases = clean_gloss(entry.get("additional"))
        if extra_primary and extra_primary not in aliases:
            aliases.append(extra_primary)
        for alias in extra_aliases:
            if alias not in aliases:
                aliases.append(alias)
        romaji = romanize(reading)
        if not romaji:
            continue

        grammar = clean_text(entry.get("grammar"))
        category, pos = classify(primary, grammar)

        word = {
            "source_index": entry.get("source_index", 0),
            "source": entry,
            "reading": reading,
            "kanji": kanji or None,
            "romaji": romaji,
            "english": primary,
            "englishAliases": aliases,
            "category": category,
            "pos": pos,
        }
        example_jp = clean_text(entry.get("example_jp"))
        example_en = clean_text(entry.get("example_en"))
        if example_jp and example_en and len(example_jp) <= 60:
            word["example"] = {"jp": example_jp, "en": example_en}
        by_level[level].append(word)

    for level in LEVELS:
        by_level[level].sort(key=lambda entry: entry["source_index"])

    final_by_level: dict[str, list[dict]] = {level: [] for level in LEVELS}
    id_counts: dict[str, int] = {}
    for legacy in legacy_words:
        id_counts[legacy["id"]] = 1

    def unique_id(base: str) -> str:
        value = slugify(base)
        count = id_counts.get(value, 0) + 1
        id_counts[value] = count
        if count > 1:
            value = f"{value}-{count}"
        return value

    def source_word(level: str, entry: dict, rank: int) -> dict:
        word_id = unique_id(entry["romaji"])
        word = {
            "id": word_id,
            "jlpt": level,
            "rank": rank,
            "kana": entry["reading"],
            "romaji": entry["romaji"],
            "english": entry["english"],
            "englishAliases": entry["englishAliases"],
            "category": entry["category"],
            "pos": entry["pos"],
        }
        if "ー" in entry["reading"]:
            aliases = long_vowel_aliases(entry["reading"])
            if aliases:
                word["kanaAliases"] = aliases
        if entry["kanji"]:
            word["kanji"] = entry["kanji"]
        example = entry.get("example") or make_example(word)
        if example:
            word["example"] = example
        return word

    source_words: dict[str, list[dict]] = {}
    for level in LEVELS:
        source_words[level] = [source_word(level, entry, index + 1)
            for index, entry in enumerate(by_level[level])]

    # The first three N5 decks keep the old P01/P02/P03 cards, then fill with
    # the most useful new N5 words. This preserves migration and test serials.
    n5_decks: list[list[str]] = []
    source_cursor = 0
    source_records = source_words["N5"]
    for pack_id in ("P01", "P02", "P03"):
        deck = []
        for word_id in legacy_packs.get(pack_id, []):
            if word_id in legacy_by_id and word_id not in deck:
                deck.append(word_id)
        while len(deck) < DECK_SIZE and source_cursor < len(source_records):
            deck.append(source_records[source_cursor]["id"])
            source_cursor += 1
        n5_decks.append(deck)
    remaining = source_records[source_cursor:]
    for chunk in balanced_chunks(remaining):
        n5_decks.append([word["id"] for word in chunk])

    n5_by_id = {word["id"]: word for word in source_records}
    for legacy in legacy_words:
        n5_by_id[legacy["id"]] = legacy_record(legacy, 0)
    n5_ordered: list[dict] = []
    seen_n5 = set()
    for deck in n5_decks:
        for word_id in deck:
            word = n5_by_id.get(word_id)
            if word and word_id not in seen_n5:
                seen_n5.add(word_id)
                n5_ordered.append(word)
    final_by_level["N5"] = n5_ordered
    for level in ("N4", "N3", "N2", "N1"):
        final_by_level[level] = list(source_words[level])

    for level in LEVELS:
        for index, word in enumerate(final_by_level[level]):
            word["rank"] = index + 1

    all_ids = [word["id"] for level in LEVELS for word in final_by_level[level]]
    assert len(all_ids) == len(set(all_ids)), "duplicate word ids"

    # Some loanwords use kana the game's self-contained converter does not
    # synthesize directly. Record the converted spelling as an accepted alias.
    converted = lua_romaji_aliases([word for level in LEVELS for word in final_by_level[level]])
    for level in LEVELS:
        for word in final_by_level[level]:
            typed = converted.get(word["id"])
            if typed and normalize_kana(typed) != normalize_kana(word["kana"]):
                aliases = word.setdefault("kanaAliases", [])
                if typed not in aliases:
                    aliases.append(typed)

    VOCAB.mkdir(parents=True, exist_ok=True)
    for level in LEVELS:
        path = VOCAB / f"{level.lower()}.lua"
        with path.open("w", encoding="utf-8", newline="\n") as handle:
            handle.write(f"-- Generated by tools/build_vocab.py. {len(final_by_level[level])} {level} words.\n")
            handle.write("return {\n")
            for word in final_by_level[level]:
                handle.write(format_word(word))
                handle.write("\n")
            handle.write("}\n")

    # Merchant decks. Decks are balanced so the last deck of a level is never a
    # tiny leftover; N5 keeps its three legacy starter decks intact.
    level_decks: dict[str, list[list[str]]] = {"N5": n5_decks}
    for level in ("N4", "N3", "N2", "N1"):
        level_decks[level] = balanced_chunks([word["id"] for word in final_by_level[level]])

    packs = []
    for level in LEVELS:
        for index, word_ids in enumerate(level_decks[level]):
            deck_number = index + 1
            if not word_ids:
                continue
            if level == "N5" and deck_number == 1:
                price = 0
            else:
                base = {"N5": 40, "N4": 110, "N3": 190, "N2": 300, "N1": 430}[level]
                price = base + index * 5
            packs.append(
                {
                    "id": f"{level}-{deck_number:02d}",
                    "jlpt": level,
                    "title": f"{level} · Deck {deck_number:02d}",
                    "subtitle": f"{len(word_ids)} words · {level}",
                    "serialPrefix": f"KG-{level}-{deck_number:02d}",
                    "price": price,
                    "accent": ACCENT[level],
                    "art": ART[level],
                    "wordIds": word_ids,
                }
            )

    with (OUT / "packs.lua").open("w", encoding="utf-8", newline="\n") as handle:
        handle.write(f"-- Generated by tools/build_vocab.py. {len(packs)} merchant decks.\n")
        handle.write("return {\n")
        for pack in packs:
            handle.write("    {\n")
            for key in ("id", "jlpt", "title", "subtitle", "serialPrefix"):
                handle.write(f"        {key} = {lua_string(pack[key])},\n")
            handle.write(f"        price = {pack['price']},\n")
            handle.write(f"        accent = {lua_string(pack['accent'])},\n")
            handle.write(f"        art = {lua_string(pack['art'])},\n")
            handle.write("        wordIds = {\n")
            ids = pack["wordIds"]
            for start in range(0, len(ids), 5):
                row = ", ".join(lua_string(value) for value in ids[start:start + 5])
                handle.write(f"            {row},\n")
            handle.write("        },\n")
            handle.write("    },\n")
        handle.write("}\n")

    with (OUT / "decks.lua").open("w", encoding="utf-8", newline="\n") as handle:
        handle.write("-- Generated by tools/build_vocab.py. Five JLPT collection decks.\n")
        handle.write("local Packs = require(\"src.data.packs\")\n\n")
        handle.write("local byLevel = {}\n")
        handle.write("for _, pack in ipairs(Packs) do\n")
        handle.write("    byLevel[pack.jlpt] = byLevel[pack.jlpt] or {}\n")
        handle.write("    for _, wordId in ipairs(pack.wordIds) do\n")
        handle.write("        table.insert(byLevel[pack.jlpt], wordId)\n")
        handle.write("    end\n")
        handle.write("end\n\n")
        handle.write("return {\n")
        titles = {
            "N5": ("Foundations", "Everyday N5 vocabulary"),
            "N4": ("Everyday", "Everyday N4 vocabulary"),
            "N3": ("Intermediate", "Intermediate N3 vocabulary"),
            "N2": ("Advanced", "Advanced N2 vocabulary"),
            "N1": ("Mastery", "Advanced N1 vocabulary"),
        }
        for level in LEVELS:
            title, subtitle = titles[level]
            handle.write("    {\n")
            handle.write(f"        id = {lua_string(level)},\n")
            handle.write(f"        title = {lua_string(title)},\n")
            handle.write(f"        subtitle = {lua_string(subtitle)},\n")
            handle.write(f"        accent = {lua_string(ACCENT[level])},\n")
            handle.write("        wordIds = byLevel[" + lua_string(level) + "] or {},\n")
            handle.write("    },\n")
        handle.write("}\n")

    total_words = sum(len(final_by_level[level]) for level in LEVELS)
    with (OUT / "words.lua").open("w", encoding="utf-8", newline="\n") as handle:
        handle.write(f"-- Generated by tools/build_vocab.py. {total_words} JLPT words.\n")
        handle.write("local words = {}\n")
        for level in LEVELS:
            handle.write(f"for _, word in ipairs(require(\"src.data.vocab.{level.lower()}\")) do\n")
            handle.write("    words[#words + 1] = word\n")
            handle.write("end\n")
        handle.write("\nreturn words\n")

    with (OUT / "booster_art.lua").open("w", encoding="utf-8", newline="\n") as handle:
        handle.write("-- Generated by tools/build_vocab.py. Shared pack art by JLPT level.\n")
        handle.write("local BoosterArt = {\n")
        handle.write("    PATHS = {\n")
        for level in LEVELS:
            handle.write(f"        {level} = \"assets/booster/{ART[level]}\",\n")
        handle.write("    },\n")
        handle.write("    FALLBACK = \"assets/images/farm/booster.png\",\n")
        handle.write("}\n\n")
        handle.write("function BoosterArt.pathFor(pack)\n")
        handle.write("    if not pack then\n")
        handle.write("        return BoosterArt.FALLBACK\n")
        handle.write("    end\n")
        handle.write("    return BoosterArt.PATHS[pack.jlpt] or BoosterArt.PATHS[pack.id] or BoosterArt.FALLBACK\n")
        handle.write("end\n\nreturn BoosterArt\n")

    print(f"words={total_words} packs={len(packs)}")
    for level in LEVELS:
        print(level, len(final_by_level[level]), "cards,", 
            (len(final_by_level[level]) + DECK_SIZE - 1) // DECK_SIZE, "decks")


if __name__ == "__main__":
    main()
