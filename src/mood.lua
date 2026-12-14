local Mood = {}

Mood.DEFAULT = "idle"

Mood.currentName = Mood.DEFAULT
Mood.timer = 0

function Mood.express(name, duration)
    if not name or name == "" then
        return
    end
    Mood.currentName = name
    Mood.timer = math.max(0, duration or 2)
end

function Mood.update(dt)
    if Mood.timer <= 0 then
        Mood.currentName = Mood.DEFAULT
        return
    end
    Mood.timer = math.max(0, Mood.timer - (dt or 0))
    if Mood.timer == 0 then
        Mood.currentName = Mood.DEFAULT
    end
end

function Mood.current()
    return Mood.currentName
end

function Mood.remaining()
    return Mood.timer
end

function Mood.clear()
    Mood.currentName = Mood.DEFAULT
    Mood.timer = 0
end

return Mood
