local Theme = require("src.theme")
local Util = require("src.util")
local FarmArt = require("src.ui.farm_art")
local FarmModel = require("src.farm")
local Cards = require("src.cards")
local Save = require("src.save")
local State = require("src.state")
local Character = require("src.character")
local Book = require("src.ui.book")
local Shop = require("src.ui.shop")
local Review = require("src.ui.review")
local Alert = require("src.ui.alert")
local CardView = require("src.ui.card_view")
local Watering = require("src.states.watering")
local StudyFullscreen = require("src.states.study_fullscreen")
local GrammarQuiz = require("src.states.grammar_quiz")
local Kana = require("src.kana")
local Dictionary = require("src.dictionary")
local Display = require("src.display")
local SRS = require("src.srs")
local Audio = require("src.audio")
local Mood = require("src.mood")

local Farm = {}

local GRID = FarmArt.GRID
local WELL = {
    x = 1152,
    y = 360,
    r = 58,
}
local MERCHANT = {
    x = 860,
    y = 170,
    w = 230,
    h = 210,
}

-- Fanned hand shown while the gardener stands on an empty plot.
local SOW = {
    cardW = 132,
    cardH = 212,
    centerX = Theme.BASE_W / 2,
    centerY = 610,
    spacing = 74,
    maxAngle = 12,
    lift = 26,
    maxCards = 7,
    titleY = 446,
    plantTime = 0.38,
    closeTime = 0.7,
    closeFade = 0.28,
}

local HUD_TEXT = { 0, 0, 0, 1 }
local HUD_TEXT_LIGHT = { 1, 1, 1, 1 }
local WORD_LABEL_MIN_Y = 146
local WORD_LABEL_HEAD_CLEARANCE = 58

-- Farm overlays share the title-screen dialog language: plain white words on
-- the dark scrim and rounded outline buttons instead of paper panels.
local OVERLAY_CENTER_X = Theme.BASE_W / 2
local OVERLAY_TITLE_SIZE = 28
local OVERLAY_BUTTON_SIZE = 24
local OVERLAY_BUTTON_H = 46
local OVERLAY_BUTTON_GAP = 7
local OVERLAY_BUTTON_PAD_X = 34

local function overlayButton(id, label, y, disabled)
    local width = Theme.boldFont(OVERLAY_BUTTON_SIZE):getWidth(label:upper())
        + OVERLAY_BUTTON_PAD_X * 2
    return {
        id = id,
        label = label,
        x = OVERLAY_CENTER_X - width / 2,
        y = y,
        w = width,
        h = OVERLAY_BUTTON_H,
        disabled = disabled,
    }
end

local PLAYER_RADIUS = 10
local PLAYER_SPEED = 165 * 1.25 -- 25% faster than the original walk speed

-- Solid scenery. The wall is split around its right opening so the gardener
-- can still walk from the field to the side area.
local STATIC_RECTS = {
    { 0, 0, Theme.BASE_W, 196 },       -- top interface bar
    { 51, 150, 699, 46 },              -- wall: top band
    { 51, 150, 29, 553 },              -- wall: left band
    { 51, 650, 699, 53 },              -- wall: bottom band
    { 706, 196, 44, 157 },             -- wall: right side above the opening
    { 706, 523, 44, 180 },             -- wall: right side below the opening
    { 870, 176, 206, 176 },            -- shop stall
    { 880, 318, 58, 34 },              -- merchant
    { 931, 615, 349, 85 },             -- corner trees
}

local STATIC_ELLIPSES = {
    { 1084.5, 582, 195.5, 138 },       -- pond
    { 1152, 382, 52, 24 },             -- well base
}

local function slotRect(index)
    local col = ((index - 1) % 6)
    local row = math.floor((index - 1) / 6)
    return GRID.x + col * GRID.stepX, GRID.y + row * GRID.stepY, GRID.w, GRID.h
end

local function slotCenter(index)
    local x, y, w, h = slotRect(index)
    return x + w / 2, y + h / 2
end

function Farm:slotUnderCharacter()
    if not self.character then
        return nil
    end
    for index = 1, 36 do
        local slot = FarmModel.slot(self.save, index)
        if slot and slot.unlocked and slot.serial then
            local x, y, w, h = slotRect(index)
            if Util.pointInRect(self.character.x, self.character.y, x, y, w, h) then
                return index
            end
        end
    end
    return nil
end

function Farm:emptySlotUnderCharacter()
    if not self.character then
        return nil
    end
    for index = 1, 36 do
        local slot = FarmModel.slot(self.save, index)
        if slot and slot.unlocked and not slot.serial then
            local x, y, w, h = slotRect(index)
            if Util.pointInRect(self.character.x, self.character.y, x, y, w, h) then
                return index
            end
        end
    end
    return nil
end

local function plantCollisionRadius(stage)
    if stage <= 0 then
        return 7
    elseif stage == 1 then
        return 10
    elseif stage == 2 then
        return 12
    elseif stage == 3 then
        return 15
    end
    return 18
end

local function drawStars(x, y, value, target, size, gap)
    size = size or 4
    gap = gap or 9
    for index = 1, target do
        Theme.star(
            x + (index - 1) * gap,
            y,
            size,
            index <= value and Theme.colors.gold or Theme.withAlpha(Theme.colors.ink, 0.14)
        )
    end
end

function Farm:isBlocked(x, y)
    local radius = PLAYER_RADIUS
    if x < 26 or x > Theme.BASE_W - 26 or y > Theme.BASE_H - 20 then
        return true
    end

    for index = 1, #STATIC_RECTS do
        local rect = STATIC_RECTS[index]
        if Util.pointInRect(
            x, y,
            rect[1] - radius, rect[2] - radius,
            rect[3] + radius * 2, rect[4] + radius * 2
        ) then
            return true
        end
    end

    for index = 1, #STATIC_ELLIPSES do
        local ellipse = STATIC_ELLIPSES[index]
        local nx = (x - ellipse[1]) / (ellipse[3] + radius)
        local ny = (y - ellipse[2]) / (ellipse[4] + radius)
        if nx * nx + ny * ny <= 1 then
            return true
        end
    end

    return false
end

-- Plants are soft colliders. Walking into one nudges the gardener around its
-- edge instead of stopping them dead, so crossing a planted plot feels like
-- brushing past it rather than hitting a wall.
function Farm:slideAroundPlants(dt, dx, dy)
    local character = self.character
    if not character then
        return
    end

    for index = 1, 36 do
        local slot = FarmModel.slot(self.save, index)
        if slot and slot.unlocked and slot.serial then
            local card = self.save.cards[slot.serial]
            local word = card and Cards.wordForCard(card)
            if word then
                local progress = Cards.ensureProgress(self.save, card.wordId)
                local stage = SRS.stageFor(progress, progress.target or 10)
                local sx, sy, sw, sh = slotRect(index)
                local plantX = sx + sw / 2
                local plantY = sy + sh * 0.80
                local limit = plantCollisionRadius(stage) + PLAYER_RADIUS
                local offsetX = character.x - plantX
                local offsetY = character.y - plantY
                local distanceSq = offsetX * offsetX + offsetY * offsetY

                if distanceSq < limit * limit then
                    local distance = math.sqrt(distanceSq)
                    local normalX, normalY
                    if distance > 0.001 then
                        normalX, normalY = offsetX / distance, offsetY / distance
                    else
                        normalX, normalY = 0, 1
                    end

                    -- Follow the tangent that agrees with the gardener's
                    -- current movement. Head-on collisions pick a stable side
                    -- so the body still slides around instead of jittering.
                    local tangentX, tangentY = -normalY, normalX
                    local along = (dx or 0) * tangentX + (dy or 0) * tangentY
                    if along < -0.001 then
                        tangentX, tangentY = -tangentX, -tangentY
                    elseif math.abs(along) <= 0.001 and index % 2 == 0 then
                        tangentX, tangentY = -tangentX, -tangentY
                    end

                    local push = math.min(limit - distance + 0.01, 6)
                    local slide = math.min(1.2, (PLAYER_SPEED * dt) * 0.25)
                    local targetX = character.x + normalX * push + tangentX * slide
                    local targetY = character.y + normalY * push + tangentY * slide

                    if not self:isBlocked(targetX, targetY) then
                        character.x, character.y = targetX, targetY
                    else
                        -- Solid scenery still wins; keep only the radial
                        -- correction when the tangent would enter a wall.
                        targetX = character.x + normalX * push
                        targetY = character.y + normalY * push
                        if not self:isBlocked(targetX, targetY) then
                            character.x, character.y = targetX, targetY
                        end
                    end
                end
            end
        end
    end
