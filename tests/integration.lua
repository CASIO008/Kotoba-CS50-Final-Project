-- Integration checks that need the LÖVE runtime.
-- Run with: love . --integration

local Save = require("src.save")
local SRS = require("src.srs")
local Kana = require("src.kana")
local Cards = require("src.cards")
local FarmModel = require("src.farm")
local Challenge = require("src.merchant_challenge")
local Onboarding = require("src.states.onboarding")
local FarmState = require("src.states.farm")
local FarmArt = require("src.ui.farm_art")
local Watering = require("src.states.watering")
local StudyFullscreen = require("src.states.study_fullscreen")
local GrammarQuiz = require("src.states.grammar_quiz")
local KanaHome = require("src.states.kana_home")
local KanaQuiz = require("src.states.kana_quiz")
local Menu = require("src.states.menu")
local Book = require("src.ui.book")
local Review = require("src.ui.review")
local Shop = require("src.ui.shop")
local Alert = require("src.ui.alert")
local Theme = require("src.theme")
local State = require("src.state")
local Util = require("src.util")

local Integration = {}

local function baseFarm(save)
    save.onboarding.done = true
    save.onboarding.gardenUnlocked = true
    save.onboarding.kanaPath = "test"
    Kana.markAllKnown(save)
    Cards.ensure(save)
    Cards.grantPack(save, Cards.STARTER_DECK)
    FarmModel.ensure(save)
end

local function gakkouFarm()
    local save = Save.new()
    baseFarm(save)
    Cards.grantPack(save, "N5-02")
    FarmModel.plantSlot(save, 1, Cards.serialFor("N5-02", 14))
    return save
end

local function expandedFarm()
    local save = Save.new()
    save.sunlight = 2000
    baseFarm(save)
    for index = 2, 9 do
        FarmModel.buySlot(save, index)
    end
    local cards = Cards.ownedList(save, "all")
    for index = 1, 9 do
        if cards[index] then
            FarmModel.plantSlot(save, index, cards[index].card.serial)
        end
    end
    return save
end

