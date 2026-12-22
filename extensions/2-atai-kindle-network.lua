-- KOReader user patch for the Kindle Touch (K5), firmware 5.3.7.3.
-- 1. Keeps TCP 2222 (KOReader SSH) open in the firmware firewall. The stock SSH plugin's
--    conntrack rule is appended after the firmware rules and Wi-Fi reconnects reload them.
-- 2. Turns Wi-Fi power saving off, which otherwise makes the device miss incoming ARP.
-- 3. Writes network diagnostics to /mnt/us/koreader/atai-net.log (overwritten at each start).
--    Optional: /mnt/us/koreader/atai-setup-host holds one LAN IP that the diagnostics ping.
local Device = require("device")
if not Device:isKindle() then return end

local log = "/mnt/us/koreader/atai-net.log"
local hf = io.open("/mnt/us/koreader/atai-setup-host", "r")
local host = hf and hf:read("*l") or "192.168.88.1"
if hf then hf:close() end

local script = [[
exec >]] .. log .. [[ 2>&1
diag() {
  echo "=== $1 $(date)"
  iptables -L -n -v --line-numbers
  ifconfig wlan0; route -n; arp -n 2>/dev/null || cat /proc/net/arp
  iwconfig wlan0 | grep -i -e power -e quality
  netstat -tn 2>/dev/null | grep 2222
  ping -c 2 -W 2 ]] .. host .. [[ ; ping -c 2 -W 2 192.168.88.1
  ps | grep -e dropbear -e atai | grep -v grep
}
echo "start $(date)"; uname -a; iptables -V
parent=$1
n=0
while kill -0 "$parent" 2>/dev/null; do
  iptables -L INPUT -n | grep -q "^ACCEPT *tcp .*tcp dpt:2222 *$" || iptables -I INPUT 1 -p tcp --dport 2222 -j ACCEPT
  iptables -L OUTPUT -n | grep -q "^ACCEPT *tcp .*tcp spt:2222 *$" || iptables -I OUTPUT 1 -p tcp --sport 2222 -j ACCEPT
  iwconfig wlan0 power off 2>/dev/null
  n=$((n + 1))
  case "$n" in 1|3|8|20) diag "pass $n" ;; esac
  sleep 15
done
echo "exit $(date)"
]]

local f = io.open("/tmp/atai-net.sh", "w")
if f then
    f:write(script)
    f:close()
    local ffi = require("ffi")
    pcall(ffi.cdef, "int getpid(void);")
    os.execute(string.format("sh /tmp/atai-net.sh %d </dev/null >/dev/null 2>&1 &", ffi.C.getpid()))
end
