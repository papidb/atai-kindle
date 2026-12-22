#!/usr/bin/env python3
"""Protocol-only test double. Does not decode or play audio."""
import os
import select
import sys
import time

args = sys.argv[1:]
fifo = args[args.index("-input") + 1].removeprefix("file=")
position = float(args[args.index("-ss") + 1])
speed = float(args[args.index("-speed") + 1])
paused = False
fd = os.open(fifo, os.O_RDWR | os.O_NONBLOCK)
last = time.monotonic()
pending = b""
while True:
    select.select([fd], [], [], 0.02)
    now = time.monotonic()
    if not paused:
        position += (now - last) * speed
    last = now
    if position >= 120:
        print("ID_EXIT=EOF", flush=True)
        raise SystemExit(0)
    try:
        pending += os.read(fd, 4096)
    except BlockingIOError:
        continue
    while b"\n" in pending:
        line, pending = pending.split(b"\n", 1)
        command = line.decode().removeprefix("pausing_keep_force ").removeprefix("pausing_keep ")
        if command == "quit":
            raise SystemExit(0)
        elif command == "pause":
            paused = not paused
        elif command.startswith("seek_chapter "):
            position = int(command.split()[1]) * 4
        elif command.startswith("seek "):
            position = float(command.split()[1])
        elif command.startswith("speed_set "):
            speed = float(command.split()[1])
        elif command == "get_time_pos":
            print(f"ANS_TIME_POSITION={position:.3f}", flush=True)
        elif command == "get_time_length":
            print("ANS_LENGTH=120.0", flush=True)
        elif command == "get_property chapter":
            print(f"ANS_chapter={min(int(position // 4), 2)}", flush=True)
        elif command == "get_property chapters":
            print("ANS_chapters=3", flush=True)
