local SRS = require("src.srs")

local progress = SRS.newProgress(0, 10)
assert(progress.box == 0, "new progress starts in box 0")
assert(progress.stars == 0, "new progress starts with 0 stars")
assert(progress.stage == 0, "new progress starts at stage 0")
assert(progress.target == 10, "target is stored")
assert(SRS.isNew(progress), "new progress is new")
assert(not SRS.isLearned(progress, 10), "new progress is not learned")

SRS.grade(progress, true, 1000, 10)
assert(progress.box == 1, "correct answer advances the box")
assert(progress.stars == 1, "correct answer adds a star")
assert(progress.stage == 0, "one of ten stars is still a seed")
assert(progress.nextReview == 1000 + SRS.INTERVALS[1], "correct answer schedules the next review")

SRS.grade(progress, false, 2000, 10)
assert(progress.box == 0, "wrong answer resets the box")
assert(progress.stars == 0, "wrong answer removes one star")
assert(progress.stage == 0, "wrong answer does not go below zero stars")
assert(progress.nextReview == 2000 + SRS.INTERVALS[0], "wrong answer schedules a short review")

for _ = 1, 10 do
    SRS.grade(progress, true, 3000, 10)
end
assert(progress.stars == 10, "ten stars are reached")
assert(progress.learned, "word is learned at target")
assert(progress.stage == SRS.MAX_STAGE, "word reaches the mature-tree stage")
assert(SRS.stageName(progress.stage) == "Mature Tree", "stage name is the tree stage")

local kana = SRS.newProgress(0, 10)
for _ = 1, 3 do
    SRS.grade(kana, true, 4000, 10)
end
assert(kana.stars == 3, "kana star target works")
assert(kana.stage == 1, "three of ten stars is a sprout")
for _ = 1, 7 do
    SRS.grade(kana, true, 5000, 10)
end
assert(kana.learned, "kana is learned at 10 stars")

local due = SRS.newProgress(0, 5)
due.nextReview = 500
assert(SRS.isDue(due, 500), "review is due at the scheduled time")
assert(not SRS.isDue(due, 499), "review is not due before the scheduled time")

return true
