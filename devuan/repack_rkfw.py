#!/usr/bin/env python3
"""repack_rkfw.py — strømmende repakning af et Rockchip RKFW-update-image.

Et RKFW-image består af:
  * en 0x66-byte RKFW-header,
  * boot/loader-området indtil update_offset,
  * et RKAF-område med header, entry-tabel og filindhold,
  * 4-byte crc32_rk sidst i RKAF-området,
  * 32 ASCII-hex-tegn med MD5 af hele filen før traileren.

Alle data-entry'er er 0x800-byte-alignede. Entryen har filoffset (+0x60),
2 KiB-blokantal (+0x68) og størrelse (+0x6c). Når en fil vokser, flyttes alle
efterfølgende entry-offsets, og RKFW/RKAF-størrelserne opdateres.

Brug:
  devuan/repack_rkfw.py <original update.img> <ny update.img> \
    [--replace <entry-path>=<fil> ...] [--preserve-size <entry-path> ...]

Eksempel:
  repack_rkfw.py update.img update_devuan.img \
    --replace Image/rootfs.img=rootfs_devuan.img \
    --replace parameter=parameter_emmc.bin --preserve-size parameter \
    --replace Image/ramfs.img=ramfs-wifi-retry-edidfix.img \
    --replace Image/resource.img=resource_patched.img
"""
import argparse
import hashlib
import os
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

RKFW_HDR = 0x66
RKAF_HDR = 0x8C
RKAF_ENTRY = 0x70
RKAF_ALIGN = 0x800
CRC_SIZE = 4
MD5_TRAILER = 32
CHUNK = 8 * 1024 * 1024


def u32(buf, off):
    return struct.unpack_from("<I", buf, off)[0]


def p32(value):
    return struct.pack("<I", value)


def align_up(value, alignment):
    return (value + alignment - 1) // alignment * alignment


def entry_path(entry):
    return bytes(entry[0x20:0x40]).split(b"\0", 1)[0].decode("latin1")


def parse_entries(raw_entries):
    entries = []
    seen = set()
    for index, raw in enumerate(raw_entries):
        path = entry_path(raw)
        if path in seen:
            raise SystemExit("FEJL: dubleret entry-path %r" % path)
        seen.add(path)
        entries.append({
            "index": index,
            "raw": raw,
            "path": path,
            "orig_off": u32(raw, 0x60),
            "orig_size": u32(raw, 0x6c),
            "part_sectors": u32(raw, 0x5c),
        })
    return entries


def check_zero_gaps(original, update_offset, data_entries, rkaf_file_size):
    with original.open("rb") as f:
        prev_end = None
        for entry in data_entries:
            off = entry["orig_off"]
            size = entry["orig_size"]
            if prev_end is not None and off > prev_end:
                f.seek(update_offset + prev_end)
                gap = f.read(off - prev_end)
                if any(gap):
                    raise SystemExit(
                        "FEJL: ikke-nul data i alignment-gap før %s "
                        "(%d..%d)" % (entry["path"], prev_end, off)
                    )
            prev_end = off + size
        if prev_end is not None:
            f.seek(update_offset + prev_end)
            tail = f.read(rkaf_file_size - prev_end)
            if any(tail):
                raise SystemExit(
                    "FEJL: ikke-nul data i padding efter sidste entry"
                )


def parse_layout(original):
    file_size = original.stat().st_size
    with original.open("rb") as f:
        rkfw = bytearray(f.read(RKFW_HDR))
        if rkfw[:4] != b"RKFW":
            raise SystemExit("FEJL: %s er ikke et RKFW-image" % original)
        boot_off = u32(rkfw, 0x19)
        boot_size = u32(rkfw, 0x1D)
        update_off = u32(rkfw, 0x21)
        update_size = u32(rkfw, 0x25)
        if boot_off + boot_size != update_off:
            raise SystemExit("FEJL: uventet boot-/update-offset i RKFW-header")
        if update_off + update_size + MD5_TRAILER != file_size:
            raise SystemExit("FEJL: RKFW-størrelser matcher ikke filstørrelsen")

        f.seek(update_off)
        rkaf = bytearray(f.read(RKAF_HDR))
        if rkaf[:4] != b"RKAF":
            raise SystemExit("FEJL: RKAF-header mangler ved update_offset")
        rkaf_file_size = u32(rkaf, 4)
        if rkaf_file_size + CRC_SIZE != update_size:
            raise SystemExit("FEJL: RKAF-størrelse matcher ikke RKFW update_size")
        count = u32(rkaf, 0x88)
        raw_entries = [bytearray(f.read(RKAF_ENTRY)) for _ in range(count)]
        entries = parse_entries(raw_entries)

    data_entries = sorted(
        [e for e in entries if e["orig_size"] > 0],
        key=lambda e: e["orig_off"],
    )
    if not data_entries:
        raise SystemExit("FEJL: RKFW-imaget indeholder ingen data-entry'er")
    table_end = RKAF_HDR + count * RKAF_ENTRY
    data_start = data_entries[0]["orig_off"]
    if data_start < table_end:
        raise SystemExit("FEJL: første dataoffet overlapper entry-tabellen")
    prev_end = 0
    for entry in data_entries:
        if entry["orig_off"] < prev_end:
            raise SystemExit(
                "FEJL: overlappende entries ved %s" % entry["path"]
            )
        if entry["orig_off"] + entry["orig_size"] > rkaf_file_size:
            raise SystemExit(
                "FEJL: entry %s ligger uden for RKAF-området" % entry["path"]
            )
        prev_end = entry["orig_off"] + entry["orig_size"]
    check_zero_gaps(original, update_off, data_entries, rkaf_file_size)

    with original.open("rb") as f:
        f.seek(update_off + table_end)
        metadata_pad = f.read(data_start - table_end)
    if len(metadata_pad) != data_start - table_end:
        raise SystemExit("FEJL: uventet EOF i RKAF-metadataområdet")

    return {
        "file_size": file_size,
        "rkfw": rkfw,
        "update_off": update_off,
        "rkaf": rkaf,
        "rkaf_file_size": rkaf_file_size,
        "count": count,
        "entries": entries,
        "data_entries": data_entries,
        "table_end": table_end,
        "data_start": data_start,
        "metadata_pad": metadata_pad,
    }


