local Display = {}

local function targetOf(progress, settings)
    return (progress and progress.target) or (settings and settings.starTargetWord) or 10
end

function Display.kanjiRevealed(progress, settings)
    local mode = settings and settings.kanji or "after_half"
    if mode == "always" then
        return true
    end
    if mode == "hidden" then
        return false
    end
    local target = targetOf(progress, settings)
    local stars = progress and (progress.stars or 0) or 0
    return stars >= math.max(1, math.ceil(target / 2))
end

function Display.primary(word, progress, settings)
    if not word then
        return "", nil
    end
    if word.kanji and Display.kanjiRevealed(progress, settings) then
        return word.kanji, word.kana
    end
    return word.kana, nil
end

function Display.secondary(word, progress, settings)
    if not word then
        return nil
    end
    if word.kanji and Display.kanjiRevealed(progress, settings) then
        return word.kana
    end
    return nil
end

function Display.optionText(word, progress, settings)
    if not word then
        return ""
    end
    if word.kanji and Display.kanjiRevealed(progress, settings) then
        return word.kanji
    end
    return word.kana
end

function Display.kanjiLabel(word, progress, settings)
    if not word or not word.kanji then
        return nil
    end
    if Display.kanjiRevealed(progress, settings) then
        return word.kanji
    end
    return nil
end

function Display.modeLabel(mode)
    if mode == "hidden" then
        return "Kanji hidden"
    elseif mode == "always" then
        return "Kanji always visible"
    end
    return "Kanji after 50%"
end

return Display
