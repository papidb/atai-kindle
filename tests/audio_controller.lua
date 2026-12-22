local root, directory, phase = arg[1], arg[2], arg[3] or "test"
local Controller = dofile(root .. "/audio/touch-audio.koplugin/controller.lua")
local path = "/books/test.m4b"
local saved, now, saves = {}, 0, 0
local backend = { commands = {}, update = {} }
function backend:start(file, position, speed) self.started_args = {file, position, speed}; return true end
function backend:command(command) self.commands[#self.commands + 1] = command; return true end
function backend:poll() local result = self.update; self.update = {}; return result end
function backend:stop() self.stopped = true end
local store = {}
function store:load(file)
    if saved[file] then return saved[file] end
    local f = io.open(directory .. "/state.txt", "r")
    if not f then return end
    local pos, speed = f:read("*n", "*n")
    f:close()
    return {position = pos, speed = speed}
end
function store:save(file, value)
    saves = saves + 1
    saved[file] = value
    local tmp = directory .. "/state.tmp"
    local f = assert(io.open(tmp, "w"))
    f:write(string.format("%.3f %.3f", value.position, value.speed))
    f:close()
    assert(os.rename(tmp, directory .. "/state.txt"))
end
local c = Controller.new(backend, store, function() return now end)
if phase == "resume" then
    assert(c:open(path))
    assert(backend.started_args[2] == 42.5 and backend.started_args[3] == 1.5)
    print("PASS separate-process resume")
    return
end
assert(c:open(path))
assert(c.status == "starting" and c.position == 0)
now = 10
c:tick()
assert(c.position == 0 and saves == 0, "Never estimate position from wall time")
backend.update = {position = 42.5, duration = 120, chapter = 1, chapters = 3}
c:tick()
assert(c.status == "playing" and c.position == 42.5)
assert(c:pause() and c.status == "paused")
assert(c:resume() and c.status == "playing")
assert(c:seekChapter(2))
assert(backend.commands[#backend.commands] == "pausing_keep seek_chapter 2 1")
assert(not c:seekChapter(3))
assert(c:seek(90))
assert(c.position == 42.5, "Requested seek must not become persisted progress")
assert(c:setSpeed(1.5))
assert(backend.commands[#backend.commands] == "pausing_keep speed_set 1.500")
assert(not pcall(c.setSpeed, c, 0/0))
assert(not pcall(c.setSpeed, c, 3))
assert(not pcall(c.open, c, "https://example.org/test.mp3"))
assert(not pcall(c.open, c, "/books/test\n.mp3"))
local count = saves
for i = 1, 10000 do c:tick() end
assert(saves == count, "No checkpoint writes without elapsed checkpoint interval")
c:sleepAfter(1)
now = 69
c:tick()
assert(c.status == "playing")
now = 70
c:tick()
assert(c.status == "stopped" and backend.stopped)
assert(saved[path].position == 42.5 and saved[path].speed == 1.5)
print("PASS position, speed, chapters, pause, timer, sparse checkpoints, invalid input")
local broken = Controller.new(backend, store, function() return now end)
assert(broken:open(path))
now = 86
broken:tick()
assert(broken.status == "error")
assert(saved[path].position == 42.5, "Startup failure must not overwrite previous position")
print("PASS startup timeout preserves progress")
local failing_store = {load = function() end, save = function() error("disk full") end}
local disk_failure = Controller.new(backend, failing_store, function() return now end)
assert(disk_failure:open(path))
backend.update = {position = 10}
disk_failure:tick()
disk_failure:stop()
assert(disk_failure.status == "stopped" and backend.stopped and disk_failure.error:find("disk full", 1, true))
print("PASS save failure still stops playback")
local finished_path = "/books/finished.mp3"
local memory = {}
function memory:load(file) return saved[file] end
function memory:save(file, value) saved[file] = value end
local finisher = Controller.new(backend, memory, function() return now end)
assert(finisher:open(finished_path))
backend.update = {position = 28.5, duration = 30}
finisher:tick()
backend.update = {ended = true}
finisher:tick()
assert(finisher.status == "stopped" and saved[finished_path].position == 28.5 and saved[finished_path].finished)
assert(finisher:open(finished_path))
assert(backend.started_args[2] == 0, "A finished book must play again from the start")
backend.update = {position = 3}
finisher:tick()
finisher:stop()
assert(saved[finished_path].position == 3 and not saved[finished_path].finished)
print("PASS finished book restarts from the beginning")
