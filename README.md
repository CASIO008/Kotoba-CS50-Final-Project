# Kotoba Garden

**Demo video:** <https://youtu.be/Nglkh9EGe8U>

Kotoba Garden is a cozy Japanese learning game for English speakers. It combines a walkable farm, collectible word cards, a star-based review corridor and a focused watering session. The project was built as the final project for CS50x and runs on LÖVE 11.5 with Lua.

The game has four connected layers:

1. **Kana Academy** — learn hiragana and katakana with a clean character-only chart, a ten-square learning quiz, choosing or typing answers, click-to-hear kana, and a global light/dark UI theme.
2. **Farm Mode** — walk with your garden spirit, plant cards in a 6×6 farm, harvest mature trees and buy slots.
3. **Study Sessions** — focused word practice. Review Zone vocabulary opens the full-screen minimal review, while farm watering keeps the split-screen planting view. Both follow the light or dark study theme.
4. **Cards and merchant** — buy 50-card decks with sunlight, add every card straight to the collection and assign them to the farm.

The vocabulary game unlocks only after the player has learned both basic kana alphabets, so beginners are not thrown into kanji before they can read the syllabary. A player who already knows kana can skip the academy during onboarding.

<p align="center">
  <img src="docs/menu.png" alt="Kotoba Garden title screen" width="640">
</p>

## Motivation

Japanese learning apps often show vocabulary full of kanji before the learner can read hiragana or katakana. Kotoba Farm reverses that order: first the two kana alphabets, then words presented in kana, and only later the kanji reading.

The farm makes repetition tangible. A word begins as a seed, grows through sprout and sapling stages, and becomes a mature tree at ten stars. Instead of walking to each square and answering one question at a time, the player walks to the well and starts a focused watering session. The quiz appears on the right while the gardener walks through the farm on the left, watering each current plant. The farm is managed separately from the quiz: walking is for planting, harvesting and expanding; watering is for learning.

The card loop adds a collecting goal. Each word is a collectible card, the collection contains **7,734 curated JLPT N5–N1 words**, and the merchant sells 50-card decks and farm expansions for sunlight coins earned by practicing.

## How to play

### 1. Onboarding and kana

New Game opens on a quiet white screen with three paths, each with its supplied kana artwork as a small icon beside the label: **0** for starting from zero, **か** for knowing hiragana, and **ア** for knowing both scripts.

- **START FROM** — learn hiragana first, then katakana.
- **I KNOW HIRAGANA** — hiragana is marked as learned, the player starts with katakana, and the free 50-card starter deck is granted when the garden opens.
- **I KNOW HIRAGANA AND KATAKANA** — the academy is skipped, both scripts are marked complete, and the free 50-card starter deck is granted.

<p align="center">
  <img src="docs/onboarding.png" alt="Onboarding starting point selector" width="560">
</p>

The farm unlocks at **46/46 hiragana + 46/46 katakana**. Each kana has ten progress squares and is learned when the tenth square fills. Correct +1, wrong −1, with a floor of zero. Every answer advances automatically after half a second; a wrong answer gives the kana a subtle shake during that pause.

The academy keeps the interface deliberately quiet: one character-only grid with no boxes or panels, plain uppercase Hiragana/Katakana and Basic/Variants/Combinations titles, and a learned counter at the bottom. Unlearned kana stay faint and darken on hover; learned kana stay dark and fade on hover. Clicking a character plays its recorded pronunciation; the large **Learn** button starts a full-alphabet session in the same minimal, full-screen review layout used by vocabulary review, following the gojūon family order (a, i, u, e, o; ka, ki, ku, ke, ko; …). Like the planting corridor, the session keeps seven kana active and promotes a new one only when an active kana is learned, continuing until every kana in the selected script and tab is learned — including variants and combinations. Once a tab is fully learned, a review session covers every kana in it instead of stopping after a small batch. Each prompt shows the current kana's ten squares above it, and every answer flows straight into the next kana. Variants and combinations unlock after both basic alphabets are complete. Kana sessions support both choosing and typing, including live romaji-to-kana conversion and a Japanese IME. The settings page switches every interface element between the light (white surfaces, black text) and dark (black surfaces, white text) themes while keeping the artwork in colour.

