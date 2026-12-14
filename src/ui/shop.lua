local Theme = require("src.theme")
local Util = require("src.util")
local Cards = require("src.cards")
local Challenge = require("src.merchant_challenge")
local Save = require("src.save")
local Audio = require("src.audio")
local Alert = require("src.ui.alert")
local BoosterArt = require("src.data.booster_art")

local Shop = {
    isOpen = false,
}

local CARD_W = 280
local CARD_H = 300
local CARD_Y = 120
local CARD_X = { 190, 500, 810 }
local PRICE_Y = 438
local STATUS_Y = 492
local CARD_HIT_BOTTOM = 532
local PRACTICE = { x = 300, y = 556, w = 680, h = 44 }

local imageCache = {}
local coinImage

local function loadImage(path)
    if imageCache[path] == nil then
        local ok, image = pcall(love.graphics.newImage, path)
        if ok and image then
            image:setFilter("linear", "linear")
            imageCache[path] = image
        else
            imageCache[path] = false
        end
    end
    return imageCache[path] or nil
end

local function loadCoin()
    if coinImage == nil then
        coinImage = loadImage("assets/images/farm/icon_coin.png") or false
    end
    return coinImage or nil
end

local function packArt(pack)
    return loadImage(BoosterArt.pathFor(pack))
end

function Shop:open(save, onPurchase, onPractice)
    self.save = save
    self.onPurchase = onPurchase
    self.onPractice = onPractice
    self.isOpen = true
    self.mx = -100
    self.my = -100
    self.shakeId = nil
    self.shakeTimer = 0
    self.offers = Cards.shopOffers(save, 3)
    self.practicePack = Challenge.canOfferTest(save) and Challenge.rewardPack(save) or nil
end

function Shop:close()
    self.isOpen = false
    self.shakeId = nil
    self.shakeTimer = 0
end

function Shop:startShake(packId)
    self.shakeId = packId
    self.shakeTimer = 0.42
end

function Shop:showNotice(title, message)
    Alert:open({
        title = title,
        message = message,
        button = "OK",
        settings = self.save and self.save.settings,
    })
end

function Shop:update(dt)
    self.shakeTimer = self.shakeTimer or 0
    if self.shakeTimer > 0 then
        self.shakeTimer = math.max(0, self.shakeTimer - dt)
        if self.shakeTimer == 0 then
            self.shakeId = nil
        end
    end
end

function Shop:buy(packId)
    local cards, errorMessage = Cards.buyPack(self.save, packId)
    if not cards then
        self:startShake(packId)
        self:showNotice("CAN'T BUY THIS DECK", errorMessage or "This deck cannot be bought right now.")
        return
    end

    Save.write(self.save)
    Audio.play("bloom", self.save.settings)
    local pack = Cards.pack(packId)
    local onPurchase = self.onPurchase
    self:close()
    if onPurchase then
        onPurchase(pack, cards)
    end
end

function Shop:cardAt(x, y)
    if y < CARD_Y or y > CARD_HIT_BOTTOM then
        return nil
    end
    for index, pack in ipairs(self.offers or {}) do
        local cardX = CARD_X[index]
        if cardX and x >= cardX and x <= cardX + CARD_W then
            return pack, index
        end
    end
    return nil
end

function Shop:mousepressed(x, y, button)
    if not self.isOpen or button ~= 1 or Alert.isOpen then
        return
    end

    if self.practicePack and self.onPractice
        and Util.pointInRect(x, y, PRACTICE.x, PRACTICE.y, PRACTICE.w, PRACTICE.h)
    then
        Audio.play("confirm", self.save.settings)
        local onPractice = self.onPractice
        self:close()
        if onPractice then
            onPractice(self.practicePack)
        end
        return
    end

    local pack = self:cardAt(x, y)
    if pack then
        if (self.save.sunlight or 0) < (pack.price or 0) then
            local missing = (pack.price or 0) - (self.save.sunlight or 0)
            self:startShake(pack.id)
            self:showNotice("NOT ENOUGH SUNLIGHT",
                "You need " .. tostring(missing) .. " more sunlight to buy this deck.")
        else
            self:buy(pack.id)
        end
        return
    end

    -- There is no close button: clicking the dimmed field outside the three
    -- decks (or outside the practice line) dismisses the merchant.
    self:close()
end

function Shop:mousemoved(x, y)
    self.mx = x
    self.my = y
end

function Shop:keypressed(key)
    if not self.isOpen or Alert.isOpen then
        return
    end
    if key == "escape" then
        self:close()
    end
end

local function shakeOffset(self, packId)
    if self.shakeId ~= packId or self.shakeTimer <= 0 then
        return 0
    end
    local progress = self.shakeTimer / 0.42
    return math.sin(self.shakeTimer * 62) * 7 * progress
end

