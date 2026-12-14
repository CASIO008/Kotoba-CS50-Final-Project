local json = require("lib.json")
local Util = require("src.util")

local WindowSettings = {}

WindowSettings.FILE = "window.json"
WindowSettings.MIN_WIDTH = 800
WindowSettings.MIN_HEIGHT = 450

WindowSettings.PRESETS = {
    { label = "Compact", width = 800, height = 450 },
    { label = "Small", width = 960, height = 540 },
    { label = "Medium", width = 1152, height = 648 },
    { label = "Large", width = 1280, height = 720 },
    { label = "Wide", width = 1600, height = 900 },
}

local state = {
    width = 960,
    height = 540,
    fullscreen = false,
    x = nil,
    y = nil,
}

local timer = 0
local changeGuard = 0
local pendingPosition = nil

local function beginChange()
    changeGuard = 0.6
end

local function sanitize()
    state.width = Util.clamp(math.floor(tonumber(state.width) or 960), WindowSettings.MIN_WIDTH, 3840)
    state.height = Util.clamp(math.floor(tonumber(state.height) or 540), WindowSettings.MIN_HEIGHT, 2160)
    state.fullscreen = state.fullscreen == true
    state.x = tonumber(state.x)
    state.y = tonumber(state.y)
end

local function modeFlags(fullscreen)
    return {
        fullscreen = fullscreen == true,
        fullscreentype = "desktop",
        resizable = true,
        minwidth = WindowSettings.MIN_WIDTH,
        minheight = WindowSettings.MIN_HEIGHT,
        highdpi = true,
        msaa = 4,
        vsync = 1,
    }
end

function WindowSettings.load()
    local contents = love.filesystem.read(WindowSettings.FILE)
    if not contents or contents == "" then
        sanitize()
        return
    end

    local ok, decoded = pcall(json.decode, contents)
    if ok and type(decoded) == "table" then
        state.width = decoded.width or state.width
        state.height = decoded.height or state.height
        state.fullscreen = decoded.fullscreen
        state.x = decoded.x
        state.y = decoded.y
    end
    sanitize()
end

function WindowSettings.save()
    local data = {
        width = state.width,
        height = state.height,
        fullscreen = state.fullscreen,
        x = state.x,
        y = state.y,
    }
    pcall(love.filesystem.write, WindowSettings.FILE, json.encode(data))
end

function WindowSettings.apply()
    love.window.setMode(state.width, state.height, modeFlags(state.fullscreen))
    if not state.fullscreen and state.x and state.y then
        love.window.setPosition(state.x, state.y)
    end
end

function WindowSettings.label()
    return tostring(state.width) .. " × " .. tostring(state.height)
end

function WindowSettings.getSize()
    return state.width, state.height
end

function WindowSettings.isFullscreen()
    return state.fullscreen
end

function WindowSettings.setSize(width, height)
    beginChange()
    if state.fullscreen then
        state.fullscreen = false
    end

    state.width = Util.clamp(math.floor(width), WindowSettings.MIN_WIDTH, 3840)
    state.height = Util.clamp(math.floor(height), WindowSettings.MIN_HEIGHT, 2160)
    local ok = love.window.updateMode(state.width, state.height, modeFlags(false))
    if not ok then
        love.window.setMode(state.width, state.height, modeFlags(false))
    end
    if state.x and state.y then
        pendingPosition = { x = state.x, y = state.y }
        love.window.setPosition(state.x, state.y)
    end
    WindowSettings.save()
end

function WindowSettings.setFullscreen(enabled)
    enabled = enabled == true
    if enabled == state.fullscreen then
        return
    end

    beginChange()
    if enabled then
        local x, y = love.window.getPosition()
        local width, height = love.window.getMode()
        state.x = x
        state.y = y
        state.width = width
        state.height = height
        state.fullscreen = true
        local ok = love.window.updateMode(state.width, state.height, modeFlags(true))
        if not ok then
            love.window.setMode(state.width, state.height, modeFlags(true))
        end
    else
        state.fullscreen = false
        local ok = love.window.updateMode(state.width, state.height, modeFlags(false))
        if not ok then
            love.window.setMode(state.width, state.height, modeFlags(false))
        end
        if state.x and state.y then
            pendingPosition = { x = state.x, y = state.y }
            love.window.setPosition(state.x, state.y)
        end
    end
    WindowSettings.save()
end

function WindowSettings.toggleFullscreen()
    WindowSettings.setFullscreen(not state.fullscreen)
end

function WindowSettings.noteSize(width, height)
    if state.fullscreen or changeGuard > 0 then
        return
    end
    state.width = math.floor(width)
    state.height = math.floor(height)
end

function WindowSettings.notePosition(x, y)
    if state.fullscreen or changeGuard > 0 then
        return
    end
    state.x = math.floor(x)
    state.y = math.floor(y)
end

function WindowSettings.remember()
    if changeGuard > 0 then
        WindowSettings.save()
        return
    end
    if not state.fullscreen then
        local x, y = love.window.getPosition()
        local width, height = love.window.getMode()
        state.x = x
        state.y = y
        state.width = width
        state.height = height
    end
    WindowSettings.save()
end

function WindowSettings.tick(dt)
    dt = dt or 0
    if changeGuard > 0 then
        changeGuard = math.max(0, changeGuard - dt)
        if changeGuard == 0 and pendingPosition then
            love.window.setPosition(pendingPosition.x, pendingPosition.y)
            pendingPosition = nil
        end
        return
    end

    timer = timer + dt
    if timer < 1 then
        return
    end
    timer = 0

    if state.fullscreen then
        return
    end

    local x, y = love.window.getPosition()
    local width, height = love.window.getMode()
    if x ~= state.x or y ~= state.y or width ~= state.width or height ~= state.height then
        state.x = x
        state.y = y
        state.width = width
        state.height = height
        WindowSettings.save()
    end
end

return WindowSettings
