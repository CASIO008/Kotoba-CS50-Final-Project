local SRS = {}

-- Leitner-style intervals in seconds: 5 min, 10 min, 1 day, 3 days, 7 days, 21 days.
SRS.INTERVALS = {
    [0] = 5 * 60,
    [1] = 10 * 60,
    [2] = 24 * 60 * 60,
    [3] = 3 * 24 * 60 * 60,
    [4] = 7 * 24 * 60 * 60,
    [5] = 21 * 24 * 60 * 60,
}

SRS.MAX_BOX = 5
SRS.MAX_STAGE = 4
SRS.DEFAULT_WORD_TARGET = 10
SRS.DEFAULT_KANA_TARGET = 10

function SRS.newProgress(now, target)
    target = target or SRS.DEFAULT_WORD_TARGET
    return {
        box = 0,
        stage = 0,
        stars = 0,
        target = target,
        learned = false,
        nextReview = now or 0,
        correct = 0,
        wrong = 0,
        lastSeen = 0,
    }
end

function SRS.stageFor(progress, target)
    target = target or (progress and progress.target) or SRS.DEFAULT_WORD_TARGET
    local stars = progress and (progress.stars or 0) or 0
    if target <= 0 then
        return 0
    end
    if stars >= target then
        return SRS.MAX_STAGE
    end
    if stars <= 0 then
        return 0
    end

    local ratio = stars / target
    if ratio >= 0.75 then
        return 3
    elseif ratio >= 0.5 then
        return 2
    elseif ratio >= 0.25 then
        return 1
    end
    return 0
end

function SRS.grade(progress, correct, now, target)
    target = target or progress.target or SRS.DEFAULT_WORD_TARGET
    progress.correct = progress.correct or 0
    progress.wrong = progress.wrong or 0
    progress.box = progress.box or 0
    progress.stars = progress.stars or 0
    progress.target = target
    progress.lastSeen = now or os.time()

    if correct then
        progress.correct = progress.correct + 1
        progress.box = math.min(SRS.MAX_BOX, progress.box + 1)
        progress.stars = math.min(target, progress.stars + 1)
        progress.nextReview = (now or os.time()) + SRS.INTERVALS[progress.box]
    else
        progress.wrong = progress.wrong + 1
        progress.box = 0
        progress.stars = math.max(0, progress.stars - 1)
        progress.nextReview = (now or os.time()) + SRS.INTERVALS[0]
    end

    progress.learned = progress.stars >= target
    progress.stage = SRS.stageFor(progress, target)
    return progress
end

function SRS.isDue(progress, now)
    if not progress then
        return false
    end
    return (progress.nextReview or 0) <= (now or os.time())
end

function SRS.isNew(progress)
    if not progress then
        return true
    end
    return (progress.correct or 0) + (progress.wrong or 0) == 0
end

function SRS.isLearned(progress, target)
    if not progress then
        return false
    end
    target = target or progress.target or SRS.DEFAULT_WORD_TARGET
    return progress.learned == true or (progress.stars or 0) >= target
end

function SRS.mastery(progress)
    if not progress then
        return 0
    end
    local target = progress.target or SRS.DEFAULT_WORD_TARGET
    if target <= 0 then
        return 0
    end
    return math.min(1, (progress.stars or 0) / target)
end

function SRS.stageName(stage)
    local names = { "Seed", "Sprout", "Sapling", "Young Tree", "Mature Tree" }
    return names[(stage or 0) + 1] or "Seed"
end

return SRS