<p align="center">
  <img src="docs/kana-home.png" alt="Kana Academy chart" width="455">
  <img src="docs/kana-quiz.png" alt="Kana quiz" width="455">
</p>

<p align="center">
  <img src="docs/kana-typing-dark.png" alt="Kana typing practice with the dark theme" width="455">
</p>

### 2. Farm Mode

<p align="center">
  <img src="docs/farm.png" alt="Farm Mode" width="640">
</p>

The farm is a **6×6 grid of 36 slots**. Nine **2×2 canteiros** group the slots visually.

- The player starts with **7 unlocked slots**.
- New slots are bought **one by one** directly on the map: a locked slot shows **`(+)`** and its price.
- Buying a slot through the merchant expansion modal transforms it into a plantable position.
- The maximum is **36 slots**.
- The slot price grows with the player level and the number of slots already owned.

The gardener walks with **WASD/arrows**, interacts with **E**, and can also click a distant slot, the well, the merchant or the book to walk there automatically. Standing on a planted plot shows its current word in a black-and-white tag above the plant. The top-left arrow returns to the title screen. The top bar shows the remaining watering-can water, streak, sunlight and farm level.

On the title screen, **↑/↓ (or W/S)** moves the selection and **Enter/Space** confirms it. The same arrows move between buttons inside the confirmation dialogs, including the farm info and slot-purchase prompts.

Actions:

- empty slot → plant a card from the hand;
- growing slot → start the same word review as the well, using the water left in the can;
- mature tree → harvest the tree;
- well → refill the watering can and start a global watering session;
- merchant → buy level-appropriate card decks, or practice for a deck when the next one is out of reach;
- book → card decks, statistics, settings and the character color.

### 3. Canteiros

The nine 2×2 canteiros group the slots visually, but they no longer define a local review. There is no separate Plantbed window. Sowing is handled by the fanned hand, and clicking any growing plot starts the same seven-word review as the well, using every growing word on the farm. The top of the watering screen shows the active plants and their progress.

Water is limited: the can does not refill on its own, and the well is the only place that fills it.

### 4. Watering Session

<p align="center">
  <img src="docs/watering.png" alt="Watering session" width="455">
  <img src="docs/watering-dark.png" alt="Dark watering session" width="455">
</p>

<p align="center">
  <img src="docs/watering-feedback.png" alt="Watering feedback" width="455">
</p>

The session is split into two sides:

- **left:** a mini-farm with the gardener walking to the current plant, watering it and showing water droplets and star changes;
- **right:** a clean quiz panel.

Each question follows the current plant stage:

| Plant stage | Stars (10 target) | Choosing mode | Typing mode |
|---|---:|---|---|
| Seed + Sprout | 0–4 | Word in kana; English choices | Type the English meaning |
| Sapling | 5–7 | Kanji with small furigana above; English choices | Type the English meaning |
| Young Tree | 8–9 | Kanji without furigana; kana choices | Type the kana reading |
| Mature Tree | 10 | Learned word; leaves the corridor | — |

The kana field accepts romaji converted live (`gakkou` → `がっこう`) and direct Japanese IME input. The Japanese example sentence appears only after the answer in every stage, so it never reveals the reading. Every answer advances automatically after a short feedback pause, so there is no Continue button to click.

The watering can starts with **10 water**. Each question consumes one water. When the can empties, the session ends and returns to the farm, and the player must walk to the well to refill it before watering again. The well always fills the can to its current capacity. The can can be upgraded with sunlight to hold 15, 20, 25 or 30 water, which changes how many questions fit between visits to the well.

The session runs until the corridor is empty (all active words learned), the player presses **End session**, or the can runs out. Water left in the can is kept when a session is ended early, and the well is the only way to fill it back up.

