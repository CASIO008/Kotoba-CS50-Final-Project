local Mood = require("src.mood")

Mood.clear()
assert(Mood.current() == "idle", "starts idle")

Mood.express("sad", 2)
assert(Mood.current() == "sad", "express changes the current mood")

Mood.update(1.5)
assert(Mood.current() == "sad", "mood still active before duration")

Mood.update(0.5)
assert(Mood.current() == "idle", "mood returns to idle after duration")

Mood.express("angry", 1)
Mood.express("ohhhh", 1)
assert(Mood.current() == "ohhhh", "the latest expression wins")

Mood.update(1)
assert(Mood.current() == "idle", "the latest expression expires")

Mood.express("what", 3)
Mood.clear()
assert(Mood.current() == "idle", "clear resets the mood")
