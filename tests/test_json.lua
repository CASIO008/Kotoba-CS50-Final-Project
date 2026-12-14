local json = require("lib.json")

local original = {
    version = 1,
    title = "Kotoba Garden",
    japanese = "言葉の庭",
    example = "おはよう、元気？",
    enabled = true,
    nested = {
        points = 128,
        ratio = 0.5,
        labels = { "one", "two", "three" },
    },
    empty = {},
}

local encoded = json.encode(original)
assert(type(encoded) == "string", "encode returns a string")
assert(encoded:find("言葉の庭", 1, true), "Japanese text is kept as UTF-8")

local decoded = json.decode(encoded)
assert(decoded.version == 1, "numbers round trip")
assert(decoded.japanese == original.japanese, "Japanese strings round trip")
assert(decoded.enabled == true, "booleans round trip")
assert(decoded.nested.points == 128, "nested numbers round trip")
assert(decoded.nested.labels[2] == "two", "arrays round trip")
assert(json.decode('"line\\nbreak"') == "line\nbreak", "escaped newlines decode")
assert(json.decode('{"a":null}').a == nil, "null decodes to nil")

local invalid = pcall(json.decode, "{ bad json")
assert(not invalid, "invalid JSON raises an error")

return true