The book can be opened from the watering HUD with the book icon, or with **B** when the quiz is not in typing mode. The session pauses while the book is open. Returning to the farm resumes the gardener at the position where they left, and the walk speed is **25% faster** than before.

### 5. Review corridor: 7 words

The active review window has up to **7 words**:

- with 1 planted word, the corridor has 1;
- with 2–7 planted words, the corridor grows to 7;
- with more planted words, the rest wait in the reserve.

Only when a word reaches **10/10** does it leave the corridor and a reserve word enter. The corridor stays at seven while words remain.

Each word has a persistent `priority`:

- **correct:** +1 star, priority −1;
- **wrong:** −1 star (never below 0), priority +1;
- words with higher priority are selected first;
- ties use lower stars and older `lastWatered`;
- the selector avoids repeating the same word immediately when another option exists.

At **10/10** the word is learned, leaves the corridor and becomes a mature tree. It does not go back below ten in this version; a wrong review only affects words still being learned. The mature tree must be harvested by the player.

### 6. Harvest popup

When a word reaches 10/10, a small **Collect** bubble appears above the tree. The player clicks it to harvest. The tree gives **10 sunlight**, the card is marked harvested, and the slot becomes empty. In automatic planting mode the next card enters immediately; in manual mode the slot waits for a choice.

### 7. Cards, decks and sunlight

<p align="center">
  <img src="docs/shop.png" alt="Sunlight Market" width="455">
  <img src="docs/book-home.png" alt="Book home" width="455">
</p>

<p align="center">
  <img src="docs/book-cards.png" alt="Cards page and card preview" width="455">
  <img src="docs/book-settings.png" alt="Book settings including the music toggle" width="455">
</p>

<p align="center">
  <img src="docs/card-back.png" alt="Card back" width="400">
</p>

Every word is a card. The collection contains **7,734 words** imported from the supplied JLPT Anki deck, organised by its N5–N1 level tags and sold in balanced merchant decks of about 50 cards:

| Level | Cards | Merchant decks | First offer |
|---|---:|---:|---|
| **N5 — Foundations** | 677 | 14 | N5-01 is free after the kana gate |
| **N4 — Everyday** | 630 | 13 | Paid |
| **N3 — Intermediate** | 1,641 | 33 | Paid |
| **N2 — Advanced** | 1,734 | 35 | Paid |
| **N1 — Mastery** | 3,052 | 62 | Paid |
| **Total** | **7,734** | **157** | |

Buying a deck is immediate and has no opening animation. The merchant closes, all its cards enter the collection, and a toast points to the book's **Cards** page. The cards are available right away in the fanned hand at the bottom of the screen when planting; planting still happens during the farm loop or at a session boundary, not automatically by default. The front of each card shows the kana and the word; curated cards also show their example sentence on the back, with the card word highlighted, grammatical particles in their own colors, and the English translation.

The Sunlight Market rotates **three unowned decks** at a time. The first two slots prefer the level the player is currently learning and the third prefers the next level, so an N5 learner sees N5 and N4 decks — never N1. Owned decks disappear completely from the merchant; there is no **OWNED** card to click. Unaffordable decks show how much more sunlight is needed and shake if clicked. A separate **Test with the Merchant** line appears below the decks once the player has learned a first word and cannot afford the next eligible deck. There is no close button: click the dimmed field outside to leave.

The collection is grouped into five JLPT decks: **N5 Foundations**, **N4 Everyday**, **N3 Intermediate**, **N2 Advanced** and **N1 Mastery**. Each deck is a slot on the book's card page and shows its full imported word count. The deck view shows both owned cards and hidden slots, so the collection has a visible completion goal. The single card frame used by both faces lives at `assets/images/cards/card.png`.

#### The book

