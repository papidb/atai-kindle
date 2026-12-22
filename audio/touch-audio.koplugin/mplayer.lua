-- Uses only MPlayer's documented slave protocol and local files. No network API.
local ffi = require("ffi")
ffi.cdef[[int mkfifo(const char *, unsigned int); int open(const char *, int, ...);
long write(int, const void *, unsigned long); int close(int); int kill(int, int); int getpid(void);]]
local Backend = {}
Backend.__index = Backend
local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

function Backend.new(binary, directory, output)
    return setmetatable({ binary = binary, directory = directory, output = output or "alsa" }, Backend)
end

function Backend:start(path, position, speed)
    self:stop()
    local token = tostring(ffi.C.getpid()) .. "-" .. tostring(os.time())
    self.fifo = self.directory .. "/input-" .. token
    self.log = self.directory .. "/output-" .. token .. ".log"
    if ffi.C.mkfifo(self.fifo, 384) ~= 0 then return false, "Could not create player FIFO" end
    self.offset, self.pending = 0, ""
    local cmd = table.concat({quote(self.binary), "-noconfig all -nolirc -noconsolecontrols -slave -quiet -identify -novideo -nocache",
        "-input", quote("file=" .. self.fifo), "-ao", quote(self.output),
        "-af scaletempo=search=4 -volume 100 -speed", string.format("%.3f", speed),
        "-ss", string.format("%.3f", position), quote(path), ">", quote(self.log), "2>&1 & echo $!"}, " ")
    local handle = io.popen(cmd)
    if not handle then return false, "Could not launch player" end
    self.pid = tonumber(handle:read("*l"))
    handle:close()
    return self.pid ~= nil, self.pid and nil or "No player PID"
end

function Backend:command(command)
    if not self.fifo then return false end
    -- Nonblocking open: a dead decoder must never hang KOReader's UI.
    local nonblock = ffi.os == "OSX" and 4 or 2048
    -- RDWR also keeps a reader present during write if MPlayer exits, avoiding SIGPIPE.
    local fd = ffi.C.open(self.fifo, 2 + nonblock)
    if fd < 0 then return false end
    local line = command .. "\n"
    local written = ffi.C.write(fd, line, #line)
    ffi.C.close(fd)
    return written == #line
end

function Backend:poll()
    local result = {}
    if not self.log then return result end
    local handle = io.open(self.log, "rb")
    if handle then
        handle:seek("set", self.offset)
        local data = handle:read(65536) or ""
        self.offset = handle:seek()
        handle:close()
        data = self.pending .. data
        self.pending = data:match("([^\n]*)$") or ""
        for line in data:gmatch("([^\n]*)\n") do
            result.position = tonumber(line:match("ANS_TIME_POSITION=([%d.]+)")) or result.position
            result.duration = tonumber(line:match("ANS_LENGTH=([%d.]+)")) or result.duration
            result.chapter = tonumber(line:match("ANS_chapter=(%d+)")) or result.chapter
            result.chapters = tonumber(line:match("ANS_chapters=(%d+)")) or result.chapters
            if line:find("EOF code: 1", 1, true) then result.ended = true end
            if line:find("ID_EXIT=EOF", 1, true) then result.ended = true end
            if line:find("ID_EXIT=ERROR", 1, true) then result.error = "Decoder error" end
            if line:find("Failed to open", 1, true) or line:find("Error opening", 1, true) then result.error = line end
        end
    end
    if self.pid and ffi.C.kill(self.pid, 0) ~= 0 and not result.ended then result.error = "Player exited" end
    self:command("pausing_keep_force get_time_pos")
    self:command("pausing_keep_force get_time_length")
    self:command("pausing_keep_force get_property chapter")
    self:command("pausing_keep_force get_property chapters")
    return result
end

function Backend:stop()
    if self.pid then
        self:command("quit")
        -- Verify the unique FIFO token before signalling: never kill an unrelated
        -- process merely because the OS reused a stale PID. /proc exists on Kindle.
        local cmdline = io.open("/proc/" .. self.pid .. "/cmdline", "rb")
        local identity = cmdline and cmdline:read("*a")
        if cmdline then cmdline:close() end
        if not identity and ffi.os == "OSX" then
            local ps = io.popen("ps -p " .. self.pid .. " -o args= 2>/dev/null")
            identity = ps and ps:read("*a")
            if ps then ps:close() end
        end
        if identity and self.fifo and identity:find(self.fifo, 1, true) then ffi.C.kill(self.pid, 15) end
        self.pid = nil
    end
    if self.fifo then os.remove(self.fifo); self.fifo = nil end
    -- Keep only the most recent session log, not an ever-growing collection.
    if self.log then os.rename(self.log, self.directory .. "/last-player.log"); self.log = nil end
end

return Backend
