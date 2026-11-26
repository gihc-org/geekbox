#!/usr/bin/env python3
"""Patch Firefox glxtest til GeekBox' 16-bit X-fbdev.

Firefox 128's glxtest kræver som standard DefaultDepth 24 og kasserer et
ellers gyldigt EGL-resultat, når X kører 16-bit. Vi ændrer den entydige
instruktionsordet ``e3510018`` (bytes ``18 00 51 e3``) til det verificerede
ord ``10510018`` (bytes ``18 00 51 10``). Den sidste form matcher den kendte
fungerende boks' glxtest-binær og får EGL-proben til at bruge 16-bit skærmen.
"""

from __future__ import annotations

import argparse
import shutil
import sys
from pathlib import Path

UNPATCHED = bytes.fromhex("18 00 51 e3")
PATCHED = bytes.fromhex("18 00 51 10")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("glxtest", type=Path)
    parser.add_argument("--backup", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()

    data = args.glxtest.read_bytes()
    unpatched_offsets = [
        offset for offset in range(len(data))
        if data.startswith(UNPATCHED, offset)
    ]
    patched_offsets = [
        offset for offset in range(len(data))
        if data.startswith(PATCHED, offset)
    ]

    if len(unpatched_offsets) == 1:
        offset = unpatched_offsets[0]
        if args.check:
            print(f"FEJL: {args.glxtest} er ikke patchet "
                  f"(instruktion @ {offset:#x})", file=sys.stderr)
            return 1
        if args.backup and not args.backup.exists():
            args.backup.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(args.glxtest, args.backup)
        with args.glxtest.open("r+b") as stream:
            stream.seek(offset + 3)
            stream.write(b"\x10")
            stream.flush()
        print(f"glxtest patchet: offset {offset + 3:#x}, "
              f"18 00 51 e3 -> 18 00 51 10")
        return 0

    if unpatched_offsets:
        print(f"FEJL: {len(unpatched_offsets)} mulige glxtest-instruktioner "
              f"@ {[hex(x) for x in unpatched_offsets]}", file=sys.stderr)
        return 1
    if len(patched_offsets) == 1:
        print(f"glxtest er allerede patchet @ {patched_offsets[0]:#x}")
        return 0

    print("FEJL: kunne ikke finde den forventede glxtest-instruktion",
          file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
