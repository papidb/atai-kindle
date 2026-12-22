local WidgetContainer = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local InfoMessage = require("ui/widget/infomessage")
local Device = require("device")
local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local util = require("util")
local lfs = require("libs/libkoreader-lfs")
local time = require("ui/time")
local PluginShare = require("pluginshare")
local directory = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local Controller = dofile(directory .. "controller.lua")
local Backend = dofile(directory .. "mplayer.lua")
local Player = WidgetContainer:extend{ name = "touch_audio", is_doc_only = false }

function Player:init()
    self.state = LuaSettings:open(DataStorage:getSettingsDir() .. "/touch-audio.lua")
    local store = {}
    local settings = self.state
    function store:load(path) return settings:readSetting("books", {})[path] end
    function store:save(path, value)
        local books = settings:readSetting("books", {})
        books[path] = value
        settings:saveSetting("books", books)
        settings:flush()
    end
    -- Kindle user storage (/mnt/us) is a FUSE filesystem that cannot hold FIFOs; /tmp is tmpfs.
    local run = Device:isKindle() and "/tmp/touch-audio-run" or DataStorage:getDataDir() .. "/touch-audio-run"
    util.makePath(run)
    local binary = G_reader_settings:readSetting("touch_audio_mplayer") or directory .. "bin/mplayer"
    self.controller = Controller.new(Backend.new(binary, run), store, function() return time.to_number(time.now()) end)
    self.ui.menu:registerToMainMenu(self)
    self.timer = function()
        self.controller:tick()
        self:updateAwake()
        if self.controller.status ~= "stopped" and self.controller.status ~= "error" then
            UIManager:scheduleIn(2, self.timer)
        end
    end
end

function Player:updateAwake()
    local playing = self.controller.status == "playing" or self.controller.status == "starting"
    if playing and not self.awake then
        self.prior_suspend = PluginShare.pause_auto_suspend
        PluginShare.pause_auto_suspend, self.awake = true, true
    elseif not playing and self.awake then
        PluginShare.pause_auto_suspend = self.prior_suspend
        self.awake = nil
    end
    -- Use KOReader's existing power-management interface, not firmware changes.
    local now = time.to_number(time.now())
    if playing and Device:isKindle() and Device.powerd.resetT1Timeout
            and (not self.last_reset or now - self.last_reset >= 240) then
        Device.powerd:resetT1Timeout()
        self.last_reset = now
    end
end

function Player:notice(text) UIManager:show(InfoMessage:new{ text = text }) end

function Player:choose()
    if Device.model ~= "KindleTouch" then
        self:notice("This prototype targets the original Kindle Touch only. Use its local protocol tests on the Mac; do not run an ARM binary on macOS.")
        return
    end
    local PathChooser = require("ui/widget/pathchooser")
    UIManager:show(PathChooser:new{
        path = (lfs.attributes("/mnt/us/audiobooks", "mode") == "directory" and "/mnt/us/audiobooks")
            or G_reader_settings:readSetting("home_dir") or "/mnt/us",
        select_file = true, select_directory = false,
        onConfirm = function(path)
            local ok, result, err = pcall(self.controller.open, self.controller, path)
            if not ok or not result then self:notice(tostring(err or result)); return end
            UIManager:unschedule(self.timer)
            self:updateAwake()
            UIManager:scheduleIn(2, self.timer)
            self:notice("Playing " .. (path:match("[^/]+$") or path) .. ".\nOpen Touch Audio again for pause, speed and chapters.")
        end,
    })
end

function Player:addToMainMenu(items)
    local c = self.controller
    items.touch_audio = { text = "Touch Audio (prototype)", sorting_hint = "tools", sub_item_table = {
        { text = "Open MP3 or M4B…", callback = function() self:choose() end },
        { text = "Playback status", callback = function()
            self:notice(string.format("%s\n%.1f seconds at %.2fx\nChapter %s of %s%s", c.status, c.position, c.speed,
                c.chapter and c.chapter + 1 or "?", c.chapters or "?", c.error and "\n" .. c.error or ""))
        end },
        { text = "Pause / resume", callback = function()
            if c.status == "paused" then c:resume() else c:pause() end
            self:updateAwake()
        end },
        { text = "Back 30 seconds", callback = function() c:seek(math.max(0, c.position - 30)) end },
        { text = "Forward 30 seconds", callback = function() c:seek(c.position + 30) end },
        { text = "Previous chapter", callback = function() if c.chapter then c:seekChapter(math.max(0, c.chapter - 1)) end end },
        { text = "Next chapter", callback = function() if c.chapter then c:seekChapter(c.chapter + 1) end end },
        { text = "Playback speed", sub_item_table = self:choices({0.75, 1, 1.25, 1.5, 1.75, 2}, function(n) c:setSpeed(n) end, "x") },
        { text = "Sleep timer", sub_item_table = self:choices({0, 5, 15, 30, 60}, function(n) c:sleepAfter(n) end, " minutes (0 = off)") },
        { text = "Stop and save", callback = function() self:onSuspend() end },
    } }
end

function Player:choices(values, callback, suffix)
    local result = {}
    for _, value in ipairs(values) do
        local n = value
        result[#result + 1] = { text = tostring(n) .. suffix, callback = function() callback(n) end }
    end
    return result
end

function Player:onSuspend()
    UIManager:unschedule(self.timer)
    self.controller:stop()
    self:updateAwake()
end
function Player:onCloseWidget() self:onSuspend() end
function Player:onCloseDocument() self:onSuspend() end
function Player:onFlushSettings() self.controller:checkpoint() end
function Player:onExit() self:onSuspend() end

return Player
