-- Pure helpers for the LibriVox plugin: URLs, response parsing and file names.
-- No KOReader UI here, so the Mac tests can load it with plain LuaJIT.
local M = {}

M.SEARCH_URL = "https://archive.org/advancedsearch.php"
M.METADATA_URL = "https://archive.org/metadata/"
M.DOWNLOAD_URL = "https://archive.org/download/"

local function urlencode(s)
    return (tostring(s):gsub("[^%w%-_%.~]", function(c) return string.format("%%%02X", c:byte()) end))
end
M.urlencode = urlencode

-- LibriVox recordings live in the Internet Archive collection "librivoxaudio".
function M.searchUrl(query, rows)
    query = tostring(query or ""):gsub("[%z\1-\31]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    assert(query ~= "", "Search text required")
    -- Words become a title-or-creator search; quotes and brackets are dropped so users cannot break the query.
    local words = {}
    for w in query:gmatch("[^%s\"%(%):%[%]{}]+") do words[#words + 1] = w end
    local q = string.format("collection:librivoxaudio AND (title:(%s) OR creator:(%s))",
        table.concat(words, " "), table.concat(words, " "))
    local params = {
        "q=" .. urlencode(q),
        "fl[]=identifier", "fl[]=title", "fl[]=creator", "fl[]=runtime", "fl[]=language",
        "sort[]=" .. urlencode("downloads desc"),
        "rows=" .. tostring(rows or 30), "output=json",
    }
    return M.SEARCH_URL .. "?" .. table.concat(params, "&")
end

local function first(v)
    if type(v) == "table" then return v[1] end
    return v
end

function M.parseSearch(data)
    local out = {}
    local docs = type(data) == "table" and type(data.response) == "table" and data.response.docs or {}
    for _, d in ipairs(docs) do
        if type(d.identifier) == "string" and d.identifier:match("^[%w%._%-]+$") then
            out[#out + 1] = {
                id = d.identifier,
                title = tostring(first(d.title) or d.identifier),
                author = first(d.creator) and tostring(first(d.creator)) or nil,
                runtime = first(d.runtime) and tostring(first(d.runtime)) or nil,
                language = first(d.language) and tostring(first(d.language)) or nil,
            }
        end
    end
    return out
end

local function natural_less(a, b)
    local function key(s) return (s:lower():gsub("%d+", function(n) return string.format("%012d", tonumber(n)) end)) end
    return key(a) < key(b)
end

-- Prefer the chaptered M4B "Audiobook" files; otherwise the 64 kb/s MP3 section files.
function M.chooseFiles(metadata)
    local files = type(metadata) == "table" and metadata.files or {}
    local m4b, mp3 = {}, {}
    for _, f in ipairs(files) do
        local name = type(f.name) == "string" and f.name or ""
        if not name:find("/", 1, true) and not name:find("%.%.") then
            local size = tonumber(f.size)
            if name:lower():match("%.m4b$") then
                m4b[#m4b + 1] = { name = name, size = size }
            elseif f.format == "64Kbps MP3" and name:lower():match("%.mp3$") then
                mp3[#mp3 + 1] = { name = name, size = size }
            end
        end
    end
    local list, kind = (#m4b > 0) and m4b or mp3, (#m4b > 0) and "m4b" or "mp3"
    table.sort(list, function(a, b) return natural_less(a.name, b.name) end)
    local total = 0
    for _, f in ipairs(list) do total = total + (f.size or 0) end
    return list, kind, total
end

function M.safeName(s, limit)
    s = tostring(s or ""):gsub("[%z\1-\31/\\:*?\"<>|]", "_"):gsub("%s+", " ")
        :gsub("^[%s%.]+", ""):gsub("[%s%.]+$", "")
    limit = limit or 120
    if #s > limit then
        s = s:sub(1, limit):gsub("[\194-\244][\128-\191]*$", ""):gsub("[%s%.]+$", "")
    end
    return s
end

-- Flat names, matching the library rule: "<Title> - <Author>.m4b", parts and sections numbered.
-- One M4B: a single file in root. Several M4B parts or MP3 sections: a "<Title> - <Author>" folder.
function M.destinations(root, book, files, kind)
    local base = M.safeName(book.title, 120)
    if base == "" then base = M.safeName(book.id, 120) end
    local author = M.safeName(book.author, 60)
    if author ~= "" then base = base .. " - " .. author end
    local out = {}
    if kind == "m4b" and #files == 1 then
        out[1] = { url_name = files[1].name, path = root .. "/" .. base .. ".m4b", size = files[1].size }
        return out, nil
    end
    local dir = root .. "/" .. base
    for i, f in ipairs(files) do
        local label = kind == "m4b" and string.format("Part %d", i) or string.format("%02d", i)
        out[i] = { url_name = f.name, path = string.format("%s/%s - %s.%s", dir, base, label, kind), size = f.size }
    end
    return out, dir
end

function M.downloadUrl(id, name)
    return M.DOWNLOAD_URL .. urlencode(id) .. "/" .. (urlencode(name):gsub("%%2F", "/"))
end

function M.formatSize(bytes)
    if not bytes or bytes <= 0 then return "unknown size" end
    if bytes >= 1024 * 1024 * 1024 then return string.format("%.1f GB", bytes / 1024 ^ 3) end
    return string.format("%.0f MB", bytes / 1024 ^ 2)
end

return M
