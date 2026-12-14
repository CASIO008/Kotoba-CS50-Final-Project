package.path = "./?.lua;./?/init.lua;" .. package.path

local Rig = require("src.data.rig_animations")

local expected = {
    "idle_green", "idle_blue", "idle_pinky", "idle_red", "idle_yellow",
    "run_up_green", "run_up_blue", "run_up_pinky", "run_up_red", "run_up_yellow",
    "run_side_green", "run_side_blue", "run_side_pinky", "run_side_red", "run_side_yellow",
    "run_down_green", "run_down_blue", "run_down_pinky", "run_down_red", "run_down_yellow",
    "merchant_idle",
}

local function pngSize(path)
    local handle = assert(io.open(path, "rb"), "missing atlas: " .. path)
    local signature = handle:read(8)
    assert(signature == "\137PNG\r\n\26\n", "not a PNG: " .. path)
    handle:read(4) -- IHDR chunk length
    assert(handle:read(4) == "IHDR", "missing IHDR: " .. path)
    local width = string.unpack(">I4", handle:read(4))
    local height = string.unpack(">I4", handle:read(4))
    handle:close()
    return width, height
end

for _, name in ipairs(expected) do
    local spec = Rig[name]
    assert(spec, "animation manifest is missing " .. name)
    assert(spec.frames and spec.frames > 0, name .. " has no frames")
    assert(spec.cols and spec.cols > 0, name .. " has no atlas columns")
    assert(spec.frameW and spec.frameW > 0, name .. " has no frame width")
    assert(spec.frameH and spec.frameH > 0, name .. " has no frame height")
    assert(spec.referenceH and spec.referenceH > 0, name .. " has no reference height")
    assert(spec.fps and spec.fps > 0, name .. " has no frame rate")

    local width, height = pngSize(spec.image)
    local rows = math.ceil(spec.frames / spec.cols)
    assert(width >= spec.cols * spec.frameW, name .. " atlas is too narrow")
    assert(height >= rows * spec.frameH, name .. " atlas is too short")

    if spec.boxes then
        assert(#spec.boxes == spec.frames, name .. " face boxes do not match its frames")
        for _, box in ipairs(spec.boxes) do
            assert(#box == 4, name .. " has a malformed face box")
            assert(box[3] > 0 and box[4] > 0, name .. " has an empty face box")
        end
    else
        assert(
            name:match("^run_up_") ~= nil or name:match("^run_side_") ~= nil,
            name .. " is missing face boxes"
        )
    end
end
