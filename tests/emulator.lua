-- Runs inside the real native KOReader runtime; no Kindle device backend is mocked.
require("setupkoenv")
package.path = "spec/front/unit/?.lua;plugins/opds.koplugin/?.lua;" .. package.path
require("commonrequire")
disable_plugins()
local root = assert(os.getenv("ATAI_ROOT"))
local phase = os.getenv("ATAI_PHASE") or "write"
local out = root .. "/artifacts"
local runtime = assert(os.getenv("ATAI_TEST_DIR"))
local fixtures = root .. "/local/fixtures"
local UI = require("ui/uimanager")
local Device = require("device")
local Screen = Device.screen
local Registry = require("document/documentregistry")
local Reader = require("apps/reader/readerui")
local DocSettings = require("docsettings")
local util = require("util")
local ffiUtil = require("ffi/util")
local lfs = require("libs/libkoreader-lfs")
local json = require("json")
local results = {}
local failed = 0
util.makePath(runtime)
util.makePath(out)

local function test(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    results[#results + 1] = { name = name, passed = ok, error = not ok and tostring(err) or nil }
    print((ok and "PASS " or "FAIL ") .. name)
    if not ok then failed = failed + 1; print(err) end
end

local function open(file)
    local reader = Reader:new{ dimen = Screen:getSize(), document = assert(Registry:openDocument(file)) }
    UI:show(reader)
    UI:forceRePaint()
    return reader
end
local function close(reader)
    reader:onClose()
    UI:quit()
end
local function readfile(path)
    local f = assert(io.open(path, "rb"))
    local value = f:read("*a")
    f:close()
    return value
end

if phase == "write" then
    test("EPUB rendering and saved position", function()
        local file = runtime .. "/voyage.epub"
        assert(not ffiUtil.copyFile(fixtures .. "/voyage.epub", file))
        local r = open(file)
        assert(r.document:getPageCount() > 5)
        r.rolling:onGotoPage(5)
        UI:forceRePaint()
        Screen:shot(out .. "/epub-page5.png")
        r:saveSettings()
        assert(r.doc_settings:readSetting("last_xpointer"))
        close(r)
    end)
    test("PDF rendering and saved position", function()
        local file = runtime .. "/rendering.pdf"
        assert(not ffiUtil.copyFile(fixtures .. "/rendering.pdf", file))
        local r = open(file)
        assert(r.document:getPageCount() == 3)
        r.paging:onGotoPage(2)
        UI:forceRePaint()
        Screen:shot(out .. "/pdf-page2.png")
        r:saveSettings()
        assert(r.doc_settings:readSetting("last_page") == 2)
        close(r)
    end)
    test("OPDS browse, search, and byte-identical downloads", function()
        local Browser = require("opdsbrowser")
        local browser = Browser:new{ settings = {}, servers = {}, downloads = {}, pending_syncs = {} }
        local base = assert(os.getenv("ATAI_CATALOG"))
        local catalog = assert(browser:parseFeed(base .. "/opds"))
        assert(#catalog.feed.entry == 2)
        local search = assert(browser:parseFeed(base .. "/opds?q=voyage"))
        assert(#search.feed.entry == 1)
        assert(search.feed.entry[1].title == "A Test Voyage")
        for _, filename in ipairs({"voyage.epub", "rendering.pdf"}) do
            local destination = runtime .. "/download-" .. filename
            local callback_file
            assert(browser:downloadFile(destination, base .. "/books/" .. filename, nil, nil, function(file) callback_file = file end))
            assert(callback_file == destination)
            assert(readfile(destination) == readfile(fixtures .. "/" .. filename))
        end
        local missing = runtime .. "/failed-download.epub"
        assert(not browser:downloadFile(missing, base .. "/books/missing.epub"))
        assert(not lfs.attributes(missing))
    end)
    test("Automatic OPDS organisation and duplicate protection", function()
        local organiser = dofile(root .. "/extensions/organiser.lua")
        local Browser = require("opdsbrowser")
        local library = runtime .. "/library"
        G_reader_settings:saveSetting("atai_library_root", library)
        local userpatch = require("userpatch")
        -- Trigger the same registered plugin hook used by the desktop app.
        local registered
        local original = userpatch.registerPatchPluginFunc
        userpatch.registerPatchPluginFunc = function(name, fn) assert(name == "opds"); registered = fn end
        dofile(root .. "/extensions/2-atai-organise-downloads.lua")
        userpatch.registerPatchPluginFunc = original
        assert(registered)()
        local browser = Browser:new{ settings = {}, servers = {}, downloads = {}, pending_syncs = {} }
        local incoming = runtime .. "/incoming.epub"
        local received
        assert(browser:downloadFile(incoming, os.getenv("ATAI_CATALOG") .. "/books/voyage.epub", nil, nil, function(file) received = file end))
        assert(received == library .. "/A Test Voyage - Test Author.epub", received)
        assert(lfs.attributes(received, "mode") == "file")
        assert(not lfs.attributes(incoming))
        assert(readfile(received) == readfile(fixtures .. "/voyage.epub"))
        local pdf_incoming = runtime .. "/incoming.pdf"
        local pdf_received
        assert(browser:downloadFile(pdf_incoming, os.getenv("ATAI_CATALOG") .. "/books/rendering.pdf", nil, nil, function(file) pdf_received = file end))
        assert(pdf_received == library .. "/Rendering Test - Test Author.pdf", pdf_received)
        assert(readfile(pdf_received) == readfile(fixtures .. "/rendering.pdf"))
        assert(not ffiUtil.copyFile(fixtures .. "/voyage.epub", incoming))
        local unchanged, reason = organiser.organise(incoming, library)
        assert(unchanged == incoming and reason == "destination exists")
        assert(lfs.attributes(incoming, "mode") == "file")
        assert(not organiser.component("../../bad/name", "unknown"):find("/", 1, true))
        local stateful = runtime .. "/stateful.epub"
        assert(not ffiUtil.copyFile(fixtures .. "/voyage.epub", stateful))
        local settings = DocSettings:open(stateful)
        settings:saveSetting("last_xpointer", "test-position")
        settings:flush()
        local path, why = organiser.organise(stateful, library)
        assert(path == stateful and why == "existing reading state")
    end)
    test("Book-cover and custom-image sleep screens", function()
        local file = runtime .. "/voyage.epub"
        local r = open(file)
        local Saver = require("ui/screensaver")
        G_reader_settings:saveSetting("lastfile", file)
        G_reader_settings:saveSetting("screensaver_show_message", false)
        G_reader_settings:saveSetting("screensaver_type", "cover")
        Saver:setup()
        assert(Saver.screensaver_type == "cover" and Saver.image)
        Saver:show()
        UI:forceRePaint()
        Screen:shot(out .. "/sleep-cover.png")
        Saver:close()
        G_reader_settings:saveSetting("screensaver_type", "document_cover")
        G_reader_settings:saveSetting("screensaver_document_cover", fixtures .. "/sleep.png")
        Saver:setup()
        assert(Saver.image_file == fixtures .. "/sleep.png")
        Saver:show()
        UI:forceRePaint()
        Screen:shot(out .. "/sleep-custom.png")
        Saver:close()
        close(r)
    end)
elseif phase == "read" then
    test("EPUB position survives a separate process", function()
        local r = open(runtime .. "/voyage.epub")
        assert(r.document:getCurrentPage() == 5, tostring(r.document:getCurrentPage()))
        close(r)
    end)
    test("PDF position survives a separate process", function()
        local r = open(runtime .. "/rendering.pdf")
        assert(r.view.state.page == 2, tostring(r.view.state.page))
        close(r)
    end)
elseif phase == "public" then
    test("Public HTTPS catalog through KOReader OPDS", function()
        local Browser = require("opdsbrowser")
        local b = Browser:new{ settings = {}, servers = {}, downloads = {}, pending_syncs = {} }
        local catalog = assert(b:parseFeed("https://standardebooks.org/feeds/opds"))
        assert(catalog.is_opds2 or catalog.feed)
    end)
elseif phase == "audio" then
    test("Touch Audio menu and actual KOReader state persistence", function()
        local PluginLoader = require("pluginloader")
        local old_paths = G_reader_settings:readSetting("extra_plugin_paths")
        G_reader_settings:saveSetting("extra_plugin_paths", {root .. "/audio"})
        local selected
        for _, discovered in ipairs(PluginLoader:_discover()) do
            if discovered.name == "touch-audio" then selected = discovered end
        end
        assert(selected, "Plugin must be discovered through KOReader's documented plugin path")
        local isolated = setmetatable({enabled_plugins = {}, disabled_plugins = {}}, {__index = PluginLoader})
        isolated:_load({selected})
        local Plugin = assert(isolated.enabled_plugins[1], "Plugin failed real loader validation")
        G_reader_settings:saveSetting("extra_plugin_paths", old_paths)
        local host = { menu = { registerToMainMenu = function() end } }
        local player = Plugin:new{ ui = host }
        local menu = {}
        player:addToMainMenu(menu)
        assert(menu.touch_audio and #menu.touch_audio.sub_item_table >= 10)
        local c = player.controller
        c.backend = { start = function() return true end, command = function() return true end,
            stop = function() end, poll = function() return {position = 12.5} end }
        assert(c:open("/virtual/audiobook.m4b"))
        c:tick()
        assert(c:setSpeed(1.25))
        player:onSuspend()
        local reopened = Plugin:new{ ui = host }
        local record = reopened.controller.store:load("/virtual/audiobook.m4b")
        assert(record.position == 12.5 and record.speed == 1.25)
        reopened:onExit()
    end)
end
local f = assert(io.open(out .. "/emulator-" .. phase .. ".json", "w"))
f:write(json.encode(results))
f:close()
os.exit(failed == 0 and 0 or 1)
