-- Background downloader for the LibriVox plugin. Runs as its own KOReader LuaJIT process:
--   cd /mnt/us/koreader && ./luajit plugins/librivox.koplugin/fetch.lua <job.lua> <status.lua>
-- Uses KOReader's own TLS stack and CA bundle (the 2015 firmware's are too old).
-- Writes to <path>.part and renames on completion; a retry resumes with an HTTP Range request.
require("setupkoenv")
local https = require("ssl.https")
local ltn12 = require("ltn12")
local ffi = require("ffi")
pcall(ffi.cdef, "int truncate(const char *path, long length);")

local job_file, status_file = arg[1], arg[2]
local job = dofile(job_file)

local status = { state = "running", done = 0, total = #job.files, bytes = 0, pid = nil }

local function save()
    local tmp = status_file .. ".tmp"
    local f = io.open(tmp, "w")
    if not f then return end
    f:write(string.format("return { state = %q, done = %d, total = %d, bytes = %d, size = %d, title = %q, current = %q, error = %q }\n",
        status.state, status.done, status.total, status.bytes, status.size or 0, job.title or "",
        status.current or "", status.error or ""))
    f:close()
    os.rename(tmp, status_file)
end

local function filesize(path)
    local f = io.open(path, "rb")
    if not f then return 0 end
    local n = f:seek("end")
    f:close()
    return n or 0
end

local function mkdirs(path)
    local dir = path:match("^(.*)/[^/]*$")
    if dir then os.execute(string.format("mkdir -p %q", dir)) end
end

-- One GET with manual redirects (archive.org sends /download/ to a storage node).
local function fetch(url, part)
    for _ = 1, 6 do
        local have = filesize(part)
        local out = io.open(part, have > 0 and "ab" or "wb")
        if not out then return nil, "cannot write " .. part end
        local counted = have
        local sink = function(chunk, err)
            if chunk then
                out:write(chunk)
                counted = counted + #chunk
                status.bytes = counted
                if counted % (1024 * 1024) < #chunk then save() end
            end
            return 1
        end
        local headers = { ["user-agent"] = "KOReader-LibriVox/1.0" }
        if have > 0 then headers["range"] = "bytes=" .. have .. "-" end
        local ok, code, h = https.request{ url = url, sink = sink, headers = headers, redirect = false }
        out:close()
        code = tonumber(code)
        if code and code ~= 200 and code ~= 206 then
            -- A network error keeps the received bytes for a resume. Otherwise drop whatever error or redirect body was written after the good bytes.
            if have == 0 then os.remove(part) else ffi.C.truncate(part, have) end
            status.bytes = have
        end
        if code == 301 or code == 302 or code == 303 or code == 307 or code == 308 then
            local location = h and (h.location or h.Location)
            if not location then return nil, "redirect without location" end
            url = location
        elseif code == 200 and have > 0 then
            -- Server ignored the range: start over.
            os.remove(part)
        elseif code == 200 or code == 206 then
            return true
        elseif code == 416 then
            return true -- already complete
        else
            -- 4xx (except timeouts and rate limits) will not get better on retry.
            local fatal = code and code >= 400 and code < 500 and code ~= 408 and code ~= 429
            return nil, "HTTP " .. tostring(code or ok), fatal
        end
    end
    return nil, "too many redirects"
end

save()
for i, f in ipairs(job.files) do
    status.current, status.size, status.bytes = f.path:match("[^/]+$"), f.size or 0, 0
    save()
    local existing = io.open(f.path, "rb")
    if existing then
        existing:close()
    else
        mkdirs(f.path)
        local part = f.path .. ".part"
        local ok, err, fatal
        for attempt = 1, 5 do
            ok, err, fatal = fetch(f.url, part)
            if ok or fatal then break end
            os.execute("sleep " .. (attempt * 5))
        end
        if not ok then
            status.state, status.error = "failed", tostring(err)
            save()
            os.exit(1)
        end
        os.rename(part, f.path)
    end
    status.done = i
    save()
end
status.state, status.current = "finished", ""
save()
