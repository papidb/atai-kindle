-- Small frontend over MPlayer's existing playback engine. No audio decoding here.
local Controller = {}
Controller.__index = Controller

local function finite(n)
    return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

function Controller.new(backend, store, clock)
    return setmetatable({ backend = backend, store = store, clock = clock,
        status = "stopped", position = 0, speed = 1, last_save = 0 }, Controller)
end

function Controller:open(path)
    assert(type(path) == "string" and path:sub(1, 1) == "/" and not path:find("[%z\r\n]"), "A local absolute path is required")
    assert(path:lower():match("%.mp3$") or path:lower():match("%.m4b$"), "MP3 or M4B required")
    self:stop()
    self.confirmed = false
    local loaded, saved = pcall(self.store.load, self.store, path)
    if not loaded then
        self.status, self.error = "error", "Could not load playback state"
        return false, self.error
    end
    if type(saved) ~= "table" then saved = {} end
    self.path, self.position = path, finite(saved.position) and math.max(0, saved.position) or 0
    -- A finished book keeps its final position on record but plays again from the start.
    if saved.finished then self.position = 0 end
    self.finished = false
    self.speed = finite(saved.speed) and math.max(0.75, math.min(2, saved.speed)) or 1
    self.confirmed, self.chapter, self.chapters, self.duration = false, nil, nil, nil
    self.error, self.deadline = nil, nil
    local ok, err = self.backend:start(path, self.position, self.speed)
    if not ok then
        self.backend:stop()
        self.status = "error"; self.error = err
        return false, err
    end
    self.status, self.started, self.last_save = "starting", self.clock(), self.clock()
    return true
end

function Controller:checkpoint()
    if self.path and self.confirmed then
        local ok, err = pcall(self.store.save, self.store, self.path, { position = self.position, speed = self.speed, finished = self.finished or nil })
        self.last_save = self.clock()
        if not ok then self.error = "Could not save progress: " .. tostring(err) end
        return ok
    end
end

function Controller:tick()
    if self.status == "stopped" or self.status == "error" then return end
    local update = self.backend:poll() or {}
    if finite(update.position) and update.position >= 0 then
        self.position, self.confirmed = update.position, true
        if self.status == "starting" then self.status = "playing" end
    end
    if finite(update.chapter) and update.chapter >= 0 and update.chapter % 1 == 0 then self.chapter = update.chapter end
    if finite(update.chapters) and update.chapters >= 0 and update.chapters % 1 == 0 then self.chapters = update.chapters end
    if finite(update.duration) and update.duration > 0 then self.duration = update.duration end
    if update.error or (self.status == "starting" and self.clock() - self.started > 15) then
        self.error = update.error or "Player did not confirm playback"
        self:stop()
        self.status = "error"
        return
    end
    if update.ended then
        -- Keep the final confirmed position and mark the book finished.
        self.finished = true
        self:stop()
        return
    end
    if self.clock() - self.last_save >= 30 then self:checkpoint() end
    if self.deadline and self.clock() >= self.deadline then self:stop() end
end

function Controller:pause()
    if self.status ~= "playing" then return false end
    local ok = self.backend:command("pause")
    if ok then self.status = "paused"; self:checkpoint() end
    return ok
end

function Controller:resume()
    if self.status ~= "paused" then return false end
    local ok = self.backend:command("pause")
    if ok then self.status = "playing" end
    return ok
end

function Controller:setSpeed(speed)
    assert(finite(speed) and speed >= 0.75 and speed <= 2, "Speed must be 0.75 to 2.0")
    if self.status == "stopped" or self.status == "error" then return false end
    local ok = self.backend:command(string.format("pausing_keep speed_set %.3f", speed))
    if ok then self.speed = speed; self:checkpoint() end
    return ok
end

function Controller:seek(seconds)
    assert(finite(seconds) and seconds >= 0, "Invalid position")
    if self.status == "stopped" or self.status == "error" then return false end
    if self.duration then seconds = math.min(seconds, self.duration) end
    -- Do not save requested positions until the engine reports the result.
    return self.backend:command(string.format("pausing_keep seek %.3f 2", seconds))
end

function Controller:seekChapter(index)
    assert(finite(index) and index >= 0 and index % 1 == 0, "Invalid chapter")
    if self.status == "stopped" or self.status == "error" then return false end
    if not self.chapters or index >= self.chapters then return false, "Chapter unavailable" end
    return self.backend:command(string.format("pausing_keep seek_chapter %d 1", index))
end

function Controller:sleepAfter(minutes)
    assert(finite(minutes) and minutes >= 0 and minutes <= 120, "Timer must be 0 to 120 minutes")
    self.deadline = minutes > 0 and self.clock() + minutes * 60 or nil
end

function Controller:stop()
    if self.status ~= "stopped" then
        self:checkpoint()
        self.backend:stop()
    end
    self.status, self.deadline = "stopped", nil
end

return Controller
