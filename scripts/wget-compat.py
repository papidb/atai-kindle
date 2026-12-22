#!/usr/bin/env python3
"""Small curl-backed adapter for the wget options used by this pinned build."""
import subprocess
import sys

args = sys.argv[1:]
curl = ["/usr/bin/curl", "--fail", "--location", "--retry", "2", "--connect-timeout", "15"]
url = None
i = 0
while i < len(args):
    arg = args[i]
    if arg in ("-O", "--output-document"):
        i += 1
        curl += ["--output", args[i]]
    elif arg.startswith("--output-document="):
        curl += ["--output", arg.split("=", 1)[1]]
    elif arg in ("--no-verbose", "--show-progress") or arg.startswith(("--progress=", "--dns-timeout=", "--read-timeout=", "--tries=", "--connect-timeout=")):
        pass
    elif arg.startswith(("https://", "http://", "file://")):
        if url:
            raise SystemExit("Only one URL is supported")
        url = arg
    else:
        raise SystemExit("Unsupported wget option: " + arg)
    i += 1
if not url:
    raise SystemExit("Missing URL")
raise SystemExit(subprocess.call(curl + [url]))
