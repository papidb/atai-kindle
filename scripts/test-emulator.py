"""Exercise KOReader's native runtime in separate processes with a local OPDS server."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile
import threading
from http.server import ThreadingHTTPServer
from catalog import Handler
from fixtures import generate

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--public", action="store_true", help="Also test the live Standard Ebooks catalog")
    args = parser.parse_args()
    generate()
    candidates = list((ROOT / "vendor/koreader").glob("koreader-emulator-*/koreader/luajit"))
    if len(candidates) != 1:
        raise SystemExit("Build the emulator first: bash scripts/build-emulator.sh")
    runtime = candidates[0].parent
    testdir = Path(tempfile.mkdtemp(prefix="test-run-", dir=ROOT / "local"))
    home = testdir / "profile"
    home.mkdir()
    httpd = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    server = threading.Thread(target=httpd.serve_forever, daemon=True)
    server.start()
    env = os.environ | {
        "ATAI_ROOT": str(ROOT), "ATAI_TEST_DIR": str(testdir),
        "ATAI_CATALOG": f"http://127.0.0.1:{httpd.server_port}", "KO_HOME": str(home),
        "EMULATE_READER_W": "600", "EMULATE_READER_H": "800",
        "EMULATE_READER_DPI": "167", "SDL_VIDEODRIVER": "dummy",
    }
    codes = []
    try:
        for phase in ["write", "read", "audio"] + (["public"] if args.public else []):
            env["ATAI_PHASE"] = phase
            log = ROOT / "artifacts" / f"emulator-{phase}.log"
            with log.open("w") as output:
                proc = subprocess.run([str(runtime / "luajit"), str(ROOT / "tests/emulator.lua")], cwd=runtime, env=env, stdout=output, stderr=subprocess.STDOUT, timeout=180)
            print(f"{phase}: exit={proc.returncode}; {log.relative_to(ROOT)}", flush=True)
            lines = log.read_text().splitlines()
            print("\n".join(line for line in lines if line.startswith(("PASS ", "FAIL "))), flush=True)
            if proc.returncode:
                print("\n".join(lines[-65:]), flush=True)
            codes.append(proc.returncode)
    finally:
        httpd.shutdown()
        httpd.server_close()
        server.join()
    print("Test data:", testdir)
    raise SystemExit(1 if any(codes) else 0)


if __name__ == "__main__":
    main()
