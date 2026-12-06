"""Import the pinned MIT-licensed Shopify merchandise taxonomy.

Development-time only; no Shopify API, account, or runtime dependency.
"""

import hashlib
import json
from pathlib import Path
import re
from urllib.request import urlopen


ROOT = Path(__file__).resolve().parents[1]
DESTINATION = ROOT / "catalog" / "shopify"
REVISION = "0b9ed7a4bdd4325aa7761c54ca25955fa70fc9db"
SOURCE = f"https://raw.githubusercontent.com/Shopify/product-taxonomy/{REVISION}/"
SOURCE_BLOBS = {
    "dist/de/categories.txt": "ef676fc97b2e2e5c9b25800a228e9a7c8289919e",
    "dist/en/categories.txt": "3170622c9541fe601090364a8e7bc986e7a9d050",
    "LICENSE": "c8e7e9e16f459c9fee61d2b86896bb6dec8f4e5a",
}
PREFIX = "gid://shopify/TaxonomyCategory/"


def git_blob_hash(data):
    # Git object identity, not a cryptographic signature.
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def read_source(path):
    with urlopen(SOURCE + path, timeout=60) as response:
        data = response.read()
    if git_blob_hash(data) != SOURCE_BLOBS[path]:
        raise ValueError(f"Unexpected upstream Git blob: {path}")
    return data


def parse_categories(data):
    categories = {}
    for line in data.decode("utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        left, separator, label = line.partition(" : ")
        identifier = left.removeprefix(PREFIX).strip()
        names = label.split(" > ")
        if (
            not separator
            or not left.startswith(PREFIX)
            or not re.fullmatch(r"[a-z]{2}(?:-[0-9]+)*", identifier)
            or identifier in categories
            or any(not name.strip() for name in names)
        ):
            raise ValueError(f"Invalid taxonomy row: {line}")
        categories[identifier] = names

    for identifier, names in categories.items():
        parent, separator, _ = identifier.rpartition("-")
        if separator:
            if categories.get(parent) != names[:-1]:
                raise ValueError(f"Invalid parent path: {identifier}")
        elif len(names) != 1:
            raise ValueError(f"Invalid root path: {identifier}")
    return categories


def build_catalog(german, english):
    de = parse_categories(german)
    en = parse_categories(english)
    if not de or de.keys() != en.keys():
        raise ValueError("German and English category IDs do not match")
    return [[identifier, de[identifier][-1], en[identifier][-1]]
            for identifier in sorted(de)]


def encode_catalog(rows):
    # One compact JSON array row per line for reviewable data updates.
    lines = [json.dumps(row, ensure_ascii=False, separators=(",", ":"))
             for row in rows]
    return ("[\n" + ",\n".join(lines) + "\n]\n").encode("utf-8")


def main():
    german = read_source("dist/de/categories.txt")
    english = read_source("dist/en/categories.txt")
    license_data = read_source("LICENSE")
    rows = build_catalog(german, english)
    if len(rows) != 14606:
        raise ValueError("Unexpected count for the pinned revision")
    payload = encode_catalog(rows)
    DESTINATION.mkdir(parents=True, exist_ok=True)
    (DESTINATION / "categories.json").write_bytes(payload)
    (DESTINATION / "LICENSE").write_bytes(license_data)
    print(f"{len(rows)} categories; {len(payload)} UTF-8 bytes")
    print(f"Git blob: {git_blob_hash(payload)}")


if __name__ == "__main__":
    main()