end

function Farm:pendingReached()
    local pending = self.pending
    if not pending then
        return false
    end
    if pending.type == "slot" then
        local x, y = slotCenter(pending.index)
        return (self.character.x - x) ^ 2 + (self.character.y - y) ^ 2 <= 66 * 66
    elseif pending.type == "well" then
        return (self.character.x - WELL.x) ^ 2 + (self.character.y - WELL.y) ^ 2 <= 98 * 98
    elseif pending.type == "merchant" then
        return Util.pointInRect(
            self.character.x, self.character.y,
            MERCHANT.x - 30, MERCHANT.y - 30,
            MERCHANT.w + 60, MERCHANT.h + 60
        )
    end
    return false
end

function Farm:enter(save, options)
    self.save = save
    Theme.setMode(save.settings and save.settings.studyBackground)
    self.options = options or {}
    self.time = 0
    self.mx = -100
    self.my = -100
    self.toasts = {}
    self.expansion = nil
    self.showInfo = false
    self.infoSelected = 1
    self.sowDeck = nil
    Alert:close()
    local spawnX, spawnY = 724, 407
    if self.options.resumePosition and Farm.savedPosition then
        spawnX = Util.clamp(Farm.savedPosition.x, 26, Theme.BASE_W - 26)
        spawnY = Util.clamp(Farm.savedPosition.y, 196, Theme.BASE_H - 20)
    end
    self.character = Character.new(spawnX, spawnY)
    if self.options.resumePosition and Farm.savedPosition and Farm.savedPosition.direction then
        self.character.direction = Farm.savedPosition.direction
    end
    self.target = nil
    self.pending = nil
    self.selectedSlot = nil
    FarmArt.load()
    FarmArt.preloadCharacter(save.settings.characterColor)
    self.book = Book
    self.shop = Shop
    self.review = Review
    Book.isOpen = false
    Shop.isOpen = false
    Review.isOpen = false

    if not save.onboarding or not save.onboarding.done then
        local Onboarding = require("src.states.onboarding")
        State.switch(Onboarding, save)
        return
    end

    Kana.ensure(save)
    if not save.onboarding.gardenUnlocked
        and not save.onboarding.legacyBypass
        and not Kana.isComplete(save)
    then
        local KanaHome = require("src.states.kana_home")
        State.switch(KanaHome, save)
        return
    end

    Cards.ensure(save)
    FarmModel.ensure(save)
    Save.write(save)

    if save.farm.plantingMode == "auto" then
        FarmModel.autoPlantAll(save)
        Save.write(save)
    end

    if self.options.starterGift then
        self:addToast("Starter cards added. Click an empty slot to plant one.", Theme.colors.teal, 5)
    elseif FarmModel.plantedCount(save) == 0 then
        if Cards.ownedCount(save) == 0 then
            Mood.express("what", 2)
            self:addToast("Your collection is empty. Visit the merchant to buy a deck.", Theme.colors.gold, 5)
        else
            self:addToast("Your first slot is empty. Click it to plant a card.", Theme.colors.teal, 6)
        end
    else
        self:addToast("Welcome back to the farm.", Theme.colors.teal, 3)
    end

    local summary = self.options.grammarSummary
    if summary then
        self:addToast("Grammar practice complete. " .. tostring(summary.correct or 0)
            .. " / " .. tostring(summary.total or 0) .. " correct.",
            Theme.colors.teal, 5)
    end
end

function Farm:leave()
    if self.character then
        Farm.savedPosition = {
            x = self.character.x,
            y = self.character.y,
            direction = self.character.direction,
        }
    end
end

function Farm:addToast(text, color, duration)
    table.insert(self.toasts, 1, {
        text = text,
        color = color or Theme.colors.teal,
        age = 0,
        duration = duration or 3.5,
    })
    while #self.toasts > 3 do
        table.remove(self.toasts)
    end
end

function Farm:showAlert(title, message, onClose)
    Alert:open({
        title = title,
        message = message,
        button = "OK",
        settings = self.save and self.save.settings,
        onClose = onClose,
    })
end

function Farm:update(dt)
    self.time = self.time + dt

    Alert:update(dt)
    Book:update(dt)
    Review:update(dt)
    Shop:update(dt)

    for index = #self.toasts, 1, -1 do
        local toast = self.toasts[index]
        toast.age = toast.age + dt
        if toast.age >= toast.duration then
            table.remove(self.toasts, index)
        end
    end

    if self:overlayOpen() then
        self.sowDeck = nil
        return
    end

    Mood.update(dt)

    local dx, dy = 0, 0
    if love.keyboard.isDown("left", "a") then dx = dx - 1 end
    if love.keyboard.isDown("right", "d") then dx = dx + 1 end
    if love.keyboard.isDown("up", "w") then dy = dy - 1 end
    if love.keyboard.isDown("down", "s") then dy = dy + 1 end

    local function blocked(x, y)
        return self:isBlocked(x, y)
    end

    local beforeX, beforeY = self.character.x, self.character.y
    if dx ~= 0 or dy ~= 0 then
        self.target = nil
        self.pending = nil
        self.character:update(dt, dx, dy, PLAYER_SPEED, blocked)
    elseif self.target then
        local reached = self.character:moveToward(self.target.x, self.target.y, dt, PLAYER_SPEED, blocked)
        if reached or self:pendingReached() then
            self.target = nil
            local pending = self.pending
            self.pending = nil
            if pending then
                if pending.type == "slot" then
                    self:handleSlot(pending.index)
                elseif pending.type == "well" then
                    self:startWellSession()
                elseif pending.type == "merchant" then
                    self:openShop()
                elseif pending.type == "book" then
                    self:openBook()
                end
            end
        end
    else
        self.character:update(dt, 0, 0, PLAYER_SPEED, blocked)
    end

    self:slideAroundPlants(dt, self.character.x - beforeX, self.character.y - beforeY)

    self.character.x = Util.clamp(self.character.x, 26, Theme.BASE_W - 26)
    self.character.y = Util.clamp(self.character.y, 196, Theme.BASE_H - 20)

    self:updateSowDeck(dt)
end

function Farm:overlayOpen()
    return Alert.isOpen or Book.isOpen or Shop.isOpen or Review.isOpen
        or self.expansion ~= nil or self.showInfo
end

-- ---------------------------------------------------------------------------
-- Cards to sow: a fanned hand that appears while the gardener stands on an
-- empty plot. Hovering lifts a card, clicking plants it and the hand closes
-- while the remaining cards slide into their new positions.
-- ---------------------------------------------------------------------------