local function drawPrice(self, pack, x, hover)
    local coin = loadCoin()
    local price = tostring(pack.price or 0)
    local font = Theme.bargeFont(30)
    local coinSize = 30
    local gap = 9
    local coinSpace = coin and (coinSize + gap) or 0
    local textWidth = font:getWidth(price)
    local totalWidth = coinSpace + textWidth
    local startX = x + (CARD_W - totalWidth) / 2
    local textY = PRICE_Y - font:getHeight() * 0.5 + 2

    -- The hover chip goes behind both the coin and the number. Drawing it on
    -- top hid the coin and made the hover state look broken.
    if hover then
        local padX, padY = 12, 5
        local chipHeight = math.max(font:getHeight(), coinSize) + padY * 2
        local chipY = PRICE_Y - chipHeight / 2 + 2
        Theme.setColor(Theme.dark and Theme.colors.creamDeep or Theme.colors.ink)
        love.graphics.rectangle("fill", startX - padX, chipY,
            totalWidth + padX * 2, chipHeight, chipHeight / 2, chipHeight / 2)
    end

    if coin then
        local imageWidth, imageHeight = coin:getDimensions()
        local scale = coinSize / math.max(imageWidth, imageHeight)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(coin, startX, PRICE_Y - coinSize / 2 + 2, 0, scale, scale)
    end

    love.graphics.setFont(font)
    local textColor
    if hover then
        textColor = Theme.dark and Theme.colors.ink or Theme.colors.white
    else
        textColor = Theme.withAlpha(Theme.colors.ink, 0.78)
    end
    Theme.setColor(textColor)
    love.graphics.print(price, startX + coinSpace, textY)
end

local function packState(self, pack)
    local missing = math.max(0, (pack.price or 0) - (self.save.sunlight or 0))
    if missing <= 0 then
        return "buy", 0
    end
    return "need", missing
end

local function drawDeckCard(self, pack, index)
    local x = CARD_X[index]
    local hover = Util.pointInRect(self.mx, self.my, x, CARD_Y, CARD_W,
        CARD_HIT_BOTTOM - CARD_Y)
    local offset = shakeOffset(self, pack.id)
    local image = packArt(pack)
    local state, missing = packState(self, pack)

    if image then
        local imageWidth, imageHeight = image:getDimensions()
        local baseScale = CARD_W / math.max(imageWidth, imageHeight)
        local zoom = hover and 1.075 or 1
        local scale = baseScale * zoom
        local drawX = x + CARD_W / 2 + offset
        local drawY = CARD_Y + CARD_H / 2

        love.graphics.setColor(0, 0, 0, 0.22)
        love.graphics.draw(image, drawX + 5, drawY + 7, 0, scale, scale,
            imageWidth / 2, imageHeight / 2)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(image, drawX, drawY, 0, scale, scale,
            imageWidth / 2, imageHeight / 2)
    else
        love.graphics.setColor(Theme.withAlpha(Theme.colors.cream, 0.88))
        love.graphics.rectangle("fill", x + offset, CARD_Y, CARD_W, CARD_W, 18, 18)
        Theme.text(pack.id, x + offset, CARD_Y + CARD_W * 0.42, 40, Theme.colors.ink, CARD_W, "center")
    end

    Theme.setColor(Theme.withAlpha(Theme.colors.cream, 0.94))
    love.graphics.rectangle("fill", x + offset + 8, CARD_Y + 8, 70, 22, 11, 11)
    Theme.text(pack.id, x + offset + 8, CARD_Y + 11, 11,
        Theme.withAlpha(Theme.colors.ink, 0.82), 70, "center")
    drawPrice(self, pack, x + offset, hover)

    if state == "buy" then
        local pillW, pillH = 108, 28
        local pillX = x + offset + (CARD_W - pillW) / 2
        local pillY = STATUS_Y - 4
        Theme.setColor(hover and Theme.colors.teal
            or Theme.withAlpha(Theme.colors.teal, 0.14))
        love.graphics.rectangle("fill", pillX, pillY, pillW, pillH, pillH / 2, pillH / 2)
        Theme.text("BUY", x + offset, pillY + 4, 14,
            hover and Theme.colors.cream or Theme.colors.ink, CARD_W, "center")
    else
        Theme.text("NEED " .. tostring(missing) .. " MORE", x + offset, STATUS_Y, 10,
            Theme.withAlpha(Theme.colors.ink, 0.55), CARD_W, "center")
    end
end

function Shop:draw()
    if not self.isOpen then
        return
    end

    if Theme.dark then
        love.graphics.setColor(0.005, 0.005, 0.005, 0.84)
    else
        love.graphics.setColor(0.98, 0.98, 0.98, 0.88)
    end
    love.graphics.rectangle("fill", 0, 0, Theme.BASE_W, Theme.BASE_H)

    for index, pack in ipairs(self.offers or {}) do
        drawDeckCard(self, pack, index)
    end

    if #(self.offers or {}) == 0 then
        Theme.text("No decks available at your level yet.", 0, 270, 24,
            Theme.withAlpha(Theme.colors.ink, 0.78), Theme.BASE_W, "center")
        Theme.text("Master the words you already own to unlock the next band.", 0, 306, 13,
            Theme.withAlpha(Theme.colors.ink, 0.55), Theme.BASE_W, "center")
    end

    if self.practicePack and self.onPractice then
        local hover = Util.pointInRect(self.mx, self.my, PRACTICE.x, PRACTICE.y,
            PRACTICE.w, PRACTICE.h)
        local font = Theme.bargeFont(22)
        local label = "TEST WITH THE MERCHANT"
        local textWidth = font:getWidth(label)
        local textX = PRACTICE.x + (PRACTICE.w - textWidth) / 2
        local textY = PRACTICE.y + (PRACTICE.h - font:getHeight()) / 2

        love.graphics.setFont(font)
        Theme.setColor(hover and Theme.colors.ink or Theme.withAlpha(Theme.colors.ink, 0.68))
        love.graphics.print(label, textX, textY)

        Theme.setColor(Theme.withAlpha(Theme.colors.ink, hover and 0.85 or 0.30))
        love.graphics.setLineWidth(2)
        love.graphics.line(textX, textY + font:getHeight() - 2, textX + textWidth,
            textY + font:getHeight() - 2)
    end
end

return Shop
