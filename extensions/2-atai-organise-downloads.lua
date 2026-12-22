-- Opt-in user patch for KOReader v2026.07.1's OPDS browser.
-- This depends on an internal API; keep the upstream version pinned and retest updates.
local root = G_reader_settings:readSetting("atai_library_root")
if not root then return end
local directory = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local organiser = dofile(directory .. "organiser.lua")
local userpatch = require("userpatch")
userpatch.registerPatchPluginFunc("opds", function()
    local Browser = require("opdsbrowser")
    if Browser._atai_patched then return end
    Browser._atai_patched = true
    local download = Browser.downloadFile
    Browser.downloadFile = function(self, file, url, username, password, callback)
        return download(self, file, url, username, password, function(saved)
            local ok, organised = pcall(organiser.organise, saved, root)
            if callback then callback(ok and organised or saved) end
        end)
    end
end)
