#!/usr/bin/env python3
"""Restore exact original JPEGs from binary Git chunks before Flutter asset validation/build."""

from __future__ import annotations

import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CHUNK_DIR = ROOT / "build_assets" / "demo_photo_chunks"
TARGET_DIR = ROOT / "assets" / "images" / "demo"

EXPECTED = {
    "demo_apartment_photo_04.jpeg": {
        "size": 4_301_704,
        "chunks": 5,
        "git_blob_sha": "f34ad2e552caa22993aea9443f790fdc791b702c",
    },
    "demo_apartment_photo_05.jpeg": {
        "size": 5_115_499,
        "chunks": 5,
        "git_blob_sha": "7cd846ccf69f396becca41fac6dd051636f2f7c3",
    },
    "demo_apartment_photo_07.jpeg": {
        "size": 4_585_732,
        "chunks": 5,
        "git_blob_sha": "fd4cbc3bd6121b02749682e5fe5fca6d50da6716",
    },
    "demo_apartment_photo_09.jpeg": {
        "size": 8_362_101,
        "chunks": 8,
        "git_blob_sha": "0fd1749cbafce4ba9303c9fce1872193f9810ce1",
    },
    "demo_apartment_photo_10.jpeg": {
        "size": 3_342_158,
        "chunks": 4,
        "git_blob_sha": "997cd573314df7398925a47e4074a18b280719cd",
    },
    "demo_apartment_photo_11.jpeg": {
        "size": 3_957_990,
        "chunks": 4,
        "git_blob_sha": "001327f804428103bd75b101f9e6bddcce4f399d",
    },
}


def git_blob_sha(data: bytes) -> str:
    header = b"blob " + str(len(data)).encode("ascii") + b"\\0"
    return hashlib.sha1(header + data).hexdigest()


def main() -> None:
    if not CHUNK_DIR.is_dir():
        raise SystemExit(f"Missing photo chunk directory: {CHUNK_DIR}")

    TARGET_DIR.mkdir(parents=True, exist_ok=True)

    for filename, expected in EXPECTED.items():
        parts = sorted(CHUNK_DIR.glob(f"{filename}.part*"))
        if len(parts) != expected["chunks"]:
            raise SystemExit(
                f"{filename}: expected {expected['chunks']} chunks, found {len(parts)}"
            )

        data = b"".join(part.read_bytes() for part in parts)
        if len(data) != expected["size"]:
            raise SystemExit(
                f"{filename}: expected {expected['size']} bytes, found {len(data)}"
            )
        if not data.startswith(b"\\xff\\xd8\\xff"):
            raise SystemExit(f"{filename}: reconstructed data is not a JPEG")
        actual_sha = git_blob_sha(data)
        if actual_sha != expected["git_blob_sha"]:
            raise SystemExit(
                f"{filename}: source checksum mismatch ({actual_sha})"
            )

        destination = TARGET_DIR / filename
        destination.write_bytes(data)
        print(f"Restored {filename} ({len(data):,} bytes; original Git blob verified)")

    print(f"Restored {len(EXPECTED)} original apartment photos.")


if __name__ == "__main__":
    main()
