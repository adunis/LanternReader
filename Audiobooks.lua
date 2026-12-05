local _, addon = ...
local audio = {}
addon.audio = audio
local handle, ticker, activeBook, activeChapter

local function progress(book)
    local db = LanternReaderDB
    db.audioProgress = db.audioProgress or {}
    db.audioProgress[book.id] = db.audioProgress[book.id] or { chapter = 1, finished = 0 }
    return db.audioProgress[book.id]
end

function audio.Chapter(book)
    return math.max(1, math.min(progress(book).chapter, #book.pages))
end

function audio.Percent(book)
    return math.floor(100 * math.min(progress(book).finished, #book.pages) / #book.pages)
end

function audio.IsPlaying(book)
    return handle and activeBook == book
end

function audio.Stop()
    if ticker then ticker:Cancel(); ticker = nil end
    local previous = handle
    handle, activeBook, activeChapter = nil, nil, nil
    if previous then StopSound(previous) end
end

local function finished()
    local book, chapter = activeBook, activeChapter
    audio.Stop()
    local saved = progress(book)
    saved.finished = math.max(saved.finished, chapter)
    if chapter < #book.pages then
        saved.chapter = chapter + 1
        audio.Play(book)
    elseif audio.Refresh then
        audio.Refresh()
    end
end

function audio.Play(book)
    audio.Stop()
    local chapter = audio.Chapter(book)
    local success, sound = PlaySoundFile(book.pages[chapter].file, 'Master')
    if success and sound then
        handle, activeBook, activeChapter = sound, book, chapter
        if C_Sound and C_Sound.IsPlaying then
            ticker = C_Timer.NewTicker(1, function()
                if handle ~= sound then return end
                local ok, playing = pcall(C_Sound.IsPlaying, sound)
                if not ok then
                    ticker:Cancel()
                    ticker = nil
                elseif playing == false then
                    finished()
                end
            end)
        end
    else
        print('Lantern Reader: could not play this chapter. Check the audio file and WoW sound settings.')
    end
    if audio.Refresh then audio.Refresh() end
end

function audio.Move(book, delta)
    local chapter = audio.Chapter(book)
    local nextChapter = math.max(1, math.min(chapter + delta, #book.pages))
    if chapter == nextChapter then return end
    progress(book).chapter = nextChapter
    if audio.IsPlaying(book) then audio.Play(book)
    elseif audio.Refresh then audio.Refresh() end
end

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_LOGOUT')
events:SetScript('OnEvent', audio.Stop)
