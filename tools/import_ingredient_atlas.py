"""Import public generic vocabulary from a pinned Ingredient Atlas revision.

Development source only. Alias language and retail unit semantics are not
established by this dataset; the runtime compiler must curate them.
"""

import hashlib
import json
from pathlib import Path
from urllib.request import urlopen


ROOT = Path(__file__).resolve().parents[1]
DESTINATION = ROOT / "catalog" / "ingredient-atlas"
REVISION = "d61454f74483bc0544fcf2a96824bf100c37f174"
SOURCE = f"https://raw.githubusercontent.com/ionmesca/ingredient-atlas/{REVISION}/"
SOURCE_BLOBS = {
    "data/manifest.compact.json": "80c05481abfbaa10b0d182ff8453bd1faaed0f10",
    "LICENSE-DATA.md": "ee85884bab71612d30497b736f68ecf4724c41e8",
}


def git_blob_hash(data):
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def read_source(path):
    with urlopen(SOURCE + path, timeout=120) as response:
        data = response.read()
    if git_blob_hash(data) != SOURCE_BLOBS[path]:
        raise ValueError(f"Unexpected upstream Git blob: {path}")
    return data


def build_vocabulary(data):
    source = json.loads(data)
    if (source.get("publicReleaseApproved") is not True
            or source["license"]["metadata"] != "CC0-1.0"):
        raise ValueError("Source is not approved public CC0 metadata")
    rows = []
    for identifier, record in sorted(source["recordsBySlug"].items()):
        if (identifier != record["slug"] or not identifier
                or not record["displayName"] or not record["category"]
                or record["license"]["metadata"] != "CC0-1.0"
                or not isinstance(record["aliases"], list)
                or any(not isinstance(alias, str) or not alias.strip()
                       for alias in record["aliases"])):
            raise ValueError(f"Malformed or unlicensed record: {identifier}")
        rows.append([identifier, record["displayName"], record["category"],
                     record.get("subcategory"), record["aliases"]])
    return rows


def encode_vocabulary(rows):
    lines = [json.dumps(row, ensure_ascii=False, separators=(",", ":"))
             for row in rows]
    return ("[\n" + ",\n".join(lines) + "\n]\n").encode("utf-8")


def main():
    source = read_source("data/manifest.compact.json")
    license_data = read_source("LICENSE-DATA.md")
    rows = build_vocabulary(source)
    if len(rows) != 1896 or sum(len(row[4]) for row in rows) != 9100:
        raise ValueError("Unexpected count for the pinned revision")
    payload = encode_vocabulary(rows)
    DESTINATION.mkdir(parents=True, exist_ok=True)
    (DESTINATION / "vocabulary.json").write_bytes(payload)
    (DESTINATION / "LICENSE-DATA.md").write_bytes(license_data)
    print(f"{len(rows)} records; {len(payload)} UTF-8 bytes")
    print(f"Git blob: {git_blob_hash(payload)}")


if __name__ == "__main__":
    main()
