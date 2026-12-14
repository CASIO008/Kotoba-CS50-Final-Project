local Audio = {
    ready = false,
    sources = {},
    kanaSources = {},
    music = {
        started = false,
        enabled = true,
        exhausted = false,
        volume = 0.32,
        tracks = {
            { id = "breath_of_silence", path = "assets/audio/music/breath_of_silence.mp3" },
            { id = "welcome_groove", path = "assets/audio/music/welcome_groove.mp3" },
        },
        playlist = {},
        index = 0,
        source = nil,
        current = nil,
        resumable = false,
    },
}

local RATE = 44100

local SFX_FILES = {
    click = { path = "assets/audio/sfx/click.mp3", volume = 0.55 },
    confirm = { path = "assets/audio/sfx/confirm.mp3", volume = 0.55 },
    wrong = { path = "assets/audio/sfx/wrong.mp3", volume = 0.55 },
    sow = { path = "assets/audio/sfx/sow.mp3", volume = 0.60 },
}

local function hasAudioFile(path)
    if not love.filesystem or not love.filesystem.getInfo then
        return false
    end
    local info = love.filesystem.getInfo(path)
    if not info then
        return false
    end
    return not info.size or info.size > 0
end

local function loadStaticFile(path, volume)
    if not hasAudioFile(path) then
        return nil
    end
    local ok, source = pcall(love.audio.newSource, path, "static")
    if ok and source then
        source:setVolume(volume or 1)
        return source
    end
    return nil
end

local function makeTone(startFrequency, endFrequency, duration, volume)
    local count = math.floor(RATE * duration)
    local data = love.sound.newSoundData(count, RATE, 16, 1)
    for index = 0, count - 1 do
        local t = index / RATE
        local progress = index / math.max(1, count - 1)
        local frequency = startFrequency + (endFrequency - startFrequency) * progress
        local attack = math.min(1, t / 0.012)
        local release = math.min(1, (duration - t) / 0.035)
        local envelope = math.max(0, math.min(attack, release))
        local sample = math.sin(2 * math.pi * frequency * t) * envelope * volume
        data:setSample(index, sample)
    end
    return love.audio.newSource(data, "static")
end

local function makeNoise(duration, volume)
    local count = math.floor(RATE * duration)
    local data = love.sound.newSoundData(count, RATE, 16, 1)
    local filtered = 0
    for index = 0, count - 1 do
        local t = index / RATE
        local progress = index / math.max(1, count - 1)
        local white = (love.math.random() * 2 - 1) * (1 - progress * 0.55)
        filtered = filtered * 0.58 + white * 0.42
        local attack = math.min(1, t / 0.006)
        local release = math.min(1, (duration - t) / 0.055)
        local envelope = math.max(0, math.min(attack, release))
        data:setSample(index, filtered * envelope * volume)
    end
    return love.audio.newSource(data, "static")
end

function Audio.init()
    if Audio.ready then
        return
    end

    local ok = pcall(function()
        -- Bundled recordings take priority; synthesized tones keep every
        -- sound working if a file is missing or empty.
        for name, config in pairs(SFX_FILES) do
            Audio.sources[name] = loadStaticFile(config.path, config.volume)
        end
        Audio.sources.click = Audio.sources.click or makeTone(720, 620, 0.055, 0.16)
        Audio.sources.confirm = Audio.sources.confirm or makeTone(860, 1120, 0.12, 0.18)
        Audio.sources.wrong = Audio.sources.wrong or makeTone(250, 150, 0.20, 0.18)
        Audio.sources.sow = Audio.sources.sow or makeNoise(0.18, 0.22)
        Audio.sources.correct = makeTone(660, 990, 0.16, 0.20)
        Audio.sources.bloom = makeTone(523, 1046, 0.26, 0.20)
        Audio.sources.tear = makeNoise(0.26, 0.28)
    end)

    Audio.ready = ok
end

function Audio.play(name, settings)
    if settings and settings.sfx == false then
        return
    end
    if not Audio.ready then
        Audio.init()
    end
    local source = Audio.sources[name]
    if source then
        source:stop()
        source:play()
    end
end

-- Kana cards use short recordings. They are loaded on first use so the game
-- still starts instantly, and fall back to the UI click when a file is absent.
function Audio.playKana(entry, settings)
    if settings and settings.sfx == false then
        return false
    end

    local id = entry and entry.id
    if not id then
        return false
    end

    local source = Audio.kanaSources[id]
    if source == nil then
        local path = "assets/audio/kana/" .. id .. ".mp3"
        local ok, loaded = false, nil
        if love.filesystem.getInfo then
            ok = love.filesystem.getInfo(path) ~= nil
        end
        if ok then
            ok, loaded = pcall(love.audio.newSource, path, "static")
        end
        if ok and loaded then
            loaded:setVolume(0.85)
            source = loaded
        else
            source = false
        end
        Audio.kanaSources[id] = source
    end

    if source then
        source:stop()
        source:play()
        return true
    end

    Audio.play("click", settings)
    return false
end

function Audio.stopMusic()
    local music = Audio.music
    if music.source then
        pcall(function()
            music.source:stop()
        end)
    end
    music.source = nil
    music.current = nil
    music.resumable = false
end

function Audio.nextTrack()
    local music = Audio.music
    local count = #music.playlist
    if count == 0 then
        music.source = nil
        music.current = nil
        music.exhausted = true
        return
    end

    for _ = 1, count do
        music.index = (music.index % count) + 1
        local track = music.playlist[music.index]
        if track and not track.failed then
            Audio.stopMusic()
            local ok, source = pcall(love.audio.newSource, track.path, "stream")
            if ok and source then
                source:setVolume(music.volume)
                source:play()
                music.source = source
                music.current = track
                music.exhausted = false
                return
            end
            track.failed = true
        end
    end

    music.source = nil
    music.current = nil
    music.exhausted = true
end

function Audio.setMusicEnabled(enabled)
    local music = Audio.music
    enabled = enabled ~= false
    if music.enabled == enabled then
        return
    end
    music.enabled = enabled

    if not music.started then
        return
    end

    if not enabled then
        if music.source and music.source:isPlaying() then
            music.source:pause()
            music.resumable = true
        end
        return
    end

    if music.resumable and music.source then
        music.source:play()
        music.resumable = false
    elseif not music.source or not music.source:isPlaying() then
        Audio.nextTrack()
    end
end

Audio.setEnabled = Audio.setMusicEnabled

function Audio.startMusic(settings)
    local music = Audio.music
    local enabled = not (settings and settings.music == false)
    if music.started then
        Audio.setMusicEnabled(enabled)
        return
    end

    music.enabled = enabled
    music.started = true
    music.playlist = {}
    music.index = 0
    music.exhausted = false
    for _, track in ipairs(music.tracks) do
        if hasAudioFile(track.path) then
            music.playlist[#music.playlist + 1] = track
        end
    end

    if music.enabled and #music.playlist > 0 then
        Audio.nextTrack()
    end
end

function Audio.update(dt)
    local music = Audio.music
    if not music.started or not music.enabled or music.exhausted then
        return
    end
    if music.source then
        if not music.source:isPlaying() then
            Audio.nextTrack()
        end
    elseif #music.playlist > 0 then
        Audio.nextTrack()
    end
end

return Audio