The book opens on a two-page spread built from the new brown book art. The left page offers **Cards** and **Statistics** while the right page shows the mascot and the **Settings** gear, with a house button in the top-right corner that closes the book. Clicking the mascot opens a character picker popup; the arrows beside it still cycle the five colors quickly. The cards page uses the N5-N1 deck tabs: the right arrow advances through the decks and disappears at N1, while the left arrow goes back one deck and returns to the book home from N5. Every page change plays the six exported page-turn frames (reversed when moving left). Hovering a card previews its word, example sentence and translation on the left page without a click; clicking a word in the Review Zone search still opens the flip viewer. The settings spread mirrors the reference layout: romaji, sound effects, kanji display, planting and answer mode on the left page; theme, font, window size, fullscreen, music and reset progress on the right. Sound effects and music have separate switches, so the background music can be turned off without silencing the game feedback. Kanji display toggles only between hidden and showing kanji at 50% of the target. The Statistics page shows the player's learned words per JLPT level as a pie chart on the left page and a bar chart on the right page.

#### Merchant practice challenge

The Sunlight Market offers **Test with the Merchant** only after the player has **learned their first word** and **cannot afford the next eligible unowned deck**. The test remains available even while cards or plants are still in progress, so a broke player always has a way back into the collection. It is deliberately hard:

- **35 word prompts** drawn from the player's current JLPT band and one level above, and only from words the player actually owns. A small collection repeats familiar words instead of introducing unseen vocabulary; a full collection supplies 35 unique prompts.
- Each prompt shows the Japanese **kanji only**, with no furigana and no multiple-choice answers.
- The player answers with the **kana reading** (romaji is converted live and a Japanese IME works) **or the English translation**.
- **30 of 35 correct** answers earn the next eligible unowned deck for free.

The challenge now starts directly in the same minimal full-screen review layout as vocabulary study. There is no intro or result screen: finishing returns to the farm with a short toast, and a successful run adds the reward deck to the collection. The offer disappears once every eligible reward deck is owned.

<p align="center">
  <img src="docs/challenge-quiz.png" alt="Merchant practice challenge" width="455">
  <img src="docs/challenge-feedback.png" alt="Merchant challenge feedback" width="455">
</p>

### 8. Planting mode

<p align="center">
  <img src="docs/sow-deck.png" alt="Cards to sow hand" width="560">
</p>

- **Planting mode:** Manual by default. Walk onto an empty plot to open the fanned **cards to sow** hand at the bottom of the screen; hovering lifts a card and clicking plants it. The remaining cards close ranks and the hand disappears once the plot has a plant. Hands show seven cards at a time; the side arrows or the mouse wheel page through larger collections. Auto can be enabled in the Farm info panel or Settings and plants the next card after a slot is freed.
- **Limited water:** Every question consumes one water from the can. The well refills it; there is no per-slot irrigation or unlimited-water upgrade. Clicking a growing plot or interacting with the well opens the same seven-word review, so the well is a refill stop and the review entry point.
- **Global UI theme:** the light theme renders interface surfaces in white with black text; the dark theme renders them in black with white text. Artwork, card illustrations, the title painting and the farm scene keep their original colours. Review Zone vocabulary and kana study use the full-screen minimal review, while the farm watering session keeps its split-screen planting view; sessions return directly to the farm without a completion screen.
- **Window and display:** the game opens at 960×540, remembers its size, position and fullscreen state in `window.json`, and the Settings page lets you choose a window size from 800×450 to 1600×900 or switch to fullscreen.
- **Japanese practice font:** styles Japanese study text only — the watering prompt, furigana, kana choices, kana typed answers and the kana in kana practice. English instructions, English choices, English typed answers and UI labels always use Noto Sans JP; choosing a practice font never changes the English side of a question.
- **Character style:** click the book-home mascot to open the color picker, or use the triangle arrows to cycle the five colors (green, blue, pink, red or yellow) and see the change live. Idle and running in all four directions use the rendered frame animations from `assets/rig`; side movement is mirrored for the opposite direction, and the book previews keep the original static body. Facial expressions react automatically to gameplay — correct and wrong answers, rewards and blocked actions — and return to idle on their own. There is no expression keybind.

