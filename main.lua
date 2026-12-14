local Theme = require("src.theme")
local Save = require("src.save")
local State = require("src.state")
local Audio = require("src.audio")
local WindowSettings = require("src.window_settings")
local Menu = require("src.states.menu")
local Farm = require("src.states.farm")

local canvas
local scale = 1
local offsetX = 0
local offsetY = 0
local smoke

local function recalculateScale()
    local width, height = love.graphics.getDimensions()
    scale = math.min(width / Theme.BASE_W, height / Theme.BASE_H)
    offsetX = (width - Theme.BASE_W * scale) / 2
    offsetY = (height - Theme.BASE_H * scale) / 2
end

local function toVirtual(x, y)
    return (x - offsetX) / scale, (y - offsetY) / scale
end

function love.load(args)
    math.randomseed(os.time())
    WindowSettings.load()
    WindowSettings.apply()
    love.graphics.setDefaultFilter("linear", "linear")
    love.graphics.setLineStyle("smooth")
    love.window.setTitle("Kotoba Garden")

    canvas = love.graphics.newCanvas(Theme.BASE_W, Theme.BASE_H, { dpiscale = 1 })
    canvas:setFilter("linear", "linear")
    recalculateScale()
    Audio.init()

    local save = Save.load()
    Audio.startMusic(save.settings)
    Theme.setMode(save.settings and save.settings.studyBackground)
    local warning = nil
    if Save.lastLoadError then
        warning = "The previous save could not be read, so a new garden was started."
    end

    Menu.loadWarning = warning
    State.switch(Menu, save)

    local smokeRequested = os.getenv("KOTOBA_SMOKE") == "1"
    local integrationRequested = os.getenv("KOTOBA_INTEGRATION") == "1"
    for _, argument in ipairs(args or {}) do
        if argument == "--smoke" then
            smokeRequested = true
        elseif argument == "--integration" then
            integrationRequested = true
        end
    end

    if smokeRequested or integrationRequested then
        love.errorhandler = function(message)
            local trace = debug.traceback(tostring(message), 2)
            pcall(love.filesystem.write, "last_error.txt", trace)
            print(trace)
            return function()
                love.event.quit()
            end
        end
    end

    if integrationRequested then
        local ok, message = pcall(function()
            return require("tests.integration").run()
        end)
        if not ok then
            pcall(love.filesystem.write, "integration_results.txt", "FAIL  integration crashed — " .. tostring(message) .. "\n")
            print(message)
        end
        love.event.quit()
        return
    end

    if smokeRequested then
        smoke = require("tests.smoke")
        smoke:start({
            save = save,
            State = State,
            Menu = Menu,
            Home = Farm,
            Farm = Farm,
        })
    end
end

function love.update(dt)
    dt = math.min(dt or 0, 0.05)
    WindowSettings.tick(dt)
    Audio.update(dt)
    if smoke then
        smoke:update(dt)
    end
    State.update(dt)
end

function love.draw()
    -- love.resize is not fired by love.window.updateMode/setMode, so preset
    -- changes must recalculate the canvas scale on the next frame.
    recalculateScale()

    love.graphics.setCanvas({ canvas, stencil = true })
    love.graphics.clear(Theme.colors.tealDeep[1], Theme.colors.tealDeep[2], Theme.colors.tealDeep[3], 1)
    love.graphics.setBlendMode("alpha")
    State.draw()
    love.graphics.setCanvas()

    love.graphics.clear(0.02, 0.09, 0.10, 1)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(canvas, math.floor(offsetX), math.floor(offsetY), 0, scale, scale)
end

function love.resize(width, height)
    WindowSettings.noteSize(width, height)
    recalculateScale()
    State.resize(width, height)
end

function love.moved(x, y)
    WindowSettings.notePosition(x, y)
end

function love.quit()
    WindowSettings.remember()
end

function love.mousepressed(x, y, button)
    local vx, vy = toVirtual(x, y)
    State.mousepressed(vx, vy, button)
end

function love.mousemoved(x, y, dx, dy)
    local vx, vy = toVirtual(x, y)
    State.mousemoved(vx, vy, dx, dy)
end

function love.mousereleased(x, y, button)
    local vx, vy = toVirtual(x, y)
    State.mousereleased(vx, vy, button)
end

function love.wheelmoved(dx, dy)
    State.wheelmoved(dx, dy)
end

function love.keypressed(key, scancode, isrepeat)
    if key == "f12" then
        local filename = "screenshot_" .. os.date("%Y%m%d_%H%M%S") .. ".png"
        love.graphics.captureScreenshot(function(imageData)
            local ok, message = pcall(function()
                imageData:encode("png", filename)
            end)
            if ok then
                print("Screenshot saved: " .. love.filesystem.getSaveDirectory() .. "/" .. filename)
            else
                print("Screenshot failed: " .. tostring(message))
            end
        end)
        return
    end

    State.keypressed(key, scancode, isrepeat)
end

function love.textinput(text)
    State.textinput(text)
end

function love.textediting(text, start, length)
    State.textediting(text, start, length)
end
