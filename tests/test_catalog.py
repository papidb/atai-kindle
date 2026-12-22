"""Fixture server contract tests, separate from the KOReader integration suite."""
import hashlib
import sys
import threading
import urllib.request
import xml.etree.ElementTree as ET
from http.server import ThreadingHTTPServer
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from catalog import Handler
from fixtures import FIXTURES, generate
import pytest


@pytest.fixture(scope="module")
def server():
    generate()
    httpd = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=httpd.serve_forever, daemon=True)
    thread.start()
    yield f"http://127.0.0.1:{httpd.server_port}"
    httpd.shutdown()
    httpd.server_close()
    thread.join()


def test_browse_catalog(server):
    tree = ET.fromstring(urllib.request.urlopen(server + "/opds").read())
    assert len(tree.findall("{http://www.w3.org/2005/Atom}entry")) == 2


def test_head_catalog(server):
    request = urllib.request.Request(server + "/opds", method="HEAD")
    with urllib.request.urlopen(request) as response:
        assert response.status == 200
        assert "application/atom+xml" in response.headers["Content-Type"]
        assert int(response.headers["Content-Length"]) > 0
        assert response.read() == b""


@pytest.mark.parametrize("query,expected", [("voyage", 1), ("rendering", 1), ("missing", 0), ("Test%20Author", 2)])
def test_search(server, query, expected):
    tree = ET.fromstring(urllib.request.urlopen(server + "/opds?q=" + query).read())
    assert len(tree.findall("{http://www.w3.org/2005/Atom}entry")) == expected


@pytest.mark.parametrize("filename", ["voyage.epub", "rendering.pdf"])
def test_download_integrity(server, filename):
    with urllib.request.urlopen(server + "/books/" + filename) as response:
        content = response.read()
    assert hashlib.sha256(content).digest() == hashlib.sha256((FIXTURES / filename).read_bytes()).digest()


def test_unknown_and_traversal_rejected(server):
    from urllib.error import HTTPError
    for path in ("/missing", "/books/../../README.md"):
        with pytest.raises(HTTPError) as exc:
            urllib.request.urlopen(server + path)
        assert exc.value.code == 404


def test_epub_structure(server):
    with ZipFile(FIXTURES / "voyage.epub") as book:
        assert book.namelist()[0] == "mimetype"
        assert book.getinfo("mimetype").compress_type == 0
        assert book.testzip() is None
