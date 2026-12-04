"""Генерирует QR-код для проверенного адреса путеводителя."""

import argparse
from pathlib import Path
from urllib.parse import urlsplit

import qrcode
from qrcode.image.svg import SvgPathFillImage


def print_sheet(code, url, root):
    from reportlab.lib.pagesizes import A4
    from reportlab.lib.units import mm
    from reportlab.pdfbase import pdfmetrics
    from reportlab.pdfbase.ttfonts import TTFont
    from reportlab.pdfgen import canvas

    for name, filename in (
        ("PT Serif", "PTSerif-Regular.ttf"),
        ("PT Sans", "PTSans-Regular.ttf"),
    ):
        pdfmetrics.registerFont(TTFont(name, str(root / "assets" / "fonts" / filename)))

    page = canvas.Canvas(str(root / "docs" / "qr-print-a4.pdf"), pagesize=A4)
    page.setTitle("Сад камней. QR-код для печати")
    width, _ = A4
    center = width / 2
    size = 90 * mm
    left, bottom = center - size / 2, 102 * mm

    page.setFont("PT Serif", 42)
    page.drawCentredString(center, 230 * mm, "Сад камней")
    page.setFont("PT Sans", 16)
    page.drawCentredString(center, 216 * mm, "Интерактивный путеводитель")

    matrix = code.get_matrix()
    module = size / len(matrix)
    squares = page.beginPath()
    for row, columns in enumerate(matrix):
        y = bottom + size - (row + 1) * module
        for column, dark in enumerate(columns):
            if dark:
                squares.rect(left + column * module, y, module, module)
    page.drawPath(squares, stroke=0, fill=1)
    page.linkURL(url, (left, bottom, left + size, bottom + size))

    page.setFont("PT Sans", 15)
    page.drawCentredString(center, 88 * mm, "Наведите камеру телефона на QR-код")
    address = url.removeprefix("https://").rstrip("/")
    page.setFont("PT Sans", 12)
    page.drawCentredString(center, 77 * mm, address)
    half_text = pdfmetrics.stringWidth(address, "PT Sans", 12) / 2
    page.linkURL(url, (center - half_text, 76 * mm, center + half_text, 82 * mm))
    page.showPage()
    page.save()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("url", help="Фактический HTTPS-адрес опубликованного сайта")
    parser.add_argument("--print-pdf", action="store_true", help="Создать печатный лист A4")
    args = parser.parse_args()
    url = args.url
    address = urlsplit(url)
    if address.scheme != "https" or not address.hostname or address.username:
        parser.error("Укажите полный HTTPS-адрес сайта")

    root = Path(__file__).resolve().parents[1]
    out = root / "docs"
    code = qrcode.QRCode(box_size=10, border=4, error_correction=qrcode.constants.ERROR_CORRECT_M)
    code.add_data(url)
    code.make(fit=True)
    code.make_image(fill_color="black", back_color="white").save(out / "qr-code.png")
    code.make_image(image_factory=SvgPathFillImage).save(out / "qr-code.svg")
    if args.print_pdf:
        print_sheet(code, url, root)


if __name__ == "__main__":
    main()
