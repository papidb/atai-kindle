local root, directory = arg[1], arg[2]
local ffi = require("ffi")
ffi.cdef[[int usleep(unsigned int);]]
local Backend = dofile(root .. "/audio/touch-audio.koplugin/mplayer.lua")
local player = Backend.new(root .. "/tests/fake_mplayer.py", directory, "null")
assert(player:start("/books/test.m4b", 10, 1.25))
local function waitFor(predicate)
    for _ = 1, 100 do
        local update = player:poll()
        if predicate(update) then return update end
        ffi.C.usleep(20000)
    end
    player:stop()
    error("Protocol response timed out")
end
local first = waitFor(function(u) return u.position and u.chapters end)
assert(first.position >= 10 and first.chapters == 3)
assert(player:command("pausing_keep seek 42.000 2"))
waitFor(function(u) return u.position and u.position >= 42 and u.position < 43 end)
assert(player:command("pausing_keep speed_set 1.500"))
assert(player:command("pausing_keep seek_chapter 1 1"))
waitFor(function(u) return u.position and u.position >= 4 and u.position < 5 end)
player:stop()
assert(not player:command("pause"))
assert(player:start("/books/test.m4b", 119.8, 2))
waitFor(function(u) return u.ended end)
player:stop()
print("PASS real FIFO launch, queries, seeking, chapter commands, speed command, EOF, shutdown")