Auto planting stays available, but the watering can is the limit: a learned word becomes a mature tree that must be harvested by the player, and a session ends when the water runs out. The next review needs a trip back to the well.

<p align="center">
  <img src="docs/study-fullscreen.png" alt="Full-screen word study" width="455">
  <img src="docs/study-dark.png" alt="Dark study page" width="455">
</p>

<p align="center">
  <img src="docs/grammar-notes.png" alt="Grammar sentence practice" width="455">
  <img src="docs/grammar-feedback.png" alt="Grammar answer feedback" width="455">
</p>

### 9. Review Zone

<p align="center">
  <img src="docs/review.png" alt="Review Zone and word search" width="560">
</p>

The Review Zone has:

- **Kana Review** — basic hiragana and katakana plus the unlocked variants and combinations; a session runs until every kana in the selected script and tab is learned, or reviews the complete tab once everything is learned;
- **Vocabulary Review** — opens the full-screen minimal review only for words that have already been harvested; the set repeats indefinitely after the last word, and the card opens no session when there are no harvested words;
- **Grammar Review** — a sentence-based practice session for eight patterns, presented in the same minimal full-screen layout as kana practice. Each prompt is a natural Japanese sentence with one missing blank, and the answer is always only a grammatical particle or short grammar ending (never a whole vocabulary word), so the review stays focused on grammar rather than kanji recall. Choosing and typing modes are supported, and every answer reveals the translation and a short explanation;
- **Word search** - type kanji, kana, romaji or English. Results are ranked by closeness, and each row shows its match confidence. Exact kanji/kana/romaji/English matches show **100%**; typos such as `watre` still find `water`. Click a result to open its card, then click the card to flip between the front and back.

### 10. Messages

Blocked actions use one quiet modal in the same visual language as the New Game confirmation: a dark scrim, plain white words and a single **OK** button. This covers examples such as an unaffordable merchant deck, an empty watering can, an unreachable interaction and a missing review word list. Reward and progress messages remain lightweight text strips at the top of the farm.

<p align="center">
  <img src="docs/alert.png" alt="Simple alert popup" width="455">
</p>

## Progression and economy

### Sunlight

- +1 sunlight for a correct answer while a word is still being learned;
- +5 for learning a word;
- +10 for harvesting a mature tree.

Reviewing already-harvested words is practice only: it does not award extra sunlight, so the endless vocabulary review cannot be used to farm currency.

Sunlight buys card decks, farm slots and watering-can upgrades.

### Level and slot prices

- XP: +1 per correct answer, +10 per learned word, +5 per harvest, +5 per new slot.
- Level: `1 + floor(xp / 100)`.
- Slot price: `30 + 15 × unlocked_slots + 20 × (level − 1)`.

The next slot price is shown in the farm info panel and in the merchant expansion modal.

## Controls

| Action | Input |
| --- | --- |
| Walk | **WASD** / arrow keys |
| Interact with nearby object | **E** |
| Open book | **B**, or the book icon (also during watering; use the icon while typing) |
| Open merchant | **M**, or the bag icon |
| Open Review Zone | **V**, or the review icon |
| Open Cards page | **C** |
| Return to menu | **Esc** |
| Plant / harvest / water | Walk onto an empty plot and pick a card from the hand; click a growing plot or the well to start the seven-word review; click a mature tree to harvest |
| Water the whole farm | Walk to the well and press **E**, or click the well; the can refills first |
| Book pages | Click Cards, Statistics or Settings; use the cards-page arrows or **←** / **→** to move through N5–N1 |
| Kana sound | Click a kana on the Kana Academy chart |
| Kana session | Click **Learn** on the Kana Academy chart |
| Card detail | Hover a card in the grid to show its word and example on the left page |
| Quiz answer | Click, press **1–4**, or type in typing mode |
| Final-stage kana answer | Type **romaji** or use the Japanese **IME**; **Enter** checks |
| Practice challenge answer | Type the kana reading or the English meaning; **Enter** checks |
| Grammar practice answer | Click, press **1–4**, or type the missing form and press **Enter** |
| Quiz continue | Automatic after the answer (**Enter** or **Space** skips the pause) |
| Screenshot (development) | **F12** |

