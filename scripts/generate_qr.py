"""Генерирует PNG и SVG для проверенного адреса путеводителя."""

import argparse
from pathlib import Path
from urllib.parse import urlsplit

import qrcode
from qrcode.image.svg import SvgPathFillImage


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("url", help="Фактический HTTPS-адрес опубликованного сайта")
    url = parser.parse_args().url
    address = urlsplit(url)
    if address.scheme != "https" or not address.hostname or address.username:
        parser.error("Укажите полный HTTPS-адрес сайта")

    out = Path(__file__).resolve().parents[1] / "docs"
    code = qrcode.QRCode(box_size=10, border=4, error_correction=qrcode.constants.ERROR_CORRECT_M)
    code.add_data(url)
    code.make(fit=True)
    code.make_image(fill_color="black", back_color="white").save(out / "qr-code.png")
    code.make_image(image_factory=SvgPathFillImage).save(out / "qr-code.svg")


if __name__ == "__main__":
    main()
