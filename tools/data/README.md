# Vocabulary source snapshots

## Current source: the supplied JLPT Anki deck

`anki-jlpt-vocab.json` is the pinned word list imported from:

```text
JLPT_N5_to_N1_Japanese_Vocabulary.apkg
```

The deck contains one note per word with the expression, English definition,
reading, grammar tags, additional definitions and an example sentence. The
import keeps the deck's N5–N1 level tags and its per-level order.

Current counts:

| Level | Words |
|---|---:|
| N5 | 667 |
| N4 | 630 |
| N3 | 1,646 |
| N2 | 1,737 |
| N1 | 3,052 |
| **Total** | **7,732** |

The game merges the 60 curated legacy cards into N5 and removes duplicate
source entries, which brings the playable collection to **7,734 cards**. The
first three N5 merchant decks keep the old P01/P02/P03 cards so existing saves
and card ids still migrate correctly.

The pinned snapshot in this folder is what `tools/build_vocab.py` reads; the standalone importer script is not included in this submission.

## Legacy snapshots

`legacy-words.json` and `legacy-packs.json` are the original 60 curated cards
and their P01/P02/P03 packs. They keep stable ids, examples, starter decks and
save migration.

`jlpt-style-vocab.json` is the previous LearnFromX/JMdict snapshot. It is kept
for reference and attribution, but the current build uses the Anki import.

## Rebuild the game data

After importing a deck:

```text
python tools/build_vocab.py
```

This writes `src/data/vocab/n5.lua` through `n1.lua`, the five collection decks,
the merchant packs and the shared booster art metadata.