## Architecture

```text
project/
├── main.lua                    -- LÖVE callbacks, canvas and input routing
├── conf.lua                    -- window configuration
├── run.bat                     -- Windows launcher
├── README.md
├── docs/                       -- screenshots used in this README
├── assets/fonts/               -- Noto Sans JP, Barge Black, practice fonts and licenses
├── assets/audio/kana/          -- one pronunciation clip per kana card
├── assets/audio/sfx/           -- click, confirm, wrong and sow sound effects
├── assets/audio/music/         -- looping background music (Breath of Silence, Welcome Groove)
├── assets/images/              -- lobby, leaf, farm, booster, gear and card-icon artwork
├── assets/rig/animations/      -- pre-generated idle and run atlases used at runtime
├── assets/booster/             -- numeric pack artwork used by the market
├── lib/json.lua                -- save JSON encoder/decoder
├── tools/build_vocab.py         -- builds the imported JLPT data and merchant decks
├── tools/requirements.txt       -- Python dependency for the vocabulary builder
├── tools/data/                  -- pinned vocabulary source snapshots
├── src/
│   ├── state.lua               -- screen manager
│   ├── window_settings.lua     -- saved window size, position and fullscreen
│   ├── theme.lua               -- palette, fonts, icons, trees, backgrounds
│   ├── practice_fonts.lua      -- Japanese-only practice font list
│   ├── util.lua                -- dates, UTF-8, clamping, shuffle
│   ├── audio.lua               -- sound effects, kana clips and background music
│   ├── save.lua                -- v5 save schema and migration
│   ├── srs.lua                 -- star/Leitner helpers for kana and words
│   ├── kana.lua                -- kana progress, gate, queues and questions
│   ├── cards.lua               -- packs, decks, serials and collection
│   ├── merchant_challenge.lua  -- test availability, bilingual answers and 35-word builder
│   ├── study_question.lua      -- shared word question builder
│   ├── farm.lua                -- 6×6 slots, planting, harvest, well water, prices
│   ├── review_corridor.lua     -- corridor 7, reserve, priority and stars
│   ├── character.lua           -- gardener movement and drawing state
│   ├── character_style.lua     -- mascot color palette and expression assets
│   ├── mood.lua                -- automatic facial expression state
│   ├── dictionary.lua          -- vocabulary/grammar validation
│   ├── word_search.lua         -- fuzzy word search and match confidence
│   ├── display.lua             -- kana/kanji display rules
│   ├── study_stage.lua         -- kana → furigana → kanji quiz progression
│   ├── romaji.lua              -- romaji-to-hiragana conversion
│   ├── data/
│   │   ├── words.lua           -- loader for the 7,734-word collection
│   │   ├── vocab/              -- generated N5–N1 word files
│   │   ├── grammar.lua         -- 8 grammar notes with particle/form exercises
│   │   ├── kana.lua            -- basic, variant and combination kana
│   │   ├── packs.lua           -- 157 level-gated merchant decks
│   │   ├── rig_animations.lua  -- generated idle/run atlas metadata
│   │   ├── booster_art.lua     -- market deck-art mapping by JLPT level
│   │   ├── decks.lua           -- N5–N1 deck grouping
│   │   ├── particles.lua       -- grammatical particle colors
│   │   ├── card_icons.lua      -- legacy card symbols kept for future art
│   │   └── card_examples.lua   -- card-back sentence markup
│   ├── states/
│   │   ├── menu.lua            -- title screen and routing
│   │   ├── onboarding.lua      -- kana knowledge choice
│   │   ├── kana_home.lua       -- character-only kana grids and learned counter
│   │   ├── kana_quiz.lua       -- minimal full-screen kana practice (choosing/typing)
│   │   ├── farm.lua            -- walkable farm mode
│   │   ├── merchant_challenge.lua -- 35-word kanji-to-kana fallback test
│   │   ├── study_fullscreen.lua -- endless full-screen word review
│   │   ├── grammar_quiz.lua   -- sentence-based grammar practice
│   │   ├── grammar_notes.lua  -- compatibility alias for the grammar quiz
│   │   └── watering.lua        -- split-screen planting-style session
│   └── ui/
│       ├── widgets.lua         -- buttons, glass panels, pills, toggles
│       ├── farm_art.lua        -- layered farm scene, plots, frame animations and sprites
│       ├── leaves.lua          -- image-based falling leaves for the lobby
│       ├── book.lua            -- book home, decks, card detail, statistics and settings
│       ├── card_view.lua       -- card front/back and flip renderer
│       ├── particle_text.lua   -- highlighted word and colored particle text
│       ├── review_style.lua    -- shared light/dark study layout and review cards
│       ├── alert.lua           -- simple New Game-style modal for blocked actions
│       ├── shop.lua            -- Sunlight Market rotating decks
│       └── review.lua          -- Review Zone and word search
└── tests/
    ├── run.lua                 -- Lua 5.4 unit test runner
    ├── integration.lua         -- LÖVE integration checks
    ├── smoke.lua               -- visual smoke runner and screenshot capture
    └── test_*.lua              -- 15 unit test suites
```