def crc32_rk_file(path, start, length):
    helper_src = Path(__file__).with_name("crc32_rk_host.c")
    cc = os.environ.get("CC", "cc")
    if not shutil.which(cc):
        raise SystemExit(
            "FEJL: '%s' mangler; kræves for at beregne Rockchips crc32_rk" % cc
        )
    with tempfile.TemporaryDirectory(prefix="geekbox-crc32-") as td:
        exe = Path(td) / "crc32_rk_host"
        subprocess.run(
            [cc, "-O2", "-D_FILE_OFFSET_BITS=64", "-o", str(exe),
             str(helper_src)],
            check=True,
        )
        out = subprocess.check_output(
            [str(exe), str(path), str(start), str(length)],
            text=True,
        )
    try:
        return int(out.strip(), 16)
    except ValueError:
        raise SystemExit("FEJL: ugyldigt CRC-svar fra hjælper: %r" % out)


def copy_range_src(dst_write, src, offset, length):
    with src.open("rb") as f:
        f.seek(offset)
        left = length
        while left:
            chunk = f.read(min(CHUNK, left))
            if not chunk:
                raise SystemExit("FEJL: uventet EOF i %s" % src)
            dst_write(chunk)
            left -= len(chunk)


def main():
    ap = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    ap.add_argument("original", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument(
        "--replace",
        action="append",
        default=[],
        metavar="PATH=FILE",
        help="erstat en entry (fx Image/ramfs.img=ny.img)",
    )
    ap.add_argument(
        "--preserve-size",
        action="append",
        default=[],
        metavar="PATH",
        help="bevar entryens størrelse og nul-pad en mindre erstatningsfil",
    )
    args = ap.parse_args()

    original = args.original.resolve()
    output = args.output.resolve()
    if original == output:
        raise SystemExit("FEJL: original og output må ikke være samme fil")

    layout = parse_layout(original)
    entries = layout["entries"]
    by_path = {e["path"]: e for e in entries}

    replacements = {}
    for spec in args.replace:
        if "=" not in spec:
            raise SystemExit("FEJL: --replace skal være PATH=FILE (fik %r)" % spec)
        path, filename = spec.split("=", 1)
        if path in replacements:
            raise SystemExit("FEJL: %s er erstattet mere end én gang" % path)
        if path not in by_path:
            raise SystemExit("FEJL: ukendt entry i --replace: %s" % path)
        src = Path(filename).resolve()
        if not src.is_file():
            raise SystemExit("FEJL: erstatningsfil mangler: %s" % src)
        if by_path[path]["orig_size"] == 0:
            raise SystemExit("FEJL: kan ikke erstatte tom entry %s" % path)
        replacements[path] = src

    preserve_size = set(args.preserve_size)
    missing = preserve_size - set(replacements)
    if missing:
        raise SystemExit(
            "FEJL: --preserve-size uden --replace: %s" % ", ".join(sorted(missing))
        )

    for entry in entries:
        path = entry["path"]
        if path in replacements:
            repl_size = replacements[path].stat().st_size
            if path in preserve_size:
                if repl_size > entry["orig_size"]:
                    raise SystemExit(
                        "FEJL: %s er %d byte, men den bevarede entry er kun %d"
                        % (path, repl_size, entry["orig_size"])
                    )
                new_size = entry["orig_size"]
            else:
                if repl_size == 0:
                    raise SystemExit("FEJL: tom erstatningsfil: %s" %
                                     replacements[path])
                new_size = repl_size
        else:
            new_size = entry["orig_size"]

        entry["new_size"] = new_size
        if path in {
            "Image/trust.img", "Image/uboot.img",
            "Image/resource.img", "Image/ramfs.img",
        }:
            sectors = entry["part_sectors"]
            if sectors != 0xFFFFFFFF and new_size > sectors * 512:
                raise SystemExit(
                    "FEJL: %s er %d byte og passer ikke i partitionen (%d byte)"
                    % (path, new_size, sectors * 512)
                )

    cursor = layout["data_start"]
    for entry in layout["data_entries"]:
        cursor = align_up(cursor, RKAF_ALIGN)
        entry["new_off"] = cursor
        entry["new_blocks"] = (entry["new_size"] + 2047) // 2048
        raw = entry["raw"]
        raw[0x60:0x64] = p32(cursor)
        raw[0x68:0x6C] = p32(entry["new_blocks"])
        raw[0x6C:0x70] = p32(entry["new_size"])
        cursor += entry["new_size"]

    rkaf_file_size = align_up(cursor, RKAF_ALIGN)
    rkaf_size = rkaf_file_size + CRC_SIZE
    rkaf_hdr = bytearray(layout["rkaf"])
    rkaf_hdr[4:8] = p32(rkaf_file_size)
    rkfw_hdr = bytearray(layout["rkfw"])
    rkfw_hdr[0x25:0x29] = p32(rkaf_size)

    prefix = (
        bytes(rkaf_hdr)
        + b"".join(bytes(e["raw"]) for e in entries)
        + layout["metadata_pad"]
    )
    if len(prefix) != layout["data_start"]:
        raise SystemExit("FEJL: intern fejl i RKAF-prefixlængde")

    output.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(
        prefix=output.name + ".", dir=str(output.parent)
    )
    tmp = Path(tmp_name)
    md5 = hashlib.md5()

    try:
        with os.fdopen(fd, "wb") as out:
            def write(data):
                out.write(data)
                md5.update(data)

            write(bytes(rkfw_hdr))
            copy_range_src(
                write, original, RKFW_HDR,
                layout["update_off"] - RKFW_HDR,
            )
            write(prefix)

            out.seek(layout["update_off"] + layout["data_start"])
            rel = layout["data_start"]
            for entry in layout["data_entries"]:
                pad = entry["new_off"] - rel
                if pad:
                    write(b"\0" * pad)
                    rel += pad
                if entry["path"] in replacements:
                    src = replacements[entry["path"]]
                    with src.open("rb") as rf:
                        src_size = src.stat().st_size
                        written = 0
                        left = min(src_size, entry["new_size"])
                        while left:
                            chunk = rf.read(min(CHUNK, left))
                            if not chunk:
                                raise SystemExit("FEJL: uventet EOF i %s" % src)
                            write(chunk)
                            left -= len(chunk)
                            written += len(chunk)
                    if written < entry["new_size"]:
                        write(b"\0" * (entry["new_size"] - written))
                else:
                    copy_range_src(
                        write, original,
                        layout["update_off"] + entry["orig_off"],
                        entry["orig_size"],
                    )
                rel += entry["new_size"]

            tail_pad = rkaf_file_size - rel
            if tail_pad < 0:
                raise SystemExit("FEJL: intern fejl i RKAF-layout")
            if tail_pad:
                write(b"\0" * tail_pad)
            out.flush()

        # RKAF's 4-byte CRC32-RK dækker alt før CRC'en.
        crc = crc32_rk_file(tmp, layout["update_off"], rkaf_file_size)
        with tmp.open("r+b") as out:
            out.seek(layout["update_off"] + rkaf_file_size)
            crc_bytes = p32(crc)
            out.write(crc_bytes)
        md5.update(crc_bytes)
        with tmp.open("ab") as out:
            out.write(md5.hexdigest().encode("ascii"))

        final_size = layout["update_off"] + rkaf_size + MD5_TRAILER
        if tmp.stat().st_size != final_size:
            raise SystemExit("FEJL: outputstørrelse er forkert")
        os.chmod(tmp, 0o644)
        os.replace(tmp, output)
        tmp = None
    finally:
        if tmp is not None and tmp.exists():
            tmp.unlink()

    print(
        "RKFW repakket: %s -> %s (%d byte)"
        % (original, output, output.stat().st_size)
    )
    print(
        "  update_offset=%#x RKAF=%#x RKFW-update=%#x"
        % (layout["update_off"], rkaf_size, rkaf_size)
    )
    for entry in layout["data_entries"]:
        if entry["path"] in replacements:
            print(
                "  %s: %d -> %d byte, offset %#x, %d 2KiB-blokke"
                % (
                    entry["path"], entry["orig_size"], entry["new_size"],
                    entry["new_off"], entry["new_blocks"],
                )
            )
    print("  RKAF crc32_rk=%08x  MD5=%s" % (crc, md5.hexdigest()))


if __name__ == "__main__":
    main()
