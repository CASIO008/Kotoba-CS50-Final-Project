local Theme = require("src.theme")

local Leaves = {}

local images = {}
local particles = {}
local loaded = false
local elapsed = 0
local blurShader

local COUNT = 24
local SPAWN_X_MIN = 30
local SPAWN_X_MAX = 540
local SPAWN_Y_MIN = -170
local SPAWN_Y_MAX = -30
local FLOOR_Y = Theme.BASE_H + 90
-- Depth-of-field: from one third of the screen down, the particles grow to 3x
-- and blur progressively, so the lower ones read as foreground foliage.
local DEPTH_START = Theme.BASE_H / 3
local DEPTH_RANGE = Theme.BASE_H - DEPTH_START
local MAX_DEPTH_SCALE = 3
local MAX_BLUR = 8.0

local BLUR_SHADER = [[
extern vec2 blurStep;

vec4 sampleLeaf(Image tex, vec2 uv) {
    vec4 c = Texel(tex, uv);
    return vec4(c.rgb * c.a, c.a);
}

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen_coords) {
    vec2 d = blurStep;
    vec4 sum = sampleLeaf(tex, uv) * 0.20;
    sum += sampleLeaf(tex, uv + vec2(d.x * 0.5, 0.0)) * 0.12;
    sum += sampleLeaf(tex, uv - vec2(d.x * 0.5, 0.0)) * 0.12;
    sum += sampleLeaf(tex, uv + vec2(0.0, d.y * 0.5)) * 0.12;
    sum += sampleLeaf(tex, uv - vec2(0.0, d.y * 0.5)) * 0.12;
    sum += sampleLeaf(tex, uv + vec2(d.x, 0.0)) * 0.05;
    sum += sampleLeaf(tex, uv - vec2(d.x, 0.0)) * 0.05;
    sum += sampleLeaf(tex, uv + vec2(0.0, d.y)) * 0.05;
    sum += sampleLeaf(tex, uv - vec2(0.0, d.y)) * 0.05;
    sum += sampleLeaf(tex, uv + vec2(d.x * 0.7, d.y * 0.7)) * 0.03;
    sum += sampleLeaf(tex, uv - vec2(d.x * 0.7, d.y * 0.7)) * 0.03;
    sum += sampleLeaf(tex, uv + vec2(d.x * 0.7, -d.y * 0.7)) * 0.03;
    sum += sampleLeaf(tex, uv - vec2(d.x * 0.7, -d.y * 0.7)) * 0.03;

    if (sum.a > 0.0001) {
        sum.rgb /= sum.a;
    }
    return sum * color;
}
]]

local function randomRange(low, high)
    return low + math.random() * (high - low)
end

local function resetParticle(particle, initial)
    particle.imageIndex = math.random(#images)
    particle.baseX = randomRange(SPAWN_X_MIN, SPAWN_X_MAX)
    if initial then
        particle.y = randomRange(SPAWN_Y_MIN, Theme.BASE_H)
    else
        particle.y = randomRange(SPAWN_Y_MIN, SPAWN_Y_MAX)
    end

    particle.size = randomRange(20, 48)
    particle.speedY = 18 + (particle.size / 48) * 20 + randomRange(-3, 3)
    particle.speedX = randomRange(3, 13)
    particle.swayAmplitude = randomRange(6, 24)
    particle.swaySpeed = randomRange(0.7, 1.6)
    particle.phase = randomRange(0, math.pi * 2)
    particle.rotation = randomRange(0, math.pi * 2)
    particle.spin = randomRange(-1.4, 1.4)
    particle.flutter = randomRange(0.8, 1.8)
    particle.alpha = randomRange(0.62, 0.95)
    particle.flip = math.random() < 0.5 and -1 or 1
    particle.drawX = particle.baseX
    particle.drawRotation = particle.rotation
end

function Leaves.load()
    if loaded then
        return
    end
    loaded = true

    for index = 1, 8 do
        local path = string.format("assets/images/leaves/folha%d.png", index)
        local ok, image = pcall(love.graphics.newImage, path)
        if ok and image then
            image:setFilter("linear", "linear")
            images[#images + 1] = image
        end
    end

    if #images == 0 then
        return
    end

    local shaderOk, shader = pcall(love.graphics.newShader, BLUR_SHADER)
    if shaderOk then
        blurShader = shader
    end

    particles = {}
    for index = 1, COUNT do
        local particle = {}
        resetParticle(particle, true)
        particles[index] = particle
    end
end

function Leaves.update(dt)
    if #images == 0 then
        return
    end

    elapsed = elapsed + dt

    for _, particle in ipairs(particles) do
        particle.y = particle.y + particle.speedY * dt
        particle.baseX = particle.baseX + particle.speedX * dt
        particle.rotation = particle.rotation + particle.spin * dt

        local sway = math.sin(elapsed * particle.swaySpeed + particle.phase) * particle.swayAmplitude
        particle.drawX = particle.baseX + sway
        particle.drawRotation = particle.rotation + math.sin(elapsed * particle.flutter + particle.phase) * 0.32

        if particle.y > FLOOR_Y or particle.baseX > Theme.BASE_W + 180 then
            resetParticle(particle, false)
        end
    end
end

function Leaves.draw()
    if #images == 0 then
        return
    end

    for _, particle in ipairs(particles) do
        local image = images[particle.imageIndex]
        if image then
            local width, height = image:getDimensions()

            local fade = 1
            local fadeStart = Theme.BASE_H - 60
            if particle.y > fadeStart then
                fade = 1 - (particle.y - fadeStart) / (FLOOR_Y - fadeStart)
            end
            fade = math.max(0, math.min(1, fade))

            local depth = math.max(0, math.min(1, (particle.y - DEPTH_START) / DEPTH_RANGE))
            depth = depth * depth * (3 - 2 * depth)
            local depthScale = 1 + (MAX_DEPTH_SCALE - 1) * depth
            local blurPixels = MAX_BLUR * depth
            local drawScale = (particle.size * depthScale) / math.max(width, height)
            local scaleX = drawScale * particle.flip
            local scaleY = drawScale

            love.graphics.setColor(1, 0.97, 0.98, particle.alpha * fade)
            if blurShader and blurPixels > 0.05 then
                love.graphics.setShader(blurShader)
                blurShader:send("blurStep", {
                    blurPixels / math.max(1, width * math.abs(scaleX)),
                    blurPixels / math.max(1, height * scaleY),
                })
            else
                love.graphics.setShader()
            end
            love.graphics.draw(
                image,
                particle.drawX,
                particle.y,
                particle.drawRotation,
                scaleX,
                scaleY,
                width / 2,
                height / 2
            )
        end
    end

    love.graphics.setShader()
    love.graphics.setColor(1, 1, 1, 1)
end

return Leaves
