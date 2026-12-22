-- LibriVox: search and download free public-domain audiobooks (Internet Archive "librivoxaudio").
-- Downloads run in a separate LuaJIT process so the reader stays usable; files land in the
-- Touch Audio folder as "<Title> - <Author>.m4b" (or a folder of parts / MP3 sections).
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local ConfirmBox = require("ui/widget/confirmbox")
local Menu = require("ui/widget/menu")
local NetworkMgr = require("ui/network/manager")
local Device = require("device")
local PluginShare = require("pluginshare")
local http = require("socket.http")
local ltn12 = require("ltn12")
local socket = require("socket")
local socketutil = require("socketutil")
local json = require("json")
local util = require("util")

local directory = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local LV = dofile(directory .. "lv.lua")

local LibriVox = WidgetContainer:extend{ name = "librivox", is_doc_only = false }

local STATUS = "/tmp/librivox-status.lua"
local JOB = "/tmp/librivox-job.lua"
local PID = "/tmp/librivox.pid"

function LibriVox:init()
    self.root = G_reader_settings:readSetting("librivox_dir")
        or (Device:isKindle() and "/mnt/us/audiobooks" or (G_reader_settings:readSetting("home_dir") or ".") .. "/audiobooks")
    self.ui.menu:registerToMainMenu(self)
    self.tick = function() self:onTick() end
    if self:running() then UIManager:scheduleIn(5, self.tick) end
end

function LibriVox:notice(text, timeout) UIManager:show(InfoMessage:new{ text = text, timeout = timeout }) end

function LibriVox:addToMainMenu(items)
    items.librivox = { text = "LibriVox audiobooks", sorting_hint = "search", sub_item_table = {
        { text = "Search LibriVox…", callback = function() self:askSearch() end },
        { text = "Download status", callback = function() self:showStatus() end },
        { text = "Cancel download", callback = function() self:cancel() end },
    } }
end

local function getJson(url)
    local sink = {}
    socketutil:set_timeout(socketutil.LARGE_BLOCK_TIMEOUT, socketutil.LARGE_TOTAL_TIMEOUT)
    local code = socket.skip(1, http.request{ url = url, sink = ltn12.sink.table(sink),
        headers = { ["Accept-Encoding"] = "identity", ["User-Agent"] = socketutil.USER_AGENT } })
    socketutil:reset_timeout()
    if code ~= 200 then return nil, "HTTP " .. tostring(code) end
    local ok, data = pcall(json.decode, table.concat(sink))
    if not ok then return nil, "Invalid response" end
    return data
end