local function harvestWords(save, count)
    local harvested = {}
    for _, entry in ipairs(Cards.ownedList(save, "unplanted")) do
        entry.card.harvested = true
        local progress = Cards.ensureProgress(save, entry.card.wordId)
        progress.stars = progress.target or 10
        progress.learned = true
        harvested[#harvested + 1] = entry.card.wordId
        if #harvested >= (count or 1) then
            break
        end
    end
    Cards.invalidate(save)
    return harvested
end

function Integration.run()
    local originalSave = love.filesystem.read(Save.FILE)
    local results = {}
    local failed = 0

    local function check(name, callback)
        local ok, message = xpcall(callback, debug.traceback)
        if ok then
            results[#results + 1] = "PASS  " .. name
        else
            results[#results + 1] = "FAIL  " .. name .. " — " .. tostring(message)
            failed = failed + 1
        end
    end

    local function restore()
        if originalSave then
            love.filesystem.write(Save.FILE, originalSave)
        else
            love.filesystem.remove(Save.FILE)
        end
    end

    check("save v5 round trip", function()
        local save = expandedFarm()
        save.sunlight = 321
        save.xp = 240
        save.level = FarmModel.levelForXp(240)
        save.farm.canCapacity = 15
        save.farm.water = 7
        save.farm.plantingMode = "auto"
        save.farm.slots[1].irrigation = true -- legacy data must be purged
        save.farm.sprinklers = { [1] = true } -- legacy data must be purged
        save.settings.characterColor = "blue"
        save.settings.answerMode = "typing"
        save.settings.practiceFont = "yusei"
        save.settings.studyBackground = "dark"
        local progress = FarmModel.progressForSlot(save, 2)
        progress.stars = 4
        progress.priority = 3
        progress.lastWatered = 1234
        assert(Save.write(save), "save write failed")

        local loaded = Save.load()
        assert(loaded.version == 5, "save version is 5")
        assert(loaded.sunlight == 321, "sunlight did not survive")
        assert(loaded.farm.canCapacity == 15, "can capacity did not survive")
        assert(loaded.farm.water == 7, "remaining water did not survive")
        assert(loaded.farm.plantingMode == "auto", "planting mode did not survive")
        assert(loaded.farm.slots[1].irrigation == nil, "per-slot irrigation is removed from old saves")
        assert(loaded.farm.sprinklers == nil, "sprinkler installations are removed from old saves")
        assert(#loaded.farm.slots == 36, "36 slots did not survive")
        assert(loaded.settings.characterColor == "blue", "character color did not survive")
        assert(loaded.settings.answerMode == "typing", "answer mode did not survive")
        assert(loaded.settings.practiceFont == "yusei", "practice font did not survive")
        assert(loaded.settings.studyLayout == nil, "study layout setting is removed")
        assert(loaded.settings.studyBackground == "dark", "study background did not survive")
        local loadedProgress = FarmModel.progressForSlot(loaded, 2)
        assert(loadedProgress.stars == 4, "stars did not survive")
        assert(loadedProgress.priority == 3, "priority did not survive")
        assert(loadedProgress.lastWatered == 1234, "lastWatered did not survive")
    end)

    check("character color normalization", function()
        local save = Save.new()
        assert(save.settings.characterColor == "green", "green is the default color")
        save.settings.characterColor = "neon"
        Save.normalize(save)
        assert(save.settings.characterColor == "green", "invalid colors fall back to green")
        save.settings.characterColor = "pinky"
        Save.normalize(save)
        assert(save.settings.characterColor == "pinky", "valid colors are kept")
    end)

    check("character color arrow click", function()
        local save = Save.new()
        Book:open(save, {})
        assert(Book.page == "home", "book opens on the home spread")
        Book:mousepressed(998, 435, 1)
        assert(save.settings.characterColor == "blue", "the right arrow selects blue")
        Book:mousepressed(726, 542, 1)
        assert(save.settings.characterColor == "green", "the left arrow returns to green")
        Book:close()
    end)

    check("character popup picker", function()
        local save = Save.new()
        Book:open(save, {})
        Book:mousepressed(865, 460, 1)
        assert(Book.charPopup, "clicking the mascot opens the character popup")
        Book:mousepressed(526, 360, 1)
        assert(save.settings.characterColor == "blue", "choosing a color in the popup applies it")
        assert(not Book.charPopup, "the popup closes after choosing")
        Book:close()
    end)

    check("book statistics page", function()
        local save = Save.new()
        Book:open(save, {})
        Book:mousepressed(420, 480, 1)
        assert(Book.page == "stats", "clicking Statistics opens its page")
        Book:keypressed("left")
        assert(Book.page == "home", "the back arrow returns to the book home")
        Book:close()
    end)

    check("menu arrow selection", function()
        local save = Save.new()
        Menu:enter(save)
        assert(Menu.selected == 1, "new game is selected first")
        Menu:keypressed("down")
        assert(Menu.selected == 3, "disabled Continue is skipped")
        Menu:keypressed("up")
        assert(Menu.selected == 1, "up returns to the first button")
        Menu:keypressed("down")
        Menu:keypressed("return")
        assert(Menu.modal == "howto", "Enter opens the selected modal")
        Menu:keypressed("return")
        assert(Menu.modal == nil, "Enter closes the how-to modal")

        save.sunlight = 25
        Menu:enter(save)
        Menu:activate("new")
        assert(Menu.modal == "newgame", "new game asks for confirmation")
        local newGameButtons = Menu:modalButtons()
        assert(newGameButtons[1].label == "No", "the prompt offers No first")
        assert(newGameButtons[2].label == "Yes", "the prompt offers Yes second")
        assert(Menu.modalSelected == 1, "No is selected by default")
        Menu:keypressed("down")
        assert(Menu.modalSelected == 2, "down selects Yes")
        Menu:keypressed("up")
        assert(Menu.modalSelected == 1, "up selects No")
        Menu:keypressed("escape")
        assert(Menu.modal == nil, "escape closes the modal")
    end)

    check("v2 garden migrates to 6x6 farm", function()
        local save = Save.new()
        save.version = 2
        save.onboarding.done = true
        save.onboarding.gardenUnlocked = true
        Kana.markAllKnown(save)
        Cards.ensure(save)
        Cards.grantPack(save, Cards.STARTER_DECK)
        local serials = {}
        for index = 1, 9 do
            serials[#serials + 1] = Cards.serialFor(Cards.STARTER_DECK, index)
        end
        save.garden = serials
        save.farm = nil
        local normalized = Save.normalize(save)
        FarmModel.ensure(normalized)
        assert(FarmModel.plantedCount(normalized) == 9, "old garden cards are planted")
        assert(#normalized.garden == 0, "old garden is cleared")
        assert(FarmModel.unlockedCount(normalized) >= 9, "slots are unlocked for old cards")
    end)

    check("v4 P01-P03 cards migrate to the new decks", function()
        local save = Save.new()
        save.version = 4
        save.needsDeckMigration = true
        save.packs = { P01 = { owned = true } }
        save.cards = {
            ["KG-P01-001"] = {
                serial = "KG-P01-001",
                wordId = "ohayou",
                packId = "P01",
                acquiredAt = 1,
                harvested = false,
            },
        }
        save.farm.slots[1] = { serial = "KG-P01-001" }
        Cards.ensure(save)
        Cards.ensureProgress(save, "ohayou").stars = 3
        FarmModel.ensure(save)

        assert(not save.packs.P01, "the old pack id is removed")
        assert(Cards.isOwned(save, Cards.STARTER_DECK), "P01 becomes the starter deck")
        assert(Cards.ownedCount(save) == 50, "the starter deck is completed with the new cards")
        local card = Cards.cardForWord(save, "ohayou")
        assert(card and card.serial == Cards.serialFor(Cards.STARTER_DECK, 1),
            "the old card keeps its word and receives a new serial")
        assert(save.farm.slots[1].serial == card.serial, "the planted slot follows the new serial")
        assert(save.progress.ohayou.stars == 3, "stars survive the migration")
    end)

    check("kana gate and onboarding both-known", function()
        local save = Save.new()
        Kana.ensure(save)
        Kana.markScriptKnown(save, "hiragana")
        assert(not Kana.isComplete(save), "hiragana alone does not complete the gate")
        Kana.markScriptKnown(save, "katakana")
        assert(Kana.isComplete(save), "both scripts complete the gate")

        local save2 = Save.new()
        Onboarding:enter(save2)
        Onboarding:choose("both")
        assert(save2.onboarding.done, "both-known onboarding completes")
        assert(save2.onboarding.gardenUnlocked, "both-known unlocks the farm")
        assert(Kana.isComplete(save2), "both scripts are marked known")
        assert(Cards.isOwned(save2, Cards.STARTER_DECK), "both-known grants the starter pack")
        assert(save2.farm.plantingMode == "manual", "manual planting is the default")
    end)

    check("slot purchase, planting, harvest and auto mode", function()
        local save = Save.new()
        save.sunlight = 600
        baseFarm(save)
        assert(FarmModel.unlockedCount(save) == FarmModel.STARTING_SLOTS,
            "farm starts with seven slots")
        local nextSlot = FarmModel.STARTING_SLOTS + 1
        assert(FarmModel.buySlot(save, nextSlot), "the first locked slot can be bought")
        assert(FarmModel.slot(save, nextSlot).unlocked, "the purchased slot is unlocked")

        local card = Cards.serialFor(Cards.STARTER_DECK, 1)
        assert(FarmModel.plantSlot(save, 1, card) == 1, "card plants in slot 1")
        local progress = FarmModel.progressForSlot(save, 1)
        for _ = 1, 10 do
            SRS.grade(progress, true, os.time(), 10)
        end
        assert(FarmModel.isMature(save, 1), "ten stars mature the tree")
        local before = save.sunlight
        local harvested = FarmModel.harvestSlot(save, 1)
        assert(harvested and harvested.serial == card, "harvest returns the card")
        assert(save.sunlight == before + FarmModel.HARVEST_SUNLIGHT, "harvest awards sunlight")
        assert(not save.farm.slots[1].serial, "slot is empty after harvest")

        save.farm.plantingMode = "auto"
        local autoCard = FarmModel.autoPlantSlot(save, 1)
        assert(autoCard, "auto mode plants a new card")
        assert(save.farm.slots[1].serial == autoCard.serial, "auto-planted card is in the slot")
    end)

    check("farm collision blocks scenery while plants deflect softly", function()
        local save = expandedFarm()
        FarmState:enter(save, {})
        assert(FarmState:isBlocked(640, 160), "top interface bar blocks movement")
        assert(FarmState:isBlocked(60, 400), "wall left band blocks movement")
        assert(FarmState:isBlocked(400, 680), "wall bottom band blocks movement")
        assert(FarmState:isBlocked(1000, 550), "pond blocks movement")
        assert(FarmState:isBlocked(1152, 382), "well blocks movement")
        assert(FarmState:isBlocked(950, 330), "shop blocks movement")
        assert(FarmState:isBlocked(900, 335), "merchant blocks movement")
        assert(FarmState:isBlocked(1100, 660), "corner trees block movement")
        assert(not FarmState:isBlocked(133, 243), "planted seed is a soft collider")
        assert(not FarmState:isBlocked(700, 407), "the wall opening is walkable")
        assert(not FarmState:isBlocked(400, 400), "empty field ground is walkable")

        FarmState.character.x, FarmState.character.y = 133, 243
        FarmState:slideAroundPlants(1 / 60, 1, 0)
        assert(FarmState.character.x ~= 133 or FarmState.character.y ~= 243,
            "plants gently push the gardener away")
    end)

    check("farm identifies the planted plot under the gardener", function()
        local save = expandedFarm()
        FarmState:enter(save, {})
        FarmState.character.x, FarmState.character.y = 133, 227
        assert(FarmState:slotUnderCharacter() == 1, "standing on slot 1 selects its plant")
        FarmState.character.x, FarmState.character.y = 700, 407
        assert(FarmState:slotUnderCharacter() == nil, "the wall opening is not a planted plot")
    end)

    check("growing plot opens the well review and the well refills the can", function()
        local save = Save.new()
        save.sunlight = 2000
        baseFarm(save)
        Cards.grantPack(save, "N5-01")
        FarmModel.plantSlot(save, 1, Cards.serialFor("N5-01", 1))
        FarmModel.plantSlot(save, 2, Cards.serialFor("N5-01", 2))
        FarmModel.refillCan(save)
        State.switch(FarmState, save, {})

        -- Clicking a growing plot no longer opens a local quartet: it starts
        -- the same seven-word review as the well.
        FarmState:handleSlot(1)
        assert(State.current == Watering, "a growing plot starts the well review")
        assert(Watering.corridor.size == 7, "the plant review uses the seven-word corridor")
        assert(#Watering.corridor:items() == 2, "every growing word joins the review")
        Watering:leave()

        save.farm.water = 0
        State.switch(FarmState, save, {})
        assert(FarmModel.waterLevel(save) == 0, "the empty can survives entering the farm")
        FarmState:handleSlot(1)
        assert(State.current == FarmState, "an empty can blocks the plant review")
        assert(Alert.isOpen and Alert.message:find("well"),
            "the empty can points the player to the well")
        Alert:close()

        FarmState:startWellSession()
        assert(save.farm.water == save.farm.canCapacity, "the well refills the can")
        assert(State.current == Watering, "the well starts the well review")
        assert(Watering.water == save.farm.canCapacity, "the session starts with the refilled can")
        Watering:leave()
    end)

    check("sow deck opens on an empty plot and plants the lifted card", function()
        local save = expandedFarm()
        local empty = FarmModel.slot(save, 10)
        empty.unlocked = true
        FarmState:enter(save, {})
        FarmState.character.x, FarmState.character.y = 445, 360
        FarmState.mx, FarmState.my = -100, -100

        -- Clicking the empty plot walks the gardener onto it, which opens the
        -- hand instead of the old planting popup.
        FarmState:mousepressed(445, 306, 1)
        for _ = 1, 60 do
            FarmState:update(1 / 60)
        end
        assert(FarmState:emptySlotUnderCharacter() == 10, "the gardener walks onto the empty plot")
        assert(FarmState.sowDeck, "standing on an empty plot opens the sow deck")
        assert(FarmState.sowDeck.slotIndex == 10, "the deck remembers which plot will receive the card")
        assert(#FarmState.sowDeck.cards > 0, "unplanted cards form the fanned hand")

        local target = FarmState.sowDeck.cards[#FarmState.sowDeck.cards]
        FarmState:mousemoved(target.x, target.y)
        for _ = 1, 12 do
            FarmState:update(1 / 60)
        end

        -- Optional visual capture for design review. Run the integration suite
        -- with KOTOBA_CAPTURE=1 to write sow_preview.png to the save folder.
        if os.getenv("KOTOBA_CAPTURE") == "1" then
            local canvas = love.graphics.newCanvas(1280, 720)
            love.graphics.setCanvas(canvas)
            love.graphics.clear(0.08, 0.20, 0.10, 1)
            FarmState.toasts = {}
            FarmState:draw()
            love.graphics.setCanvas()
            canvas:newImageData():encode("png", "sow_preview.png")
        end

        -- Paging keeps large collections reachable from the fanned hand.
        for _ = 1, 10 do
            FarmState:mousepressed(886, 468, 1)
            for _ = 1, 10 do
                FarmState:update(1 / 60)
            end
        end
        assert(FarmState.sowDeck.offset == #FarmState.sowDeck.all - 6,
            "the right arrow pages to the last group of cards")

        target = FarmState.sowDeck.cards[#FarmState.sowDeck.cards]
        FarmState:mousemoved(target.x, target.y)
        for _ = 1, 12 do
            FarmState:update(1 / 60)
        end

        local hovered = FarmState.sowDeck.hoverSerial
        assert(hovered, "hovering a fanned card lifts it")
        local before = #FarmModel.unplantedCards(save)
        FarmState:mousepressed(target.x, target.y, 1)
        assert(empty.serial == hovered, "clicking the lifted card plants it")
        assert(#FarmModel.unplantedCards(save) == before - 1, "the planted card leaves the hand")
        assert(FarmState.sowDeck.closing, "the hand closes while the rest rearrange")
        FarmState:update(1)
        assert(FarmState.sowDeck == nil, "the deck is gone once the plot has a plant")

        -- A planted plot stays quiet: no fanned hand over an existing plant.
        FarmModel.slot(save, 11).unlocked = true
        FarmState.character.x, FarmState.character.y = 549, 306
        for _ = 1, 20 do
            FarmState:update(1 / 60)
        end
        assert(FarmState.sowDeck, "another empty plot opens the hand again")
        FarmState.character.x, FarmState.character.y = 133, 227
        for _ = 1, 20 do
            FarmState:update(1 / 60)
        end
        assert(FarmState.sowDeck == nil, "standing on a planted plot shows no hand")
    end)

    check("farm movement obeys collisions and the wall opening", function()
        local save = expandedFarm()
        FarmState:enter(save, {})
        local originalIsDown = love.keyboard.isDown
        local pressed = {}
        love.keyboard.isDown = function(...)
            for _, key in ipairs({ ... }) do
                if pressed[key] then
                    return true
                end
            end
            return false
        end

        FarmState.character.x, FarmState.character.y = 700, 407
        pressed = { up = true }
        for _ = 1, 180 do
            FarmState:update(1 / 60)
        end
        assert(FarmState.character.y > 363, "the upper wall pillar blocks upward movement")
        assert(FarmState.character.y < 407, "the character moves inside the opening")

        FarmState.character.x, FarmState.character.y = 800, 407
        pressed = { left = true }
        for _ = 1, 180 do
            FarmState:update(1 / 60)
        end
        assert(FarmState.character.x < 700, "the wall opening lets the character enter the field")

        FarmState.character.x, FarmState.character.y = 400, 300
        pressed = { up = true }
        for _ = 1, 180 do
            FarmState:update(1 / 60)
        end
        love.keyboard.isDown = originalIsDown
        assert(FarmState.character.y > 196, "the top interface bar keeps the character on the map")
    end)

    check("can upgrade and refill", function()
        local save = Save.new()
        save.sunlight = 600
        baseFarm(save)
        save.farm.water = 3
        local beforeCapacity = save.farm.canCapacity
        local upgrade, errorMessage = FarmModel.buyCanUpgrade(save)
        assert(upgrade and not errorMessage, "can upgrade succeeds")
        assert(save.farm.canCapacity == upgrade.capacity and save.farm.canCapacity > beforeCapacity, "can capacity increases")
        assert(save.farm.water == 3, "an upgraded can keeps the remaining water")

        FarmModel.refillCan(save)
        assert(save.farm.water == save.farm.canCapacity, "the well refills the can")
        FarmModel.useWater(save, 2)
        assert(save.farm.water == save.farm.canCapacity - 2, "questions consume the can")
    end)

    check("corridor keeps seven words and replaces learned words", function()
        local save = expandedFarm()
        for index = 1, 9 do
            local progress = FarmModel.progressForSlot(save, index)
            if progress then
                progress.stars = 0
                progress.priority = 0
                progress.lastWatered = index
            end
        end
        local pool = FarmModel.sessionPool(save)
        local corridorModule = require("src.review_corridor")
        local corridor = corridorModule.new(pool, 7, 100)
        assert(corridor:remainingCount() == 7, "corridor starts with seven")
        assert(corridor:reserveCount() == 2, "two words are in reserve")
        local current = corridor:next()
        current.progress.stars = 9
        corridor.current = current
        local result = corridor:answer(true, 200)
        assert(result.learned, "tenth star learns the word")
        assert(corridor:remainingCount() == 7, "learned word is replaced")
        assert(corridor:reserveCount() == 1, "reserve shrinks")
    end)

    check("watering stars and the limited can", function()
        local save = Save.new()
        baseFarm(save)
        Cards.grantPack(save, "N5-01")
        FarmModel.plantSlot(save, 1, Cards.serialFor("N5-01", 1))
        local progress = FarmModel.progressForSlot(save, 1)
        progress.stars = 0
        progress.priority = 0
        progress.lastWatered = 0
        Watering:enter(save, { refilled = true })
        Watering.phase = "quiz"
        Watering.openingTimer = 0
        local beforeWater = Watering.water
        Watering:answer(Watering.question.correctIndex)
        assert(progress.stars == 1, "correct answer adds a star")
        assert(progress.priority == 0, "correct answer does not raise priority")
        assert(Watering.water == beforeWater - 1, "every question consumes one water")
        assert(save.farm.water == Watering.water, "water is saved between questions")
        Watering:update(0.5)
        assert(Watering.answered, "answer feedback stays on screen briefly")
        Watering:update(0.6)
        assert(not Watering.answered, "watering advances automatically after the answer")

        -- The last water drop ends the session and sends the player back to
        -- the farm, where the well is the only refill point.
        Watering.water = 1
        save.farm.water = 1
        Watering:answer(Watering.question.correctIndex)
        assert(Watering.water == 0, "the can can be emptied")
        Watering:advance()
        assert(Watering.phase == "done", "an empty can ends the session")
        assert(State.current == FarmState, "the game returns to the farm when the can is empty")
        assert(save.farm.water == 0, "the empty can stays empty")
        assert(FarmState.toasts[1] and FarmState.toasts[1].text:find("well"),
            "the farm points the player back to the well")
    end)

    check("watering wrong answer and learning", function()
        local save = Save.new()
        baseFarm(save)
        Cards.grantPack(save, "N5-01")
        FarmModel.plantSlot(save, 1, Cards.serialFor("N5-01", 1))
        local progress = FarmModel.progressForSlot(save, 1)
        progress.stars = 1
        progress.priority = 0
        Watering:enter(save, { refilled = true })
        Watering.phase = "quiz"
        local wrong = (Watering.question.correctIndex % 4) + 1
        Watering:answer(wrong)
        assert(progress.stars == 0, "wrong answer subtracts one star")
        assert(progress.priority == 1, "wrong answer raises priority")

        progress.stars = 9
        progress.priority = 0
        Watering:enter(save, { refilled = true })
        Watering.phase = "quiz"
        Watering:answer(Watering.question.correctIndex)
        assert(progress.stars == 10, "correct answer reaches 10 stars")
        assert(progress.learned, "ten stars mark the word learned")
        Watering:advance()
        assert(Watering.phase == "done", "session ends normally")
        assert(State.current == FarmState, "the game returns to the farm after watering")
    end)

    check("practice fonts load", function()
        local PracticeFonts = require("src.practice_fonts")
        for _, font in ipairs(PracticeFonts.FONTS) do
            if not font.optional then
                local ok, loaded = pcall(love.graphics.newFont, font.path, 18)
                assert(ok and loaded, "font loads: " .. font.id)
            end
        end
        assert(PracticeFonts.next("noto") ~= nil, "the font cycle returns a valid font")
    end)

    check("typing answer mode", function()
        local save = Save.new()
        baseFarm(save)
        FarmModel.plantSlot(save, 1, Cards.serialFor(Cards.STARTER_DECK, 2))
        save.settings.answerMode = "typing"
        Watering:enter(save, { mode = "well" })
        Watering.phase = "quiz"
        Watering.openingTimer = 0
        assert(Watering.answerMode == "typing", "typing mode is read from settings")

        local progress = FarmModel.progressForSlot(save, 1)
        local before = progress.stars
        Watering:textinput("Hello")
        assert(Watering.typedAnswer == "Hello", "typed characters reach the answer field")
        Watering:textinput("がっこう")
        assert(Watering.typedAnswer == "Hello", "Japanese IME text is ignored in English stages")
        Watering:submitTyping()
        assert(Watering.answered, "typing answer is graded")
        assert(Watering.lastCorrect, "case-insensitive English answer is accepted")
        assert(progress.stars == before + 1, "typing a correct answer adds a star")
    end)

    check("watering stage formats", function()
        local save = gakkouFarm()
        local progress = FarmModel.progressForSlot(save, 1)

        progress.stars = 4
        Watering:enter(save, { mode = "well" })
        Watering.phase = "quiz"
        Watering.openingTimer = 0
        assert(Watering.question.stage == 1, "four stars use the kana stage")
        assert(Watering.question.prompt.kind == "kana", "stage one shows kana")
        assert(Watering.question.optionKind == "english", "stage one choices are English")
        assert(Watering.question.sentence == "学校は駅の近くです。", "the Japanese example is attached")
        assert(not Watering:shouldShowSentence(), "stage one hides the example before answering")
        Watering:answer(Watering.question.correctIndex)
        assert(Watering:shouldShowSentence(), "stage one reveals the example after answering")
        assert(progress.stars == 5, "stage one answer adds a star")

        progress.stars = 5
        Watering:enter(save, { mode = "well" })
        Watering.phase = "quiz"
        Watering.openingTimer = 0
        assert(Watering.question.stage == 2, "five stars use the furigana stage")
        assert(Watering.question.prompt.kind == "furigana", "stage two shows furigana")
        assert(Watering.question.prompt.ruby == "がっこう", "furigana carries the reading")
        assert(Watering.question.optionKind == "english", "stage two choices are English")
        assert(not Watering:shouldShowSentence(), "stage two hides the example before answering")
        Watering:answer(Watering.question.correctIndex)
        assert(Watering:shouldShowSentence(), "stage two reveals the example after answering")
        assert(progress.stars == 6, "stage two answer adds a star")

        progress.stars = 8
        Watering:enter(save, { mode = "well" })
        Watering.phase = "quiz"
        Watering.openingTimer = 0
        assert(Watering.question.stage == 3, "eight stars use the kanji stage")
        assert(Watering.question.prompt.kind == "kanji", "stage three shows kanji only")
        assert(Watering.question.prompt.text == "学校", "stage three prompts with the kanji form")
        assert(Watering.question.optionKind == "kana", "stage three choices are kana")
        assert(Watering.question.inputKind == "kana", "stage three typing is kana")
        assert(not Watering:shouldShowSentence(), "stage three hides the sentence before answering")
        local foundReading = false
        for _, option in ipairs(Watering.question.options) do
            if option.kana == "がっこう" then
                foundReading = true
                break
            end
        end
        assert(foundReading, "the kana reading is one of the choices")
        Watering:answer(Watering.question.correctIndex)
        assert(progress.stars == 9, "stage three answer adds a star")
        assert(Watering:shouldShowSentence(), "stage three reveals the sentence after answering")
    end)

    check("watering kana typing", function()
        local save = gakkouFarm()
        local progress = FarmModel.progressForSlot(save, 1)
        progress.stars = 8
        save.settings.answerMode = "typing"

        Watering:enter(save, { mode = "well" })
        Watering.phase = "quiz"
        Watering.openingTimer = 0
        assert(Watering.question.inputKind == "kana", "the final stage accepts kana")
        Watering:textinput("gakkou")
        assert(Watering.typedAnswer == "がっこう", "romaji is converted in the answer field")
        Watering:submitTyping()
        assert(Watering.lastCorrect, "romaji typing is accepted")
        assert(progress.stars == 9, "romaji typing adds a star")

        progress.stars = 8
        Watering:enter(save, { mode = "well" })
        Watering.phase = "quiz"
        Watering.openingTimer = 0
        Watering:textediting("がっこ")
        assert(Watering.imeComposition == "がっこ", "IME composition reaches the answer field")
        Watering:textinput("がっこう")
        assert(Watering.imeComposition == "", "committed IME text clears the composition")
        Watering:submitTyping()
        assert(Watering.lastCorrect, "direct Japanese IME text is accepted")
        assert(progress.stars == 9, "IME typing adds a star")
    end)

    check("watering romaji aliases", function()
        local save = Save.new()
        baseFarm(save)
        FarmModel.plantSlot(save, 1, Cards.serialFor(Cards.STARTER_DECK, 2))
        local progress = FarmModel.progressForSlot(save, 1)
        progress.stars = 8
        save.settings.answerMode = "typing"
        Watering:enter(save, { mode = "well" })
        Watering.phase = "quiz"
        Watering.openingTimer = 0
        Watering:textinput("konnichiwa")
        Watering:submitTyping()
        assert(Watering.lastCorrect, "the konnichiwa kana alias is accepted")
        assert(progress.stars == 9, "alias typing adds a star")
    end)

    check("watering book access", function()
        local save = Save.new()
        baseFarm(save)
        FarmModel.plantSlot(save, 1, Cards.serialFor(Cards.STARTER_DECK, 1))
        Watering:enter(save, { mode = "well" })
        Watering.phase = "quiz"
        Watering.openingTimer = 0

        Watering:openBook(1)
        assert(Book.isOpen, "the book opens from the watering session")
        Watering:keypressed("escape")
        assert(not Book.isOpen, "escape closes the book and returns to watering")
        assert(Watering.phase == "quiz", "the watering session remains active")

        Watering:mousepressed(1160, 50, 1)
        assert(Book.isOpen, "the HUD book icon opens the book")
        Watering:keypressed("b")
        assert(not Book.isOpen, "B closes the book")

        Watering:keypressed("b")
        assert(Book.isOpen, "B opens the book in choosing mode")
        Watering:keypressed("escape")
        assert(not Book.isOpen, "escape closes the book again")
    end)

    check("farm resumes position after watering", function()
        local save = expandedFarm()
        FarmState:enter(save, {})
        FarmState.character.x, FarmState.character.y = 640, 440
        FarmState.character.direction = "left"
        FarmState:leave()
        FarmState:enter(save, { resumePosition = true })
        assert(FarmState.character.x == 640 and FarmState.character.y == 440, "the gardener resumes the saved position")
        assert(FarmState.character.direction == "left", "the gardener keeps the saved direction")

        FarmState:enter(save, {})
        assert(FarmState.character.x == 724 and FarmState.character.y == 407, "a fresh farm entry still uses the center")
    end)

    check("book pages and settings", function()
        local save = expandedFarm()
        Book:open(save, {})
        assert(Book.isOpen, "book opens")
        assert(Book.page == "home", "book opens on the home spread")
        Book:mousepressed(860, 234, 1)
        assert(Book.page == "settings", "the gear opens the settings page")
        Book:setTab(4)
        assert(Book.tab == 4 and Book.page == "cards", "cards page opens")
        assert(Book.deckId == "N5", "N5 is the first deck")
        Book:mousepressed(340, 198, 1)
        assert(Book.deckId == "N4", "clicking the N4 tab selects the N4 deck")
        Book:setTab(5)
        assert(Book.page == "settings", "settings page opens")

        local kanjiMode = save.settings.kanji
        Book:mousepressed(350, 348, 1)
        assert(save.settings.kanji ~= kanjiMode and save.settings.kanji == "hidden",
            "kanji display toggles to hidden")
        Book:mousepressed(350, 348, 1)
        assert(save.settings.kanji == "after_half", "kanji display returns to the 50% mode")

        local mode = save.farm.plantingMode
        Book:mousepressed(350, 405, 1)
        assert(save.farm.plantingMode ~= mode, "planting mode toggles in settings")
        local answerMode = save.settings.answerMode
        Book:mousepressed(350, 453, 1)
        assert(save.settings.answerMode ~= answerMode, "answer mode toggles in settings")
        local background = save.settings.studyBackground
        Book:mousepressed(900, 253, 1)
        assert(save.settings.studyBackground ~= background, "study background toggles in settings")
        assert(Theme.dark == (save.settings.studyBackground == "dark"),
            "the global UI palette follows the theme setting")
        local practiceFont = save.settings.practiceFont
        Book:mousepressed(900, 301, 1)
        assert(save.settings.practiceFont ~= practiceFont, "practice font cycles in settings")
        Book:close()
    end)

    check("book deck arrows and card hover preview", function()
        local save = expandedFarm()
        Book:open(save, {})
        Book:setTab(4)
        assert(Book.page == "cards", "cards page opens")
        local serial = Cards.serialFor(Cards.STARTER_DECK, 1)
        Book:mousemoved(710, 220)
        assert(Book.hoverEntry and Book.hoverEntry.card
            and Book.hoverEntry.card.serial == serial, "hovering a deck card previews it on the left page")
        Book:mousemoved(830, 220)
        assert(Book.hoverEntry and Book.hoverEntry.word.id == "konnichiwa",
            "moving to another card updates the left-page preview")
        Book:mousepressed(830, 220, 1)
        assert(Book.selectedSerial == nil, "clicking is no longer needed to open a card preview")
        Book:mousemoved(1200, 700)
        assert(Book.hoverEntry == nil, "moving off the grid ends the preview")

        Book:mousepressed(1004, 145, 1)
        assert(Book.deckId == "N4", "the right arrow advances to N4")
        Book:mousepressed(1004, 145, 1)
        Book:mousepressed(1004, 145, 1)
        Book:mousepressed(1004, 145, 1)
        assert(Book.deckId == "N1", "the right arrow reaches N1")
        Book:mousepressed(1004, 145, 1)
        assert(Book.deckId == "N1", "the right arrow is inactive at N1")

        for _ = 1, 4 do
            Book:mousepressed(270, 145, 1)
        end
        assert(Book.deckId == "N5", "the left arrow walks back to N5")
        Book:mousepressed(270, 145, 1)
        assert(Book.page == "home", "the left arrow at N5 returns to the book home")

        Book:mousepressed(996, 151, 1)
        assert(not Book.isOpen, "the house closes the book from the home spread")
    end)

    check("book settings back and home", function()
        local save = expandedFarm()
        Book:open(save, {})
        Book:setTab(5)
        Book:mousepressed(275, 145, 1)
        assert(Book.page == "home", "the settings back arrow returns home")
        Book:setTab(5)
        Book:mousepressed(996, 151, 1)
        assert(not Book.isOpen, "the house closes the book from settings")
    end)

    check("word and grammar study routing", function()
        local save = expandedFarm()
        FarmState:enter(save, {})
        FarmState:startWellSession()
        assert(State.current == Watering, "farm watering opens the planting-style review")
        assert(Watering.dark == false, "watering follows the light review theme")
        Watering:leave()

        save.settings.studyBackground = "dark"
        FarmState:enter(save, {})
        FarmState:startWellSession()
        assert(Watering.dark == true, "watering follows the dark review theme")
        Watering:leave()
        save.settings.studyBackground = "light"

        harvestWords(save, 3)
        FarmState:enter(save, {})
        FarmState:startReviewSession()
        assert(State.current == StudyFullscreen, "review zone opens the fullscreen study")
        StudyFullscreen:leave()

        FarmState:enter(save, {})
        FarmState:openReview()
        Review:mousepressed(650, 400, 1)
        assert(State.current == StudyFullscreen, "the Vocabulary Review card opens fullscreen study")
        StudyFullscreen:leave()

        GrammarQuiz:enter(save)
        assert(GrammarQuiz.isOpen, "grammar practice opens")
        assert(#GrammarQuiz.queue == 16, "grammar practice covers every pattern twice")
        local exercise = GrammarQuiz.exercise
        assert(exercise and exercise.answer and #exercise.choices >= 2,
            "grammar practice builds a sentence exercise")
        local correctIndex
        for index, option in ipairs(GrammarQuiz.questionOptions) do
            if option == exercise.answer then
                correctIndex = index
            end
        end
        assert(correctIndex, "the correct grammar form is among the choices")
        GrammarQuiz:choose(correctIndex)
        assert(GrammarQuiz.answered and GrammarQuiz.lastCorrect,
            "choosing the correct grammar form is accepted")
        GrammarQuiz:leave()

        FarmState:enter(save, {})
        FarmState:openReview()
        Review:mousepressed(1055, 368, 1)
        assert(State.current == GrammarQuiz, "the Review Zone grammar card opens grammar practice")
        GrammarQuiz:leave()

        save.settings.answerMode = "typing"
        GrammarQuiz:enter(save, { patternId = "desu" })
        assert(GrammarQuiz.isOpen and #GrammarQuiz.queue == 6,
            "a single grammar pattern can be practiced")
        GrammarQuiz:textinput(GrammarQuiz.exercise.answer)
        GrammarQuiz:submitTyping()
        assert(GrammarQuiz.answered and GrammarQuiz.lastCorrect,
            "grammar typing accepts the missing form")
        GrammarQuiz:leave()
        save.settings.answerMode = "choosing"

        save.settings.answerMode = "typing"
        FarmState:enter(save, {})
        FarmState:startReviewSession()
        assert(State.current == StudyFullscreen, "fullscreen typing session opens")
        if StudyFullscreen.question.inputKind == "kana" then
            StudyFullscreen:textinput(StudyFullscreen.current.word.kana)
        else
            StudyFullscreen:textinput((StudyFullscreen.current.word.english:gsub("/.*", "")))
        end
        StudyFullscreen:submitTyping()
        assert(StudyFullscreen.answered, "fullscreen word typing accepts an answer")
        StudyFullscreen:leave()

        State.switch(Menu, save)
    end)

    check("vocabulary review recycles harvested words", function()
        local save = Save.new()
        baseFarm(save)
        local harvested = {}
        for _, entry in ipairs(Cards.ownedList(save, "all")) do
            entry.card.harvested = true
            local progress = Cards.ensureProgress(save, entry.card.wordId)
            progress.stars = progress.target or 10
            progress.learned = true
            harvested[#harvested + 1] = entry.card.wordId
        end
        assert(#harvested > 0, "the test collection has cards")

        FarmState:enter(save, {})
        FarmState:startReviewSession()
        assert(State.current == StudyFullscreen, "vocabulary review opens the fullscreen study")
        assert(StudyFullscreen.endless, "vocabulary review runs indefinitely")
        assert(#StudyFullscreen.reviewPool == #harvested, "harvested words form the review pool")

        local poolSize = #StudyFullscreen.reviewPool
        for index = 1, poolSize do
            assert(StudyFullscreen.current, "review has a current word at " .. index)
            StudyFullscreen:answer(StudyFullscreen.question.correctIndex)
            StudyFullscreen:advance()
        end
        assert(StudyFullscreen.current ~= nil, "the review starts the set again after the last word")
        assert(State.current == StudyFullscreen, "endless review does not end on its own")

        local progress = StudyFullscreen.current.progress
        local stars = progress.stars
        local wrong = (StudyFullscreen.question.correctIndex % 3) + 1
        StudyFullscreen:answer(wrong)
        assert(progress.stars == stars, "a harvested word keeps its stars during review")

        StudyFullscreen:leave()
        State.switch(Menu, save)
    end)

    check("vocabulary review requires harvested words", function()
        local save = Save.new()
        baseFarm(save)

        State.switch(FarmState, save)
        assert(#FarmState:reviewEntries() == 0, "unharvested cards stay out of the review pool")
        FarmState:startReviewSession()
        assert(State.current == FarmState, "vocabulary review does not open without harvested words")

        local harvested = harvestWords(save, 2)
        assert(#harvested == 2, "the test harvests two words")
        local pool = FarmState:reviewEntries()
        assert(#pool == 2, "only harvested words form the review pool")
        for _, item in ipairs(pool) do
            assert(item.card.harvested, "every review entry is a harvested card")
        end

        FarmState:startReviewSession()
        assert(State.current == StudyFullscreen, "vocabulary review opens once a word is harvested")
        assert(#StudyFullscreen.reviewPool == 2, "the review pool contains the harvested words")

        StudyFullscreen:leave()
        State.switch(Menu, save)
    end)

    check("kana fullscreen typing and dark settings", function()
        local save = Save.new()
        save.settings.answerMode = "typing"
        save.settings.studyBackground = "dark"
        Kana.ensure(save)
        KanaHome:enter(save, { review = true })
        assert(KanaHome:isDark(), "kana home follows the dark study setting")
        assert(KanaHome.kind == "basic", "kana home starts on basic kana")
        KanaHome:setKind("variant")
        assert(KanaHome.kind == "basic", "extra kana stay locked before both basics are complete")
        Kana.markAllKnown(save)
        KanaHome:setKind("variant")
        assert(KanaHome.kind == "variant", "variants unlock after both basic alphabets")
        local variants = KanaHome:gridMetrics()
        assert(#variants == 25, "the variant grid has 25 entries")
        KanaHome:setKind("combination")
        assert(KanaHome.kind == "combination", "combinations unlock after both basic alphabets")
        local combinations = KanaHome:gridMetrics()
        assert(#combinations == 33, "the combination grid has 33 entries")
        KanaHome:setKind("basic")
        local queue = Kana.queue(save, "hiragana", "basic", 3)
        assert(KanaQuiz:open(save, queue, {
            kind = "basic",
            review = true,
            onComplete = function() end,
        }), "kana typing session opens")
        assert(KanaQuiz.answerMode == "typing", "kana session honours typing mode")
        KanaQuiz:textinput(KanaQuiz.entry.romaji)
        KanaQuiz:submitTyping()
        assert(KanaQuiz.answered, "typed kana answer is accepted")
        KanaQuiz:close()
        KanaHome:leave()
    end)

    check("kana learning corridor follows the planting method", function()
        local save = Save.new()
        Kana.ensure(save)
        local pool = Kana.learningPool(save, "hiragana", "basic")
        assert(#pool == 46, "the learning pool starts with every basic kana")
        assert(KanaQuiz:open(save, pool, { kind = "basic" }), "kana learning session opens")
        assert(#KanaQuiz.corridor == 7, "seven kana are active at the start")
        assert(#KanaQuiz.reserve == 39, "the rest waits in the reserve")

        local first = KanaQuiz.entry
        local progress = Kana.getProgress(save, first.id)
        progress.stars = Kana.TARGET - 1
        KanaQuiz:grade(true)
        assert(KanaQuiz.justLearned, "the tenth square learns the kana")
        assert(KanaQuiz.corridor[1].id == first.id, "the learned kana stays until the next prompt")
        KanaQuiz:update(0.6)
        assert(not KanaQuiz.answered, "kana practice advances automatically after the answer")

        local foundNew = false
        for _, entry in ipairs(KanaQuiz.corridor) do
            assert(entry.id ~= first.id, "the learned kana leaves the active group")
            if entry.id == pool[8].id then
                foundNew = true
            end
        end
        assert(foundNew, "the next kana enters only after one is learned")
        assert(#KanaQuiz.corridor + #KanaQuiz.reserve == 45,
            "the learned kana leaves the session")
        KanaQuiz:close()
    end)

    check("merchant practice challenge", function()
        local save = Save.new()
        baseFarm(save)
        for _, card in pairs(save.cards) do
            card.harvested = true
        end
        for index = 1, FarmModel.SLOT_COUNT do
            local slot = FarmModel.slot(save, index)
            if slot then
                slot.serial = nil
            end
        end
        local learned = Cards.ensureProgress(save, "ohayou")
        learned.stars = learned.target or 10
        learned.learned = true
        save.sunlight = 0
        save.xp = 200

        assert(Challenge.canOfferTest(save), "a learned word and no money unlock the merchant test")
        assert(Challenge.isStuck(save), "the empty collection triggers the fallback")
        local reward = Challenge.rewardPack(save)
        assert(reward and reward.id == "N5-02", "the next unowned pack is the prize")

        local questions = Challenge.buildQuestions(save, function()
            return 1
        end)
        assert(#questions == Challenge.WORD_COUNT, "the challenge builds 35 questions")
        local seen = {}
        local distinct = 0
        for _, word in ipairs(questions) do
            assert(Challenge.wordLevel(word.id) == 1, "the test uses only owned N5 words")
            if not seen[word.id] then
                seen[word.id] = true
                distinct = distinct + 1
            end
        end
        assert(distinct == 35, "the 50 owned N5 words supply 35 distinct prompts")

        local MerchantChallenge = require("src.states.merchant_challenge")
        MerchantChallenge:enter(save)
        assert(MerchantChallenge.phase == "quiz", "the challenge starts directly")
        assert(#MerchantChallenge.questions == Challenge.WORD_COUNT, "the quiz has 35 questions")

        for index = 1, Challenge.WORD_COUNT do
            local word = MerchantChallenge:currentWord()
            assert(word, "question " .. index .. " exists")
            local remainder = index % 3
            if remainder == 0 then
                MerchantChallenge:textinput(word.romaji)
            elseif remainder == 1 then
                local firstEnglish = word.english:match("^%s*([^/]+)") or word.english
                MerchantChallenge:textinput(firstEnglish)
            else
                MerchantChallenge:textinput(word.kana)
            end
            MerchantChallenge:submit()
            assert(MerchantChallenge.lastCorrect,
                "kana, romaji and English answers are accepted for " .. word.id)
            MerchantChallenge:advance()
        end

        assert(MerchantChallenge.phase == "done", "35 answers finish the challenge")
        assert(State.current == FarmState, "the challenge returns to the farm")
        assert(MerchantChallenge.success, "35 correct answers pass the challenge")
        assert(Cards.isOwned(save, "N5-02"), "passing grants the reward deck")
        assert(#MerchantChallenge.rewardCards == 50, "the reward deck has 50 cards")
        MerchantChallenge:leave()
    end)

    check("shop explains when sunlight is short", function()
        local save = Save.new()
        baseFarm(save)
        save.sunlight = 0
        FarmState:enter(save, {})
        FarmState:openShop()
        assert(Shop.isOpen, "the market opens")
        assert(Shop.practicePack == nil, "the test is hidden before the first word is learned")

        Shop:mousepressed(330, 250, 1)
        assert(Shop.isOpen, "an unaffordable deck keeps the market open")
        assert(Shop.shakeId == "N5-02", "the unaffordable deck shakes")
        assert(Shop.shakeTimer and Shop.shakeTimer > 0, "the shake has a short animation")
        assert(Alert.isOpen and Alert.title == "NOT ENOUGH SUNLIGHT",
            "the market opens a simple sunlight alert")
        assert(Alert.message and Alert.message:find("45 more"),
            "the market explains how much sunlight is missing")
        Alert:close()

        Shop:mousepressed(40, 600, 1)
        assert(not Shop.isOpen, "clicking outside the decks closes the market")
    end)

    check("shop sells an affordable deck", function()
        local save = Save.new()
        baseFarm(save)
        save.sunlight = 100
        FarmState:enter(save, {})
        FarmState:openShop()
        assert(Shop.isOpen, "the market opens")

        Shop:mousepressed(330, 250, 1)
        assert(Cards.isOwned(save, "N5-02"), "clicking an affordable deck grants it")
        assert(save.sunlight == 55, "the deck price is deducted")
        assert(not Shop.isOpen, "the market closes after a successful purchase")
        assert(Cards.ownedCount(save) == 100, "the purchased cards enter the collection immediately")
        assert(#FarmModel.unplantedCards(save) == 100, "the purchased cards are available as seeds")
        for _, offer in ipairs(Cards.shopOffers(save, 3)) do
            assert(offer.id ~= "N5-02", "a purchased deck is removed from future merchant offers")
        end
    end)

    check("shop practice wiring", function()
        local save = Save.new()
        baseFarm(save)
        for _, card in pairs(save.cards) do
            card.harvested = true
        end
        for index = 1, FarmModel.SLOT_COUNT do
            local slot = FarmModel.slot(save, index)
            if slot then
                slot.serial = nil
            end
        end
        local learned = Cards.ensureProgress(save, "ohayou")
        learned.stars = learned.target or 10
        learned.learned = true
        save.sunlight = 0
        save.xp = 200

        FarmState:enter(save, {})
        FarmState:openShop()
        assert(Shop.isOpen, "the market opens from the farm")
        assert(Shop.practicePack and Shop.practicePack.id == "N5-02",
            "the practice offer appears for a learned player who cannot afford the next pack")
        Shop:mousepressed(300, 570, 1)
        assert(not Shop.isOpen, "the practice button closes the market")
        local MerchantChallenge = require("src.states.merchant_challenge")
        assert(State.current == MerchantChallenge, "the market practice button opens the challenge")
        assert(MerchantChallenge.phase == "quiz", "the challenge starts directly")
        MerchantChallenge:backToFarm()
    end)

    check("review word search", function()
        local save = Save.new()
        Review:open(save, {})
        Review:textinput("水")
        assert(#Review.results > 0, "kanji search returns results")
        assert(Review.results[1].word.id == "mizu", "kanji search finds mizu first")
        assert(Review.results[1].percent == 100, "exact kanji match is 100%")

        Review:mousepressed(400, 275, 1)
        assert(Review.cardWord and Review.cardWord.id == "mizu", "clicking a result opens its card")
        Review:mousepressed(600, 300, 1)
        assert(Review.flipTarget == 1, "clicking the card flips it")
        Review:keypressed("space")
        assert(Review.flipTarget == 0, "space flips the card back")
        Review:keypressed("escape")
        assert(not Review.cardWord and Review.isOpen, "escape closes the card and keeps the search open")

        Review:keypressed("backspace")
        assert(Review.query == "", "backspace clears the UTF-8 query")
        Review:textinput("watre")
        assert(#Review.results > 0 and Review.results[1].word.id == "mizu", "fuzzy search finds mizu")
        Review:keypressed("escape")
        assert(not Review.isOpen, "escape closes the review zone")

        FarmState.save = save
        FarmState:openReview()
        FarmState:textinput("み")
        assert(Review.query == "み", "farm forwards typed characters to the review search")
        Review:keypressed("escape")
        assert(not Review.isOpen, "escape closes the review zone from the farm")
    end)

    check("menu new game", function()
        local save = expandedFarm()
        Menu:enter(save)
        Menu:startNewGame()
        assert(Menu.save.sunlight == 0, "new game clears sunlight")
        assert(not Menu.save.onboarding.done, "new game starts at onboarding")
        assert(#Menu.save.farm.slots == 0, "new game farm is empty before Farm.ensure")
    end)

    restore()
    love.filesystem.write("integration_results.txt", table.concat(results, "\n") .. "\n")
    print(table.concat(results, "\n"))
    return failed == 0
end

return Integration
