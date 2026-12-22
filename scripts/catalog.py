"""Loopback-only OPDS test catalog. Not required for real-world public catalogs."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit, parse_qs
from html import escape
import argparse
from fixtures import FIXTURES

BOOKS = [
    ("voyage.epub", "A Test Voyage", "application/epub+zip"),
    ("rendering.pdf", "Rendering Test", "application/pdf"),
]


class Handler(BaseHTTPRequestHandler):
    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        parsed = urlsplit(self.path)
        if parsed.path == "/opds":
            query = parse_qs(parsed.query).get("q", [""])[0].casefold()
            entries = ""
            for filename, title, mime in BOOKS:
                if query not in (title + " Test Author").casefold():
                    continue
                entries += f'<entry><id>urn:atai:{filename}</id><title>{escape(title)}</title><updated>2026-12-22T00:00:00Z</updated><author><name>Test Author</name></author><rights>CC0 test fixture</rights><link rel="http://opds-spec.org/acquisition" type="{mime}" href="/books/{filename}"/><link rel="http://opds-spec.org/image" type="image/png" href="/cover.png"/></entry>'
            data = ('<?xml version="1.0"?><feed xmlns="http://www.w3.org/2005/Atom"><id>urn:atai:catalog</id><title>ATAI Test Catalog</title><updated>2026-12-22T00:00:00Z</updated><link rel="search" type="application/atom+xml" href="/opds?q={searchTerms}"/>' + entries + '</feed>').encode()
            return self.send(data, "application/atom+xml;profile=opds-catalog")
        files = {"/books/" + f: (f, mime) for f, _, mime in BOOKS}
        files["/cover.png"] = ("cover.png", "image/png")
        if parsed.path in files:
            filename, mime = files[parsed.path]
            return self.send((FIXTURES / filename).read_bytes(), mime)
        self.send_error(404)

    def send(self, data, mime):
        self.send_response(200)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(data)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    print(f"OPDS: http://127.0.0.1:{args.port}/opds", flush=True)
    ThreadingHTTPServer(("127.0.0.1", args.port), Handler).serve_forever()
