-- Organise freshly downloaded files only. Never move a book with existing sidecars.
-- New EPUB/PDF downloads are renamed to <root>/<Title> - <Author>.<ext>.
local lfs = require("libs/libkoreader-lfs")
local Registry = require("document/documentregistry")
local util = require("util")
local M = {}

function M.component(value, fallback)
    value = tostring(value or ""):gsub("[%z\1-\31/\\:*?\"<>|]", "_")
        :gsub("^%s+", ""):gsub("%s+$", ""):gsub("^%.+", "")
    if value == "" then value = fallback end
    return value
end

function M.organise(file, root)
    if not root or root == "" then return file, "disabled" end
    if lfs.symlinkattributes(file, "mode") ~= "file" then return file, "not a regular file" end
    local DocSettings = require("docsettings")
    if lfs.attributes(DocSettings:getSidecarDir(file)) then return file, "existing reading state" end
    local extension = file:match("%.([^.]+)$")
    if extension ~= "epub" and extension ~= "pdf" then return file, "unsupported format" end
    local doc = Registry:openDocument(file)
    if not doc then return file, "unreadable document" end
    local ok, props = pcall(function()
        if doc.loadDocument and not doc:loadDocument(false) then error("metadata load failed") end
        return doc:getProps()
    end)
    doc:close()
    if not ok then return file, "metadata error" end
    local author = M.component(props.authors, "Unknown author")
    local title = M.component(props.title, "Untitled")
    -- Limit the name size in bytes without splitting UTF-8 code points.
    local function shorten(s, limit)
        if #s <= limit then return s end
        s = s:sub(1, limit)
        return (s:gsub("[\194-\244][\128-\191]*$", ""))
    end
    -- Flat layout: <root>/<Title> - <Author>.<ext>. A title is easier to find than an author folder.
    local name = shorten(title, 150) .. " - " .. shorten(author, 80)
    if author == "Unknown author" then name = shorten(title, 200) end
    util.makePath(root)
    local destination = root .. "/" .. name .. "." .. extension
    if destination == file then return file, "already organised" end
    if lfs.symlinkattributes(destination) then return file, "destination exists" end
    local moved, err = os.rename(file, destination)
    if not moved then return file, err end
    return destination, "organised"
end

return M
