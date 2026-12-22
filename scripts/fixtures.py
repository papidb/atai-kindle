"""Generate original, redistributable EPUB/PDF fixtures; never use device books."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED
from PIL import Image, ImageDraw, ImageFont
from reportlab.pdfgen import canvas

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "local/fixtures"


def generate():
    FIXTURES.mkdir(parents=True, exist_ok=True)
    cover = Image.new("RGB", (600, 800), "#ece8df")
    draw = ImageDraw.Draw(cover)
    font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial.ttf", 38)
    draw.rectangle((30, 30, 570, 770), outline="#243a40", width=5)
    draw.text((60, 150), "ATAI READER LAB", font=font, fill="#243a40")
    draw.text((60, 260), "A Test Voyage", font=font, fill="#243a40")
    draw.text((60, 650), "Test Author", font=font, fill="#243a40")
    cover.save(FIXTURES / "cover.png")
    sleep = Image.new("L", (600, 800), 245)
    sleep_draw = ImageDraw.Draw(sleep)
    sleep_draw.rectangle((30, 30, 570, 770), outline=35, width=5)
    sleep_draw.text((60, 280), "SLEEP", font=font, fill=35)
    sleep_draw.text((60, 370), "Offline reading lab", font=font, fill=35)
    sleep.save(FIXTURES / "sleep.png")
    with ZipFile(FIXTURES / "voyage.epub", "w", compression=ZIP_DEFLATED) as z:
        z.writestr("mimetype", "application/epub+zip", compress_type=ZIP_STORED)
        z.writestr("META-INF/container.xml", '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>')
        manifest = '<item id="cover" href="cover.png" media-type="image/png"/><item id="coverpage" href="cover.xhtml" media-type="application/xhtml+xml"/><item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>'
        spine = '<itemref idref="coverpage"/>'
        nav = ""
        for n in range(1, 4):
            manifest += f'<item id="c{n}" href="c{n}.xhtml" media-type="application/xhtml+xml"/>'
            spine += f'<itemref idref="c{n}"/>'
            nav += f'<navPoint id="n{n}" playOrder="{n}"><navLabel><text>Chapter {n}</text></navLabel><content src="c{n}.xhtml"/></navPoint>'
            paragraphs = "".join(f'<p>Chapter {n}, paragraph {i}: The reader followed the coast and kept a careful record of the voyage. Each page offered another opportunity to test layout, navigation, and remembered progress.</p>' for i in range(1, 41))
            z.writestr(f"OEBPS/c{n}.xhtml", f'<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title>Chapter {n}</title></head><body><h1>Chapter {n}</h1>{paragraphs}</body></html>')
        z.writestr("OEBPS/cover.png", (FIXTURES / "cover.png").read_bytes())
        z.writestr("OEBPS/cover.xhtml", '<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title>Cover</title></head><body><img src="cover.png" alt="A Test Voyage cover"/></body></html>')
        z.writestr("OEBPS/content.opf", f'<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">urn:atai:voyage</dc:identifier><dc:title>A Test Voyage</dc:title><dc:creator>Test Author</dc:creator><dc:language>en</dc:language><dc:rights>CC0</dc:rights><meta name="cover" content="cover"/></metadata><manifest>{manifest}</manifest><spine toc="ncx">{spine}</spine></package>')
        z.writestr("OEBPS/toc.ncx", f'<?xml version="1.0"?><ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1"><head><meta name="dtb:uid" content="urn:atai:voyage"/></head><docTitle><text>A Test Voyage</text></docTitle><navMap>{nav}</navMap></ncx>')
    pdf = canvas.Canvas(str(FIXTURES / "rendering.pdf"), pagesize=(600, 800), invariant=1)
    pdf.setTitle("Rendering Test")
    pdf.setAuthor("Test Author")
    for n in range(1, 4):
        pdf.setFont("Helvetica-Bold", 28)
        pdf.drawString(45, 735, f"PDF rendering test - page {n}")
        pdf.setFont("Helvetica", 16)
        for i in range(12):
            pdf.drawString(45, 675 - i * 30, f"Line {i + 1}: readable text, numbers 0123456789.")
        pdf.rect(45, 130, 510, 120)
        for i in range(6):
            pdf.setFillGray(i / 5)
            pdf.rect(46 + i * 84, 131, 84, 118, fill=1, stroke=0)
        pdf.setFillGray(0)
        pdf.showPage()
    pdf.save()
    print(FIXTURES)


if __name__ == "__main__":
    generate()