The character animation atlases live in `assets/rig/animations/` and are read through
`src/data/rig_animations.lua`. They are included pre-generated in this submission.

## Save data

The save is version 5 and lives at:

```text
%APPDATA%\LOVE\kotoba-garden\save.json
```

It stores:

- sunlight, level, XP, streak and study days;
- onboarding and kana progress;
- owned merchant decks and card serials;
- 36 farm slots, canteiro positions, remaining can water and planting mode;
- per-word stars, priority, `lastWatered`, learned state and counters;
- settings for romaji, sound effects, music, kanji mode, answer mode, practice font and the global light/dark theme;
- JLPT deck grouping derived from owned cards;
- the merchant rotation counter;
- the selected mascot color;
- the vocabulary version used to re-fill owned decks when the imported word list changes.

Version 1–4 saves are migrated to v5 automatically. Legacy P01–P03 packs and their cards are mapped to the current N5 starter decks, version 2 gardens are distributed into the first available farm slots, the old flat garden is cleared, and stars are preserved. The legacy onboarding path keeps the farm accessible while offering Kana Academy in the Review Zone. When the vocabulary snapshot changes, cards for words that no longer exist are pruned, owned decks are re-filled with their current members, and progress for surviving words is kept.

Corrupt JSON is backed up as `save_corrupt.json.bak` and a fresh save is created.

## Kanji protection

`src/display.lua` centralizes the display rule:

- **hidden** — kana only;
- **after half** — default; kana first, kanji at 50% of the target;
- **always** — kanji always visible (supported by `src/display.lua`; the settings toggle cycles between hidden and after half).

The rule is used by the farm, card details, card backs and the collection viewer. The watering quiz follows its own stage progression instead: kana at Seed/Sprout, furigana at Sapling, and kanji with kana answers at Young Tree. Eight uncommon but recognizable forms — such as 今日は, 有難う and 林檎 — are tagged `kanjiAdvanced` in the word data for the future kanji-level system.

## Testing

Unit tests (Lua 5.4):

```text
lua tests/run.lua
```

LÖVE integration checks:

```text
love . --integration
```

Visual smoke walkthrough (it starts from a fresh save, so it replaces `save.json` in the LÖVE save directory):

```text
love . --smoke
```

