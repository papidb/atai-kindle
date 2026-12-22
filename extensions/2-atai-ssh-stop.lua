-- KOReader user patch for the Kindle Touch (K5), firmware 5.3.7.3: makes "SSH server" stop work.
-- The stock SSH plugin signals dropbear with `pkill -P <pid> && kill <pid>`. BusyBox 1.17 on this
-- firmware has no `pkill -P`, so the && chain never sends the signal and the stop always fails.
-- This replacement signals the children (found through /proc) and the server directly.
local Device = require("device")
if not Device:isKindle() then return end

local userpatch = require("userpatch")
userpatch.registerPatchPluginFunc("SSH", function(SSH)
    local util = require("util")
    local ffiutil = require("ffi/util")
    local pid_path = "/tmp/dropbear_koreader.pid"

    local function alive(pid) return pid and util.pathExists("/proc/" .. pid) end

    local function children(pid)
        local list = {}
        local p = io.popen("cat /proc/[0-9]*/stat 2>/dev/null")
        if not p then return list end
        for line in p:lines() do
            local child, parent = line:match("^(%d+) %b() %S+ (%d+)")
            if parent and tonumber(parent) == pid then table.insert(list, tonumber(child)) end
        end
        p:close()
        return list
    end

    local function signal(sig, pid)
        for _, child in ipairs(children(pid)) do os.execute(string.format("kill -%s %d 2>/dev/null", sig, child)) end
        os.execute(string.format("kill -%s %d 2>/dev/null", sig, pid))
    end

    function SSH:stopPlugin(force)
        if not self:isRunning() then return true end
        local f = io.open(pid_path, "r")
        local pid = f and tonumber(f:read("*l") or "")
        if f then f:close() end
        if pid then
            signal("TERM", pid)
            for _ = 1, 20 do
                if not alive(pid) then break end
                ffiutil.sleep(0.1)
            end
            if alive(pid) and force then
                signal("KILL", pid)
                for _ = 1, 10 do
                    if not alive(pid) then break end
                    ffiutil.sleep(0.1)
                end
            end
        end
        os.execute("iptables -D INPUT -p tcp --dport " .. self.SSH_port
            .. " -m conntrack --ctstate NEW,ESTABLISHED -j ACCEPT 2>/dev/null")
        os.execute("iptables -D OUTPUT -p tcp --sport " .. self.SSH_port
            .. " -m conntrack --ctstate ESTABLISHED -j ACCEPT 2>/dev/null")
        if alive(pid) then return false, "dropbear process did not exit" end
        os.remove(pid_path)
        return true
    end
end)
