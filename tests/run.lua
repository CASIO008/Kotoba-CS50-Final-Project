package.path = "./?.lua;./?/init.lua;" .. package.path

local suites = {
    "tests.test_srs",
    "tests.test_data",
    "tests.test_decks",
    "tests.test_kana",
    "tests.test_farm",
    "tests.test_corridor",
    "tests.test_display",
    "tests.test_study_stage",
    "tests.test_merchant_challenge",
    "tests.test_grammar",
    "tests.test_romaji",
    "tests.test_mood",
    "tests.test_word_search",
    "tests.test_rig_animations",
    "tests.test_json",
}

local passed = 0
local failed = 0

for _, suite in ipairs(suites) do
    local ok, message = pcall(require, suite)
    if ok then
        print("PASS  " .. suite)
        passed = passed + 1
    else
        print("FAIL  " .. suite)
        print("      " .. tostring(message))
        failed = failed + 1
    end
end

print(string.format("\n%d suites passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