The unit suites cover SRS/star transitions, dictionary validation, the 7,734-word/157-deck integrity, particle colors and card-back markup, kana progress, farm slots and prices, corridor priority/reserve behavior, kanji display rules, the three study stages, merchant level gating and rotation, bilingual answer acceptance and word selection, romaji conversion, grammar sentence exercises, generated rig animation atlases and JSON. The integration and smoke runners cover save v5 round-trips, legacy farm migration, the kana gate, farming, watering, the Review Zone, the book, the Sunlight Market and the merchant practice challenge.

## Design decisions

- **Farm and quiz are separate modes.** Walking is for management; the well session is for focused review without clicking across the map.
- **The corridor is seven words.** It keeps a manageable active window while a larger reserve waits; learned words are replaced immediately.
- **Stars are ±1.** A mistake can reduce progress, with a floor at zero, making review honest without becoming punishing.
- **One word, three formats.** The same word moves from kana to furigana to kanji, so recognition grows together with the plant.
- **Seven-slot start.** The farm begins with seven plantable slots and grows to 36, one purchase at a time, with a visible 6×6 layout.
- **Water is limited.** The can only holds what the well gave it, and an empty can ends the session until the player walks back to refill.
- **One review, entered from the well or a plant.** Clicking a growing plot opens the same seven-word review as the well; the 2×2 canteiros no longer create local quartet sessions.
- **Manual planting by default.** Card choice stays meaningful and the player decides when to spend water and seeds.
- **Cards use stable identities.** A card is a functional object with an internal identity, progress, a front and a back. The internal serial keys stay in the save data but are not printed on the cards.
- **Merchant decks are level-gated.** The 7,734 words are split into 157 balanced decks of about 50 cards. An N5 learner is offered N5 and N4 decks; owned decks leave the merchant rotation entirely.
- **Particles have stable colors.** A shared palette in `src/data/particles.lua` keeps は, が, を, に, で and the rest visually consistent across every card back.
- **Kana is always full-screen.** The character chart and its quiz use the same quiet, full-screen language as vocabulary review, while farm watering keeps its planting-style split view.
- **Farm upgrades live on the map.** There is no separate Plantbed window: the map handles sowing, harvesting and the well refill directly.

## Known limitations and future work

This version supports one language pair (Japanese → English), one save, a 7,734-word collection, no online service and no trading. It contains all five JLPT decks with their imported word counts and 8 grammar patterns with sentence exercises. Kana cards use bundled pronunciation clips; word and sentence audio are still future work. Kana answers accept romaji or a Japanese IME installed on the operating system; the game does not install the IME itself.

Future work could add word and sentence pronunciation audio, trading between saves, writing exercises, more watering-can tiers, daily sunlight yields, additional language pairs, and per-kanji furigana alignment.

## Credits

- Built with [LÖVE](https://love2d.org/) 11.5 and Lua.
- Japanese font: **Noto Sans JP**, licensed under the SIL Open Font License. The license is in `assets/fonts/OFL.txt`.
- Practice fonts: **Yusei Magic**, **Zen Maru Gothic**, **Yomogi** and **DotGothic16**, licensed under the SIL Open Font License. The license texts are in `assets/fonts/practice/credits/`.
- Kana pronunciation clips were generated for the project with **gTTS** (Google Text-to-Speech).
- Background music: **Breath of Silence** and **Welcome Groove**, played in a loop during play.
- Vocabulary, readings, grammar tags and example sentences: the supplied **JLPT_N5_to_N1_Japanese_Vocabulary.apkg** Anki deck (Core Japanese Vocabulary). The import snapshot lives in `tools/data/anki-jlpt-vocab.json`.
- The previous vocabulary snapshot, kept for reference, is the **JLPT Vocabulary List by LearnFromX** (https://learnfromx.com/jlpt-vocabulary-list), CC BY-SA 4.0, based on Jonathan Waller's JLPT lists and **JMdict** by the Electronic Dictionary Research and Development Group.
- HUD display font: **Barge Black** by Typodermic, used for the farm counters. The license is in `assets/fonts/Barge-EULA.pdf`.
- The star/repetition and card/deck ideas were informed by earlier personal projects; this implementation is original.
- Created as the final project for CS50x.