function Farm:openSowDeck(slotIndex)
    self.sowDeck = {
        slotIndex = slotIndex,
        offset = 1,
        cards = {},
        all = {},
        hoverSerial = nil,
        closing = false,
        closeTimer = 0,
        flying = nil,
        time = 0,
    }
    self.selectedSlot = slotIndex
end

function Farm:closeSowDeck(duration)
    local deck = self.sowDeck
    if not deck or deck.closing then
        return
    end
    deck.closing = true
    deck.closeTimer = duration or SOW.closeFade
    deck.hoverSerial = nil
end

function Farm:changeSowDeckPage(direction, step)
    local deck = self.sowDeck
    if not deck or deck.closing then
        return
    end
    local total = #(deck.all or {})
    local maxOffset = math.max(1, total - SOW.maxCards + 1)
    if maxOffset <= 1 then
        return
    end
    local nextOffset = Util.clamp((deck.offset or 1) + (direction or 0) * (step or SOW.maxCards), 1, maxOffset)
    if nextOffset ~= deck.offset then
        deck.offset = nextOffset
        Audio.play("click", self.save.settings)
    end
end

function Farm:sowDeckCardAt(x, y, preferredSerial)
    local deck = self.sowDeck
    if not deck then
        return nil
    end

    local function hit(entry, expand)
        local dx, dy = x - entry.x, y - entry.y
        local cos, sin = math.cos(-(entry.rot or 0)), math.sin(-(entry.rot or 0))
        local localX = dx * cos - dy * sin
        local localY = dx * sin + dy * cos
        local scale = entry.scale or 1
        return math.abs(localX) <= SOW.cardW * scale / 2 + (expand or 0)
            and math.abs(localY) <= SOW.cardH * scale / 2 + (expand or 0)
    end

    -- Keep the currently raised card under the cursor until the pointer really
    -- leaves it, otherwise overlapping cards can flicker on the lift offset.
    if preferredSerial then
        for _, entry in ipairs(deck.cards) do
            if entry.serial == preferredSerial and hit(entry, 8) then
                return entry
            end
        end
    end

    for index = #deck.cards, 1, -1 do
        local entry = deck.cards[index]
        if entry.word and hit(entry, 0) then
            return entry
        end
    end
    return nil
end

function Farm:sowDeckArrowAt(x, y)
    local deck = self.sowDeck
    if not deck or deck.closing then
        return nil
    end
    local total = #(deck.all or {})
    local maxOffset = math.max(1, total - SOW.maxCards + 1)
    if maxOffset <= 1 then
        return nil
    end
    local arrowY = SOW.titleY + 22
    local leftX = SOW.centerX - 246
    local rightX = SOW.centerX + 246
    if (deck.offset or 1) > 1 and (x - leftX) ^ 2 + (y - arrowY) ^ 2 <= 24 ^ 2 then
        return -1
    elseif (deck.offset or 1) < maxOffset and (x - rightX) ^ 2 + (y - arrowY) ^ 2 <= 24 ^ 2 then
        return 1
    end
    return nil
end

function Farm:plantFromSowDeck(entry)
    local deck = self.sowDeck
    if not deck or not entry then
        return
    end
    local slotIndex = deck.slotIndex
    local slot, errorMessage = FarmModel.plantSlot(self.save, slotIndex, entry.serial)
    if not slot then
        Mood.express("sad", 1.8)
        self:showAlert("CAN'T PLANT THIS CARD", errorMessage or "This card cannot be planted here.")
        return
    end

    Save.write(self.save)
    self.selectedSlot = slotIndex

    local targetX, targetY = slotCenter(slotIndex)
    deck.flying = {
        sx = entry.x,
        sy = entry.y,
        tx = targetX,
        ty = targetY,
        rot = entry.rot or 0,
        t = 0,
        card = entry.card,
        word = entry.word,
        level = Cards.deckForCard(entry.card) or "N5",
    }
    deck.closing = true
    deck.closeTimer = SOW.closeTime
    deck.hoverSerial = nil

    for index = #deck.cards, 1, -1 do
        if deck.cards[index].serial == entry.serial then
            table.remove(deck.cards, index)
        end
    end

    Audio.play("sow", self.save.settings)
    Mood.express("ohhhh", 2.2)
    local word = entry.word
    self:addToast("Planted " .. (word and (word.kanji or word.kana) or "a card") .. ".",
        Theme.colors.teal, 3.5)
end

function Farm:handleSowDeckClick(x, y)
    local deck = self.sowDeck
    if not deck then
        return false
    end

    local arrow = self:sowDeckArrowAt(x, y)
    if arrow then
        self:changeSowDeckPage(arrow)
        return true
    end

    if not deck.closing then
        local entry = self:sowDeckCardAt(x, y, deck.hoverSerial)
        if entry then
            self:plantFromSowDeck(entry)
            return true
        end
    end

    -- Keep clicks on the heading from reaching the farm underneath.
    if Util.pointInRect(x, y, SOW.centerX - 230, SOW.titleY - 4, 460, 52) then
        return true
    end

    if deck.closing and Util.pointInRect(x, y, SOW.centerX - 360, SOW.titleY - 4, 720,
            Theme.BASE_H - SOW.titleY + 4) then
        return true
    end
    return false
end