function LibriVox:askSearch()
    local dialog
    dialog = InputDialog:new{
        title = "Search LibriVox (title or author)",
        input = self.last_query or "",
        buttons = {{
            { text = "Cancel", id = "close", callback = function() UIManager:close(dialog) end },
            { text = "Search", is_enter_default = true, callback = function()
                local q = dialog:getInputText()
                UIManager:close(dialog)
                if q and q:match("%S") then
                    self.last_query = q
                    NetworkMgr:runWhenOnline(function() self:search(q) end)
                end
            end },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function LibriVox:search(query)
    local wait = InfoMessage:new{ text = "Searching LibriVox…" }
    UIManager:show(wait)
    UIManager:forceRePaint()
    local data, err = getJson(LV.searchUrl(query, 40))
    UIManager:close(wait)
    if not data then self:notice("Search failed: " .. tostring(err)); return end
    local books = LV.parseSearch(data)
    if #books == 0 then self:notice("No LibriVox recordings found for “" .. query .. "”."); return end
    local items = {}
    for _, b in ipairs(books) do
        local mandatory = b.runtime or ""
        items[#items + 1] = {
            text = b.author and (b.title .. " — " .. b.author) or b.title,
            mandatory = mandatory,
            callback = function() NetworkMgr:runWhenOnline(function() self:offer(b) end) end,
        }
    end
    self.menu = Menu:new{
        title = "LibriVox: " .. query,
        item_table = items,
        is_borderless = true, is_popout = false,
        width = Device.screen:getWidth(), height = Device.screen:getHeight(),
        close_callback = function() UIManager:close(self.menu) end,
    }
    UIManager:show(self.menu)
end

function LibriVox:offer(book)
    if self:running() then self:notice("A LibriVox download is already running. See Download status."); return end
    local wait = InfoMessage:new{ text = "Reading file list…" }
    UIManager:show(wait)
    UIManager:forceRePaint()
    local meta, err = getJson(LV.METADATA_URL .. LV.urlencode(book.id))
    UIManager:close(wait)
    if not meta then self:notice("Could not read the recording: " .. tostring(err)); return end
    local files, kind, total = LV.chooseFiles(meta)
    if #files == 0 then self:notice("This recording has no M4B or MP3 files."); return end
    local dests, dir = LV.destinations(self.root, book, files, kind)
    local what = kind == "m4b"
        and (#files == 1 and "1 chaptered M4B file" or string.format("%d chaptered M4B parts", #files))
        or string.format("%d MP3 sections (no M4B available)", #files)
    UIManager:show(ConfirmBox:new{
        text = string.format("%s\n%s\n\nDownload %s, %s, to %s?",
            book.title, book.author or "", what, LV.formatSize(total), dir or self.root),
        ok_text = "Download",
        ok_callback = function() self:start(book, dests) end,
    })
end

function LibriVox:running()
    local f = io.open(PID, "r")
    if not f then return false end
    local pid = tonumber(f:read("*l") or "")
    f:close()
    return pid and util.pathExists("/proc/" .. pid) and pid or false
end

function LibriVox:start(book, dests)
    local job = { "return { title = ", string.format("%q", book.title), ", files = {" }
    for _, d in ipairs(dests) do
        job[#job + 1] = string.format("{ url = %q, path = %q, size = %d },",
            LV.downloadUrl(book.id, d.url_name), d.path, d.size or 0)
    end
    job[#job + 1] = "} }\n"
    local f = io.open(JOB, "w")
    if not f then self:notice("Could not write the download job."); return end
    f:write(table.concat(job))
    f:close()
    os.remove(STATUS)
    local koreader = directory:match("^(.*/)plugins/") or "./"
    os.execute(string.format("cd %q && (./luajit %q %q %q >/tmp/librivox.log 2>&1 & echo $! > %q)",
        koreader, directory .. "fetch.lua", JOB, STATUS, PID))
    self:notice("Download started. It continues while you read; keep Wi-Fi on.\nSee LibriVox audiobooks → Download status.", 5)
    UIManager:scheduleIn(5, self.tick)
end

function LibriVox:readStatus()
    local ok, s = pcall(dofile, STATUS)
    return ok and type(s) == "table" and s or nil
end

-- While the downloader runs, keep the device from suspending (suspend drops Wi-Fi).
function LibriVox:onTick()
    local pid = self:running()
    if pid then
        if not self.awake then
            self.prior_suspend = PluginShare.pause_auto_suspend
            PluginShare.pause_auto_suspend, self.awake = true, true
        end
        if Device:isKindle() and Device.powerd.resetT1Timeout then Device.powerd:resetT1Timeout() end
        UIManager:scheduleIn(30, self.tick)
        return
    end
    if self.awake then
        PluginShare.pause_auto_suspend, self.awake = self.prior_suspend, nil
        local s = self:readStatus()
        if s and s.state == "finished" then
            self:notice("LibriVox download finished:\n" .. s.title .. "\n\nOpen it with Touch Audio.")
        elseif s then
            self:notice("LibriVox download stopped: " .. (s.error ~= "" and s.error or s.state))
        end
    end
end

function LibriVox:showStatus()
    local s = self:readStatus()
    if not s then self:notice(self:running() and "Starting…" or "No LibriVox download yet."); return end
    local pct = s.size > 0 and string.format(" (%d%%)", math.floor(s.bytes * 100 / s.size)) or ""
    self:notice(string.format("%s\n\n%s: file %d of %d done\n%s%s%s",
        s.title, s.state, s.done, s.total, s.current ~= "" and (s.current .. "\n") or "",
        LV.formatSize(s.bytes) .. pct, s.error ~= "" and ("\n" .. s.error) or ""))
end

function LibriVox:cancel()
    local pid = self:running()
    if not pid then self:notice("No LibriVox download is running."); return end
    os.execute("kill " .. pid)
    self:notice("Download cancelled. Partial files end in .part and are resumed if you download the book again.")
end

function LibriVox:onSuspend()
    -- Nothing to stop: the downloader is a separate process. Restore the suspend flag.
    if self.awake then PluginShare.pause_auto_suspend, self.awake = self.prior_suspend, nil end
end

return LibriVox
