local root = arg[1]
local Controller = dofile(root .. "/audio/touch-audio.koplugin/controller.lua")
local now, starts, stops, commands = 0, 0, 0, 0
local records, update, accepted = {}, {}, true
local backend = {}
function backend:start() starts = starts + 1; return true end
function backend:stop() stops = stops + 1 end
function backend:command() commands = commands + 1; return accepted end
function backend:poll() local value = update; update = {}; return value end
local store = {}
function store:load(path) return records[path] end
function store:save(path, state) records[path] = state end
local c = Controller.new(backend, store, function() return now end)
assert(not c:seek(10) and not c:seekChapter(0) and commands == 0)
records["/test.m4b"] = false
assert(c:open("/test.m4b") and c.position == 0 and c.speed == 1)
update = {position = 12, chapter = 0, chapters = 3, duration = 120}
c:tick()
update = {position = -1, chapter = -1, chapters = math.huge, duration = -100}
c:tick()
assert(c.position == 12 and c.chapter == 0 and c.chapters == 3 and c.duration == 120)
accepted = false
assert(not c:pause() and c.status == "playing")
assert(not c:setSpeed(2) and c.speed == 1)
assert(not c:seek(20) and c.position == 12)
accepted = true
c:sleepAfter(1)
c:sleepAfter(0)
now = 61
c:tick()
assert(c.status == "playing", "Zero-minute timer must cancel, not immediately stop")
assert(c:pause())
c:sleepAfter(1)
now = 122
c:tick()
assert(c.status == "stopped" and records["/test.m4b"].position == 12)
assert(c:open("/test.m4b"))
update = {position = 119.9, ended = true}
c:tick()
assert(c.status == "stopped" and records["/test.m4b"].position == 119.9)
print("PASS inactive commands, malformed state/metadata, rejected commands, timer cancellation, paused timer, EOF")

local failed_backend = {start = function() return false, "test launch failure" end, stop = backend.stop}
local failed = Controller.new(failed_backend, store, function() return now end)
local previous = stops
assert(not failed:open("/test.m4b"))
assert(stops == previous + 1 and failed.status == "error")
local bad_store = {load = function() error("unreadable test state") end}
local broken = Controller.new(backend, bad_store, function() return now end)
previous = starts
assert(not broken:open("/test.m4b") and broken.status == "error" and starts == previous)
print("PASS failed launch cleanup and no playback when state cannot be read")