function Farm:updateSowDeck(dt)
    local deck = self.sowDeck

    if not deck then
        if self:overlayOpen() or self.target or self.pending or self.character.moving then
            return
        end
        local emptyIndex = self:emptySlotUnderCharacter()
        if not emptyIndex then
            return
        end
        self:openSowDeck(emptyIndex)
        deck = self.sowDeck
    end

    deck.time = deck.time + dt
    deck.hoverSerial = deck.closing and nil or deck.hoverSerial

    if deck.flying then
        deck.flying.t = math.min(1, deck.flying.t + dt / SOW.plantTime)
        if deck.flying.t >= 1 then
            deck.flying = nil
        end
    end

    if deck.closing then
        deck.closeTimer = deck.closeTimer - dt
        if deck.closeTimer <= 0 then
            self.sowDeck = nil
            return
        end
    else
        local emptyIndex = self:emptySlotUnderCharacter()
        if not emptyIndex or self:overlayOpen() or self.target or self.pending then
            self:closeSowDeck(SOW.closeFade)
        else
            deck.slotIndex = emptyIndex
            self.selectedSlot = emptyIndex
        end
    end

    local all = FarmModel.unplantedEntries(self.save)
    deck.all = all

    local maxOffset = math.max(1, #all - SOW.maxCards + 1)
    deck.offset = Util.clamp(deck.offset or 1, 1, maxOffset)

    local previous = {}
    for _, entry in ipairs(deck.cards) do
        previous[entry.serial] = entry
    end

    local visible = {}
    for index = deck.offset, math.min(#all, deck.offset + SOW.maxCards - 1) do
        visible[#visible + 1] = all[index]
    end

    local cards = {}
    for index, item in ipairs(visible) do
        local entry = previous[item.card.serial]
        if not entry then
            local side = index <= (#visible + 1) / 2 and -1 or 1
            entry = {
                serial = item.card.serial,
                card = item.card,
                word = item.word,
                x = SOW.centerX + side * 250,
                y = SOW.centerY + 46,
                rot = side * 0.24,
                scale = 0.92,
            }
        end
        entry.card = item.card
        entry.word = item.word
        entry.index = index
        cards[#cards + 1] = entry
    end
    deck.cards = cards

    -- Hover is resolved from the current (animated) positions so cards can be
    -- picked out even while the hand is still opening or rearranging.
    local hovered = nil
    if not deck.closing then
        hovered = self:sowDeckCardAt(self.mx, self.my, deck.hoverSerial)
    end
    deck.hoverSerial = hovered and hovered.serial or nil

    local count = #cards
    local centerIndex = (count + 1) / 2
    local spacing = count > 1 and math.min(SOW.spacing, 470 / (count - 1)) or 0
    local maxAngle = math.rad(SOW.maxAngle)
    local speed = 1 - math.exp(-dt * 15)

    for _, entry in ipairs(cards) do
        local offset = entry.index - centerIndex
        local targetX = SOW.centerX + offset * spacing
        local targetY = SOW.centerY + math.abs(offset) * 3.5
        local targetRot = count > 1 and (maxAngle * offset / ((count - 1) / 2)) or 0
        local targetScale = 1

        if entry.serial == deck.hoverSerial then
            targetY = targetY - SOW.lift
            targetRot = targetRot * 0.30
            targetScale = 1.055
        end
        if deck.closing then
            targetY = targetY + 24
            targetScale = 0.96
        end

        entry.x = Util.lerp(entry.x, targetX, speed)
        entry.y = Util.lerp(entry.y, targetY, speed)
        entry.rot = Util.lerp(entry.rot, targetRot, speed)
        entry.scale = Util.lerp(entry.scale, targetScale, speed)
    end
end

local function drawSowCard(entry, level, hover)
    if not entry.word then
        return
    end
    local scale = entry.scale or 1
    love.graphics.push()
    love.graphics.translate(entry.x, entry.y)
    love.graphics.rotate(entry.rot or 0)
    love.graphics.scale(scale, scale)
    CardView.draw(entry.word, entry.card, -SOW.cardW / 2, -SOW.cardH / 2, SOW.cardW, SOW.cardH, "front", {
        accent = Theme.colors.teal,
        hover = hover,
        level = level,
    })
    love.graphics.pop()
end

function Farm:drawSowDeck()
    local deck = self.sowDeck
    if not deck or self:overlayOpen() then
        return
    end

    local total = #(deck.all or {})
    local first = total > 0 and (deck.offset or 1) or 0
    local last = math.min(total, (deck.offset or 1) + SOW.maxCards - 1)

    Theme.panel(SOW.centerX - 230, SOW.titleY, 460, 44, 22,
        Theme.withAlpha(Theme.colors.cream, 0.94), 0.14, Theme.withAlpha(Theme.colors.ink, 0.18))
    Theme.text("TO SOW", SOW.centerX - 214, SOW.titleY + 5, 13, Theme.colors.ink)
    if total > 0 then
        Theme.text(tostring(first) .. "–" .. tostring(last) .. " / " .. tostring(total),
            SOW.centerX + 60, SOW.titleY + 8, 9, Theme.withAlpha(Theme.colors.ink, 0.72), 154, "right")
    end
    Theme.text("Hover a card to lift it  ·  Click to plant", SOW.centerX - 214, SOW.titleY + 24, 8,
        Theme.withAlpha(Theme.colors.ink, 0.62), 428)

    if total == 0 then
        if not deck.closing then
            Theme.text("No cards to sow. Visit the merchant for more cards.", 0, 548, 11,
                Theme.colors.ink, Theme.BASE_W, "center")
        end
        return
    end

    local hovered
    for _, entry in ipairs(deck.cards) do
        if entry.serial == deck.hoverSerial then
            hovered = entry
        else
            drawSowCard(entry, Cards.deckForCard(entry.card) or "N5", false)
        end
    end
    if hovered then
        drawSowCard(hovered, Cards.deckForCard(hovered.card) or "N5", true)
    end

    if deck.flying then
        local fly = deck.flying
        local t = Util.easeOutCubic(fly.t)
        local x = Util.lerp(fly.sx, fly.tx, t)
        local y = Util.lerp(fly.sy, fly.ty, t)
        local scale = Util.lerp(1, 0.34, t)
        local rot = Util.lerp(fly.rot, 0, t)
        love.graphics.push()
        love.graphics.translate(x, y)
        love.graphics.rotate(rot)
        love.graphics.scale(scale, scale)
        CardView.draw(fly.word, fly.card, -SOW.cardW / 2, -SOW.cardH / 2, SOW.cardW, SOW.cardH,
            "front", { accent = Theme.colors.gold, level = fly.level })
        love.graphics.pop()

        if fly.t > 0.72 then
            local sparkle = (fly.t - 0.72) / 0.28
            Theme.drawSparkle(fly.tx, fly.ty - 10, 5 + sparkle * 8,
                Theme.colors.gold, 1 - sparkle)
        end
    end

    if total > SOW.maxCards then
        local arrowY = SOW.titleY + 22
        local leftX = SOW.centerX - 246
        local rightX = SOW.centerX + 246
        local leftHover = (self.mx - leftX) ^ 2 + (self.my - arrowY) ^ 2 <= 24 ^ 2
        local rightHover = (self.mx - rightX) ^ 2 + (self.my - arrowY) ^ 2 <= 24 ^ 2
        if deck.offset > 1 then
            Theme.setColor(Theme.withAlpha(Theme.colors.cream, leftHover and 0.92 or 0.66))
            love.graphics.circle("fill", leftX, arrowY, 18)
            Theme.iconArrow(leftX - 9, arrowY - 9, 18, Theme.colors.tealDark, "left")
        end
        if deck.offset < math.max(1, total - SOW.maxCards + 1) then
            Theme.setColor(Theme.withAlpha(Theme.colors.cream, rightHover and 0.92 or 0.66))
            love.graphics.circle("fill", rightX, arrowY, 18)
            Theme.iconArrow(rightX - 9, arrowY - 9, 18, Theme.colors.tealDark, "right")
        end
    end
end

function Farm:blockedByOverlay(x, y, button)
    if Alert.isOpen then
        Alert:mousepressed(x, y, button)
        return true
    end
    if Book.isOpen then
        Book:mousepressed(x, y, button)
        return true
    end
    if Shop.isOpen then
        Shop:mousepressed(x, y, button)
        return true
    end
    if Review.isOpen then
        Review:mousepressed(x, y, button)
        return true
    end
    return false
end

function Farm:goMenu()
    Save.write(self.save)
    local Menu = require("src.states.menu")
    State.switch(Menu, self.save)
end

function Farm:openBook(tab)
    Shop:close()
    Review:close()
    Book:open(self.save, {
        onReset = function(newSave)
            self.save = newSave
            Book:close()
            local Onboarding = require("src.states.onboarding")
            State.switch(Onboarding, newSave)
        end,
    })
    if tab then
        Book:setTab(tab)
    end
end

function Farm:openCards()
    self:openBook(4)
end

function Farm:openShop()
    Book:close()
    Review:close()
    Shop:open(self.save, function(pack, cards)
        Save.write(self.save)
        local count = cards and #cards or 0
        self:addToast(tostring(count) .. " cards added. They are ready to plant as seeds.",
            Theme.colors.teal, 4)
    end, function()
        local MerchantChallenge = require("src.states.merchant_challenge")
        State.switch(MerchantChallenge, self.save, { resumePosition = true })
    end)
end

function Farm:openReview()
    Book:close()
    Shop:close()
    Review:open(self.save, {
        kana = function()
            local KanaHome = require("src.states.kana_home")
            State.switch(KanaHome, self.save, { review = true })
        end,
        vocab = function()
            self:startReviewSession()
        end,
        grammar = function()
            State.switch(GrammarQuiz, self.save)
        end,
    })
end

function Farm:startWordSession(options)
    State.switch(Watering, self.save, options)
end

function Farm:reviewEntries()
    Cards.ensure(self.save)
    local owned = Cards.ownedList(self.save, "harvested")

    local pool = {}
    for _, entry in ipairs(owned) do
        local word = Cards.wordForCard(entry.card)
        if word then
            pool[#pool + 1] = {
                word = word,
                progress = entry.progress or Cards.ensureProgress(self.save, entry.card.wordId),
                card = entry.card,
                slotIndex = entry.slot or 0,
            }
        end
    end
    return pool
end

function Farm:startReviewSession(options)
    local pool = self:reviewEntries()
    if #pool == 0 then
        Mood.express("what", 2)
        self:showAlert("NOTHING TO REVIEW", "Harvest a mature tree to add words to review.")
        return
    end
    local config = options or {}
    config.endless = true
    config.pool = pool
    State.switch(StudyFullscreen, self.save, config)
end

function Farm:startWellSession()
    -- The well is the only refill point. Filling happens even when there is
    -- nothing to water, so the next session always starts with a full can.
    FarmModel.refillCan(self.save)
    Save.write(self.save)

    local pool = FarmModel.sessionPool(self.save)
    if #pool == 0 then
        Mood.express("what", 2)
        self:showAlert("NOTHING TO WATER", "The watering can is full, but there are no growing words to review.")
        return
    end
    self:startWordSession({ refilled = true })
end

function Farm:startPlantSession()
    local pool = FarmModel.sessionPool(self.save)
    if #pool == 0 then
        Mood.express("what", 2)
        self:showAlert("NOTHING TO REVIEW", "No growing words to review. Plant a card in an unlocked slot first.")
        return
    end
    if FarmModel.waterLevel(self.save) <= 0 then
        Mood.express("what", 2)
        self:showAlert("CAN IS EMPTY", "The watering can is empty. Go to the well to refill it.")
        return
    end
    self:startWordSession({ refilled = false })
end

function Farm:harvestSlot(index)
    local card, errorMessage, nextCard = FarmModel.harvestSlot(self.save, index)
    if not card then
        Mood.express("sad", 1.8)
        self:showAlert("CAN'T HARVEST", errorMessage or "This tree cannot be harvested right now.")
        return
    end
    Save.write(self.save)
    Mood.express("ohhhh", 2.3)
    Audio.play("bloom", self.save.settings)
    local word = Cards.wordForCard(card)
    local wordLabel = word and (word.kanji or word.kana) or "a card"
    self:addToast("Harvested " .. wordLabel .. "! +" .. FarmModel.HARVEST_SUNLIGHT .. " sunlight.",
        Theme.colors.gold, 4)
    if nextCard then
        Audio.play("sow", self.save.settings)
        local nextWord = Cards.wordForCard(nextCard)
        self:addToast("Auto-planted " .. (nextWord and (nextWord.kanji or nextWord.kana) or "a card") .. ".",
            Theme.colors.teal, 4)
        Save.write(self.save)
    end
end

function Farm:autoPlantAt(index)
    local card = FarmModel.autoPlantSlot(self.save, index)
    if card then
        Save.write(self.save)
        Audio.play("sow", self.save.settings)
        Mood.express("idle", 1.2)
        local word = Cards.wordForCard(card)
        self:addToast("Auto-planted " .. (word and (word.kanji or word.kana) or "a card") .. ".",
            Theme.colors.teal, 3.5)
    else
        Mood.express("what", 2)
        self:showAlert("NO CARDS TO PLANT", "No unplanted cards are available. Visit the merchant for another deck.")
    end
end

function Farm:handleSlot(index)
    local slot = FarmModel.slot(self.save, index)
    if not slot then
        return
    end
    self.selectedSlot = index
    if not slot.unlocked then
        self.expansion = { slotIndex = index, selected = 1 }
        return
    end
    if FarmModel.isMature(self.save, index) then
        self:harvestSlot(index)
        return
    end
    if not slot.serial then
        if self.save.farm.plantingMode == "auto" then
            self:autoPlantAt(index)
            return
        end
        if self:emptySlotUnderCharacter() == index then
            -- The sow deck is already open for this plot.
            return
        end
        local x, y = slotCenter(index)
        self:moveToAndInteract(x, y, { type = "slot", index = index })
        return
    end
    -- Clicking a growing plot starts the same review as the well: every
    -- growing word enters the corridor. The local canteiro quartet is gone.
    self:startPlantSession()
end

function Farm:openExpansion(index)
    self.expansion = { slotIndex = index, selected = 1 }
end

function Farm:infoButtons()
    local canUpgrade = FarmModel.nextCanUpgrade(self.save)
    return {
        overlayButton(
            "planting",
            self.save.farm.plantingMode == "auto" and "Planting: Auto" or "Planting: Manual",
            410
        ),
        overlayButton(
            "can",
            canUpgrade and ("Upgrade can  " .. tostring(canUpgrade.cost)) or "Can maxed",
            410 + OVERLAY_BUTTON_H + OVERLAY_BUTTON_GAP,
            canUpgrade == nil
        ),
        overlayButton(
            "close",
            "Close",
            410 + (OVERLAY_BUTTON_H + OVERLAY_BUTTON_GAP) * 2
        ),
    }
end

function Farm:activateInfoButton(id)
    if id == "planting" then
        self:togglePlantingMode()
    elseif id == "can" then
        self:buyCanUpgrade()
    elseif id == "close" then
        self.showInfo = false
    end
end

function Farm:expansionButtons()
    return {
        overlayButton("cancel", "Cancel", 424),
        overlayButton("buy", "Buy slot", 424 + OVERLAY_BUTTON_H + OVERLAY_BUTTON_GAP),
    }
end

function Farm:buyExpansionSlot()
    local ok, errorMessage = FarmModel.buySlot(self.save, self.expansion.slotIndex)
    if ok then
        Save.write(self.save)
        self.expansion = nil
        Mood.express("ohhhh", 2.3)
        Audio.play("bloom", self.save.settings)
        self:addToast("New slot unlocked!", Theme.colors.teal, 4)
    else
        Mood.express("sad", 1.8)
        if errorMessage == "Not enough sunlight." then
            local price = FarmModel.slotPrice(self.save)
            local missing = math.max(0, price - (self.save.sunlight or 0))
            self:showAlert("NOT ENOUGH SUNLIGHT",
                "This farm slot costs " .. tostring(price) .. " sunlight. You need "
                .. tostring(missing) .. " more.")
        else
            self:showAlert("CAN'T UNLOCK THIS SLOT",
                errorMessage or "This slot cannot be unlocked right now.")
        end
    end
end

function Farm:activateExpansionButton(id)
    if id == "cancel" then
        self.expansion = nil
    elseif id == "buy" then
        self:buyExpansionSlot()
    end
end

function Farm:buyCanUpgrade()
    local upgrade, errorMessage = FarmModel.buyCanUpgrade(self.save)
    if not upgrade then
        Mood.express("sad", 1.8)
        local nextUpgrade = FarmModel.nextCanUpgrade(self.save)
        if nextUpgrade and (self.save.sunlight or 0) < nextUpgrade.cost then
            local missing = math.max(0, nextUpgrade.cost - (self.save.sunlight or 0))
            self:showAlert("NOT ENOUGH SUNLIGHT",
                "The next watering can costs " .. tostring(nextUpgrade.cost)
                .. " sunlight. You need " .. tostring(missing) .. " more.")
        else
            self:showAlert("CAN'T UPGRADE THE CAN",
                errorMessage or "The watering can cannot be upgraded right now.")
        end
        return
    end
    Save.write(self.save)
    Mood.express("ohhhh", 2.3)
    Audio.play("bloom", self.save.settings)
    self:addToast("Watering can upgraded to " .. tostring(upgrade.capacity) .. " water.", Theme.colors.teal, 4)
end

function Farm:togglePlantingMode()
    if self.save.farm.plantingMode == "auto" then
        FarmModel.setPlantingMode(self.save, "manual")
        self:addToast("Planting mode: manual.", Theme.colors.inkSoft, 3)
        Audio.play("click", self.save.settings)
    else
        FarmModel.setPlantingMode(self.save, "auto")
        local planted = FarmModel.autoPlantAll(self.save)
        if planted and planted > 0 then
            Audio.play("sow", self.save.settings)
        end
        self:addToast("Planting mode: automatic.", Theme.colors.teal, 3)
    end
    Mood.express("idle", 1.2)
    Save.write(self.save)
end

function Farm:nearestInteraction()
    local best, bestDistance = nil, 45
    for index = 1, 36 do
        local x, y = slotCenter(index)
        local distance = math.sqrt((self.character.x - x) ^ 2 + (self.character.y - y) ^ 2)
        if distance < bestDistance then
            bestDistance = distance
            best = { type = "slot", index = index }
        end
    end
    local wellX, wellY = WELL.x, WELL.y
    local d = math.sqrt((self.character.x - wellX) ^ 2 + (self.character.y - wellY) ^ 2)
    if d < 98 then
        return { type = "well" }
    end
    if Util.pointInRect(self.character.x, self.character.y, MERCHANT.x - 30, MERCHANT.y - 30, MERCHANT.w + 60, MERCHANT.h + 60) then
        return { type = "merchant" }
    end
    return best
end

function Farm:interact()
    local nearest = self:nearestInteraction()
    if not nearest then
        Mood.express("what", 1.8)
        self:showAlert("TOO FAR AWAY", "Walk closer to a slot, the well or the merchant.")
        return
    end
    if nearest.type == "slot" then
        self:handleSlot(nearest.index)
    elseif nearest.type == "well" then
        self:startWellSession()
    elseif nearest.type == "merchant" then
        self:openShop()
    end
end

function Farm:moveToAndInteract(targetX, targetY, pending)
    self.target = { x = targetX, y = targetY }
    self.pending = pending
end

function Farm:mousepressed(x, y, button)
    if button ~= 1 then
        return
    end
    if self:blockedByOverlay(x, y, button) then
        return
    end

    if self:handleModalMouse(x, y) then
        return
    end

    if self:handleSowDeckClick(x, y) then
        return
    end

    if Util.pointInRect(x, y, 0, 0, 80, 110) then
        self:goMenu()
        return
    end
    if Util.pointInRect(x, y, 1140, 10, 100, 100) then
        self:openBook()
        return
    end
    if Util.pointInRect(x, y, 1030, 20, 68, 80) then
        self:openReview()
        return
    end
    if Util.pointInRect(x, y, 690, 20, 250, 90) then
        self.showInfo = not self.showInfo
        if self.showInfo then
            self.infoSelected = 1
        end
        return
    end

    for index = 1, 36 do
        local sx, sy, sw, sh = slotRect(index)
        if Util.pointInRect(x, y, sx, sy, sw, sh) then
            local cx, cy = slotCenter(index)
            local distance = math.sqrt((self.character.x - cx) ^ 2 + (self.character.y - cy) ^ 2)
            if distance <= 66 then
                self:handleSlot(index)
            else
                -- A planted slot is solid, so stop just in front of the plant.
                local slot = FarmModel.slot(self.save, index)
                local offset = (slot and slot.unlocked and slot.serial) and 44 or 18
                self:moveToAndInteract(cx, cy + offset, { type = "slot", index = index })
            end
            return
        end
    end

    if Util.pointInRect(x, y, WELL.x - WELL.r, WELL.y - WELL.r, WELL.r * 2, WELL.r * 2) then
        self:moveToAndInteract(WELL.x - 60, WELL.y + 45, { type = "well" })
        return
    end
    if Util.pointInRect(x, y, MERCHANT.x, MERCHANT.y, MERCHANT.w, MERCHANT.h) then
        self:moveToAndInteract(MERCHANT.x + MERCHANT.w / 2, MERCHANT.y + MERCHANT.h + 22, { type = "merchant" })
    end
end

function Farm:handleModalMouse(x, y)
    if self.showInfo then
        for _, button in ipairs(self:infoButtons()) do
            if Util.pointInRect(x, y, button.x, button.y, button.w, button.h) then
                self:activateInfoButton(button.id)
                return true
            end
        end
        if not Util.pointInRect(x, y, OVERLAY_CENTER_X - 370, 110, 740, 500) then
            self.showInfo = false
        end
        return true
    end

    if self.expansion then
        for _, button in ipairs(self:expansionButtons()) do
            if Util.pointInRect(x, y, button.x, button.y, button.w, button.h) then
                self:activateExpansionButton(button.id)
                return true
            end
        end
        return true
    end

    return false
end

function Farm:mousemoved(x, y)
    self.mx = x
    self.my = y
    Alert:mousemoved(x, y)
    Book:mousemoved(x, y)
    Shop:mousemoved(x, y)
    Review:mousemoved(x, y)
end

function Farm:wheelmoved(dx, dy)
    if Alert.isOpen then
        return
    end
    if Book.isOpen then
        Book:wheelmoved(dx, dy)
        return
    end
    if Review.isOpen then
        Review:wheelmoved(dx, dy)
        return
    end
    if self.sowDeck and not self.sowDeck.closing and self.my >= SOW.titleY then
        self:changeSowDeckPage(dy > 0 and 1 or -1, 1)
    end
end

function Farm:keypressed(key)
    if Alert.isOpen then
        Alert:keypressed(key)
        return
    end
    if Book.isOpen then
        Book:keypressed(key)
        return
    end
    if Shop.isOpen then
        Shop:keypressed(key)
        return
    end
    if Review.isOpen then
        Review:keypressed(key)
        return
    end
    if self.showInfo then
        local buttons = self:infoButtons()
        self.infoSelected = self.infoSelected or 1
        if key == "escape" or key == "i" then
            self.showInfo = false
        elseif key == "up" or key == "w" or key == "left" or key == "a" then
            repeat
                self.infoSelected = ((self.infoSelected - 2) % #buttons) + 1
            until not buttons[self.infoSelected].disabled
        elseif key == "down" or key == "s" or key == "right" or key == "d" then
            repeat
                self.infoSelected = (self.infoSelected % #buttons) + 1
            until not buttons[self.infoSelected].disabled
        elseif key == "return" or key == "kpenter" or key == "space" then
            local button = buttons[self.infoSelected]
            if button and not button.disabled then
                self:activateInfoButton(button.id)
            end
        end
        return
    end
    if self.expansion then
        local buttons = self:expansionButtons()
        self.expansion.selected = self.expansion.selected or 1
        if key == "escape" then
            self.expansion = nil
        elseif key == "up" or key == "w" or key == "left" or key == "a" then
            self.expansion.selected = ((self.expansion.selected - 2) % #buttons) + 1
        elseif key == "down" or key == "s" or key == "right" or key == "d" then
            self.expansion.selected = (self.expansion.selected % #buttons) + 1
        elseif key == "return" or key == "kpenter" or key == "space" then
            self:activateExpansionButton(buttons[self.expansion.selected].id)
        end
        return
    end

    if key == "e" then
        self:interact()
    elseif key == "b" then
        self:openBook()
    elseif key == "m" then
        self:openShop()
    elseif key == "v" then
        self:openReview()
    elseif key == "c" then
        self:openCards()
    elseif key == "i" then
        self.showInfo = true
        self.infoSelected = 1
    elseif key == "escape" then
        self:goMenu()
    end
end

function Farm:textinput(text)
    if Review.isOpen then
        Review:textinput(text)
    end
end

local function bargeText(text, x, y, size, color)
    love.graphics.setFont(Theme.bargeFont(size))
    Theme.setColor(color)
    love.graphics.print(text, x, y)
end

function Farm:drawHUD()
    FarmArt.drawTopBar()

    local hudText = Theme.dark and HUD_TEXT_LIGHT or HUD_TEXT
    local menuHover = Util.pointInRect(self.mx, self.my, 38, 24, 46, 46)
    Theme.iconArrow(44, 30, 34, hudText, "left")

    FarmArt.drawIcon("icon_water", 105, 30, 58, 50)
    bargeText(tostring(FarmModel.waterLevel(self.save)), 182, 19, 60, hudText)

    FarmArt.drawIcon("icon_flame", 300, 30, 58, 50)
    bargeText(tostring(self.save.streak or 0), 377, 19, 60, hudText)

    FarmArt.drawIcon("icon_coin", 520, 30, 64, 60)
    bargeText(Util.formatNumber(self.save.sunlight or 0), 600, 19, 60, hudText)

    local level = FarmModel.levelForXp(self.save.xp or 0)
    local levelHover = Util.pointInRect(self.mx, self.my, 830, 20, 200, 90)
    bargeText("LVL. " .. tostring(level), 850, 19, 60, hudText)

    local reviewHover = Util.pointInRect(self.mx, self.my, 1030, 20, 68, 80)
    local bookHover = Util.pointInRect(self.mx, self.my, 1140, 10, 100, 100)
    FarmArt.drawIcon("icon_search", 1038, 40, 48, 50, nil, Theme.dark and { 1, 1, 1 } or nil)
    FarmArt.drawIcon("icon_book", 1158, 30, 66, 68)

    if menuHover then
        Theme.drawTooltip("Menu", 62, 100, 17)
    elseif reviewHover then
        Theme.drawTooltip("Review Zone  (V)", 1062, 100, 17)
    elseif bookHover then
        Theme.drawTooltip("Book  (B)", 1190, 100, 17)
    elseif levelHover then
        Theme.drawTooltip("Farm info  (I)", 930, 100, 17)
    end
end

function Farm:drawFarm()
    -- Layer order: grass -> ground -> wall shadow -> canteiro -> wall
    -- -> side scene -> depth-sorted plants and character (sorted by feet).
    FarmArt.drawGround()

    for index = 1, 36 do
        local x, y, w, h = slotRect(index)
        local slot = FarmModel.slot(self.save, index)
        local hover = Util.pointInRect(self.mx, self.my, x, y, w, h)
        local selected = self.selectedSlot == index
        FarmArt.drawGridTile(x, y, w, h, slot.unlocked, hover, selected)

        if not slot.unlocked then
            if hover then
                Theme.text(tostring(FarmModel.slotPrice(self.save)), x, y + h - 15, 9, Theme.colors.ink, w, "center")
            end
        elseif not slot.serial and hover then
            Theme.text("+", x, y + h * 0.22 + 1, 22, Theme.withAlpha(Theme.colors.ink, 0.45), w, "center")
            Theme.text("+", x, y + h * 0.22, 22, Theme.colors.ink, w, "center")
        end
    end

    FarmArt.drawWall()
    FarmArt.drawSideScene(self.time)

    local drawables = {}

    for index = 1, 36 do
        local slot = FarmModel.slot(self.save, index)
        if slot.unlocked and slot.serial then
            local card = self.save.cards[slot.serial]
            local word = Cards.wordForCard(card)
            if card and word then
                local x, y, w, h = slotRect(index)
                local progress = Cards.ensureProgress(self.save, card.wordId)
                local target = progress.target or 10
                local stage = SRS.stageFor(progress, target)
                local tileHover = Util.pointInRect(self.mx, self.my, x, y, w, h)
                local mature = FarmModel.isMature(self.save, index)

                -- Plants and the gardener share one depth pass sorted by their
                -- feet, so a tree in front of the character occludes them.
                drawables[#drawables + 1] = {
                    y = y + h * 0.80,
                    order = index,
                    draw = function()
                        FarmArt.drawPlant(stage, x, y, w, h, self.time, index)

                        if mature and tileHover then
                            love.graphics.setColor(1, 0.92, 0.55, 0.9)
                            love.graphics.circle("fill", x + w / 2, y - 7, 9)
                            Theme.iconSun(x + w / 2 - 7, y - 15, 14, Theme.colors.brownDark)
                        end
                    end,
                }
            end
        end
    end

    drawables[#drawables + 1] = {
        y = self.character.y,
        order = 1000,
        draw = function()
            FarmArt.drawCharacter(
                self.character.x,
                self.character.y,
                self.character.moving,
                self.character.time,
                1,
                self.save.settings.characterColor,
                Mood.current(),
                nil,
                self.character.direction
            )
        end,
    }

    table.sort(drawables, function(a, b)
        if a.y == b.y then
            return a.order < b.order
        end
        return a.y < b.y
    end)

    for _, drawable in ipairs(drawables) do
        drawable.draw()
    end

    local nearest = self:nearestInteraction()
    if nearest and not self.sowDeck then
        local label
        local nearestSlot
        if nearest.type == "slot" then
            nearestSlot = FarmModel.slot(self.save, nearest.index)
            if not nearestSlot.unlocked then
                label = "Unlock slot (" .. FarmModel.slotPrice(self.save) .. " sunlight)"
            elseif FarmModel.isMature(self.save, nearest.index) then
                label = "Harvest tree"
            elseif not nearestSlot.serial then
                label = "Plant a seed"
            elseif FarmModel.waterLevel(self.save) <= 0 then
                label = "Can empty — refill at the well"
            else
                label = "Water all plants"
            end
        elseif nearest.type == "well" then
            label = "Refill can and water"
        else
            label = "Open merchant"
        end
        local hint = "E  " .. label
        Theme.setFont(11)
        local width = Theme.measure(hint, 11) + 28
        Theme.panel((Theme.BASE_W - width) / 2, 686, width, 26, 13,
            Theme.withAlpha(Theme.colors.cream, 0.94), 0.10, Theme.withAlpha(Theme.colors.ink, 0.16))
        Theme.text(hint, 0, 693, 11, Theme.colors.ink, Theme.BASE_W, "center")
    end

end

function Farm:drawPlantWordLabel()
    local index = self:slotUnderCharacter()
    if not index then
        return
    end

    local slot = FarmModel.slot(self.save, index)
    local card = slot and slot.serial and self.save.cards[slot.serial]
    local word = Cards.wordForCard(card)
    if not word then
        return
    end

    local progress = Cards.ensureProgress(self.save, card.wordId)
    local text = Display.optionText(word, progress, self.save.settings)
    if not text or text == "" then
        return
    end

    local x, y, w, h = slotRect(index)
    local stage = SRS.stageFor(progress, progress.target or 10)
    local plantTop = FarmArt.plantTop(stage, x, y, w, h)
    local anchorTop = math.min(plantTop, self.character.y - WORD_LABEL_HEAD_CLEARANCE)

    local fontSize = 16
    local textHeight = Theme.font(fontSize):getHeight()
    local labelW = math.max(46, Theme.measure(text, fontSize) + 24)
    local labelH = textHeight + 10
    local labelX = Util.clamp(x + w / 2 - labelW / 2, 8, Theme.BASE_W - labelW - 8)
    local labelY = math.max(WORD_LABEL_MIN_Y, anchorTop - labelH - 10)

    Theme.setColor(Theme.withAlpha(Theme.colors.ink, 0.22))
    love.graphics.rectangle("fill", labelX + 2, labelY + 3, labelW, labelH, 8, 8)
    Theme.setColor(Theme.colors.cream)
    love.graphics.rectangle("fill", labelX, labelY, labelW, labelH, 8, 8)
    Theme.setColor(Theme.colors.ink)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", labelX + 0.75, labelY + 0.75, labelW - 1.5, labelH - 1.5, 8, 8)
    Theme.text(
        text,
        labelX,
        labelY + (labelH - textHeight) / 2 - 1,
        fontSize,
        Theme.colors.ink,
        labelW,
        "center"
    )
end

local function drawOverlayBackdrop()
    love.graphics.setColor(0.01, 0.04, 0.04, 0.66)
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)
end

-- Mirrors the title screen's word buttons so confirmations feel identical.
local function drawOverlayWord(button, focus, time)
    local font = Theme.boldFont(OVERLAY_BUTTON_SIZE)
    local label = button.label:upper()
    local textHeight = font:getHeight()
    local textX = button.x
    local textY = button.y + (button.h - textHeight) / 2 - 1
    local radius = 10

    if button.disabled then
        focus = 0
    end

    if focus > 0.01 then
        local breathe = 0.86 + math.sin((time or 0) * 2.2) * 0.08
        love.graphics.setColor(1, 1, 1, breathe * focus)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", button.x + 1, button.y + 1, button.w - 2, button.h - 2,
            radius, radius)
    end

    love.graphics.setFont(font)
    local color = button.disabled and { 1, 1, 1, 0.34 } or { 1, 1, 1, 0.72 + 0.28 * focus }
    Theme.setColor(color)
    love.graphics.printf(label, textX, textY, button.w, "center")
end

local function drawOverlayButtons(self, buttons, selected)
    local hovered = nil
    for index, button in ipairs(buttons) do
        if Util.pointInRect(self.mx, self.my, button.x, button.y, button.w, button.h) then
            hovered = index
        end
    end
    for index, button in ipairs(buttons) do
        local focus = (hovered == index or (not hovered and index == selected))
            and not button.disabled
        drawOverlayWord(button, focus and 1 or 0, self.time)
    end
end

function Farm:drawInfoPanel()
    if not self.showInfo then
        return
    end

    drawOverlayBackdrop()

    local white = { 1, 1, 1, 1 }
    Theme.textWithFont("FARM INFO", Theme.BOLD_FONT_PATH,
        OVERLAY_CENTER_X - 320, 150, OVERLAY_TITLE_SIZE, white, 640, "center")
    Theme.text("Your garden at a glance.", OVERLAY_CENTER_X - 320, 192, 14,
        { 1, 1, 1, 0.68 }, 640, "center")

    local level = FarmModel.levelForXp(self.save.xp or 0)
    Theme.text("Farm level " .. tostring(level), OVERLAY_CENTER_X - 320, 244, 20, white, 640, "center")
    Theme.text(
        "XP " .. tostring(self.save.xp or 0) .. "  ·  next level at " .. tostring(level * 100),
        OVERLAY_CENTER_X - 320,
        276,
        12,
        { 1, 1, 1, 0.65 },
        640,
        "center"
    )

    local barWidth = 420
    local barX = OVERLAY_CENTER_X - barWidth / 2
    love.graphics.setColor(1, 1, 1, 0.18)
    love.graphics.rectangle("fill", barX, 300, barWidth, 7, 3.5, 3.5)
    local progress = ((self.save.xp or 0) % 100) / 100
    if progress > 0 then
        love.graphics.setColor(1, 1, 1, 0.88)
        love.graphics.rectangle("fill", barX, 300, barWidth * progress, 7, 3.5, 3.5)
    end

    Theme.text(
        "Slots " .. FarmModel.unlockedCount(self.save) .. "/36  ·  Next slot "
        .. FarmModel.slotPrice(self.save) .. " sunlight",
        OVERLAY_CENTER_X - 320,
        326,
        13,
        { 1, 1, 1, 0.82 },
        640,
        "center"
    )
    Theme.text(
        "Water " .. FarmModel.waterLevel(self.save) .. " / "
        .. tostring(self.save.farm.canCapacity or 10) .. "  ·  Planting "
        .. (self.save.farm.plantingMode == "auto" and "automatic" or "manual"),
        OVERLAY_CENTER_X - 320,
        356,
        13,
        { 1, 1, 1, 0.82 },
        640,
        "center"
    )

    drawOverlayButtons(self, self:infoButtons(), self.infoSelected or 1)
end

function Farm:drawExpansion()
    if not self.expansion then
        return
    end

    drawOverlayBackdrop()

    local white = { 1, 1, 1, 1 }
    Theme.textWithFont("UNLOCK SLOT?", Theme.BOLD_FONT_PATH,
        OVERLAY_CENTER_X - 320, 190, OVERLAY_TITLE_SIZE, white, 640, "center")
    Theme.text("MERCHANT EXPANSION", OVERLAY_CENTER_X - 320, 232, 13,
        { 1, 1, 1, 0.62 }, 640, "center")
    Theme.text("Slot #" .. tostring(self.expansion.slotIndex), OVERLAY_CENTER_X - 320, 280, 20,
        white, 640, "center")
    Theme.text("Price: " .. tostring(FarmModel.slotPrice(self.save)) .. " sunlight",
        OVERLAY_CENTER_X - 320, 314, 16, { 1, 1, 1, 0.88 }, 640, "center")
    Theme.text("The slot becomes a plantable position on the 6×6 farm.",
        OVERLAY_CENTER_X - 320, 348, 11, { 1, 1, 1, 0.62 }, 640, "center")

    drawOverlayButtons(self, self:expansionButtons(), self.expansion.selected or 1)
end

function Farm:drawToasts()
    for index, toast in ipairs(self.toasts) do
        local alpha = 1
        if toast.age < 0.18 then
            alpha = toast.age / 0.18
        elseif toast.age > toast.duration - 0.35 then
            alpha = math.max(0, (toast.duration - toast.age) / 0.35)
        end
        Theme.setFont(13)
        local width = math.min(760, Theme.measure(toast.text, 13) + 48)
        local x = (Theme.BASE_W - width) / 2
        local y = 136 + (index - 1) * 34
        love.graphics.setColor(0.01, 0.04, 0.04, 0.62 * alpha)
        love.graphics.rectangle("fill", x, y, width, 28, 6, 6)
        local accent = toast.color
        if (accent[1] + accent[2] + accent[3]) / 3 < 0.35 then
            accent = { 0.95, 0.95, 0.95, 1 }
        end
        Theme.setColor(Theme.withAlpha(accent, alpha))
        love.graphics.rectangle("fill", x + 9, y + 7, 3, 14, 1.5, 1.5)
        Theme.text(toast.text, x + 21, y + 6, 13, Theme.withAlpha({ 1, 1, 1 }, 0.94 * alpha), width - 30)
    end
end

function Farm:draw()
    self:drawFarm()
    self:drawHUD()
    self:drawPlantWordLabel()
    self:drawSowDeck()
    self:drawInfoPanel()
    self:drawToasts()
    self:drawExpansion()

    if Book.isOpen then
        Book:draw()
    end
    if Review.isOpen then
        Review:draw()
    end
    if Shop.isOpen then
        Shop:draw()
    end
    Alert:draw()
end

return Farm
