#!/usr/bin/env python3
"""Read-only portable verification of exact V35-to-V38 French and category correction.
No original art bundled. Standard Python 3 only.
Usage: python verify-v38.py BASE_PACKAGE CANDIDATE_PACKAGE
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import struct
import zipfile

ARCHIVE = Path('resource/interface.pak')

def require(condition, message):
    if not condition:
        raise ValueError(message)

def sha_file(path):
    hash_ = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            hash_.update(chunk)
    return hash_.hexdigest()

def list_files(root):
    require(root.is_dir(), "Package directory not found")
    result = {}
    for p in root.rglob("*"):
        require(not p.is_symlink(), "Unexpected symlink in package")
        if p.is_file():
            key = p.relative_to(root).as_posix()
            require(key not in result, "Duplicate file path")
            result[key] = sha_file(p)
    return result

def central_records(path):
    """Standard ZIP only; compare entire central records, normalizing local offsets."""
    with path.open("rb") as f:
        f.seek(0, 2)
        size = f.tell()
        offset = max(0, size - 65557)
        f.seek(offset)
        tail = f.read()
        end = tail.rfind(b"PK\x05\x06")
        require(end >= 0 and end + 22 <= len(tail), "EOCD missing")
        disc, cd_disc, disk_num, count, cd_size, cd_offset, comment_len = struct.unpack_from("<4H2IH", tail, end + 4)
        require(disc == cd_disc == 0 and disk_num == count and count != 65535, "Unsupported spanning or ZIP64")
        require(end + 22 + comment_len == len(tail) and cd_offset + cd_size == offset + end, "Invalid archive extent")
        f.seek(cd_offset)
        data = f.read(cd_size)
        records, pos = {}, 0
        for _ in range(count):
            require(data[pos:pos + 4] == b"PK\x01\x02", "Invalid central header")
            name_len, extra_len, comment_len = struct.unpack_from("<HHH", data, pos + 28)
            end_pos = pos + 46 + name_len + extra_len + comment_len
            rec = bytearray(data[pos:end_pos])
            name = bytes(rec[46:46 + name_len]).decode("utf-8")
            require(name not in records, "Duplicate central entry")
            records[name] = bytes(rec)
            pos = end_pos
        require(pos == len(data), "Unparsed central bytes")
        return records, cd_offset

def normalized_central(record, changed):
    x = bytearray(record)
    x[42:46] = b"\0" * 4
    if changed:
        x[16:28] = b"\0" * 12  # CRC, compressed size, uncompressed size
    return bytes(x)

def local_ends(infos, cd_offset):
    offsets = sorted(i.header_offset for i in infos)
    require(len(offsets) == len(set(offsets)), "Duplicate local header offsets")
    return dict(zip(offsets, offsets[1:] + [cd_offset]))

def raw_record(stream, info, end):
    stream.seek(info.header_offset)
    data = stream.read(end - info.header_offset)
    require(data[:4] == b"PK\x03\x04", "Invalid local record")
    return data

def fixed_local_header(data):
    n, e = struct.unpack_from("<HH", data, 26)
    header = bytearray(data[:30 + n + e])
    header[14:26] = b"\0" * 12
    return bytes(header)

def verify_tga(a, b, dims):
    w, h = dims
    require(len(a) == len(b) == 18 + w * h * 4 + 26, "TGA byte length differs")
    require(a[:18] == b[:18] and a[-26:] == b[-26:], "TGA header or footer changed")
    require(a[2] == 2 and a[16] == 32 and a[17] == 8 and struct.unpack_from("<HH", a, 12) == dims, "Unexpected TGA format")
    ap, bp = a[18:-26], b[18:-26]
    require(ap[3::4] == bp[3::4], "Alpha changed")
    row = w * 4
    require(ap[:row] == bp[:row] and ap[-row:] == bp[-row:], "Horizontal border changed")
    left = round(w * .235) + 2
    right, top, bottom = w - 3, 3, h - 3
    lx, ly = (w - 30, h - 16) if w == 144 else (w - 25, h - 13)
    for y in range(h):
        screen_y = h - 1 - y
        start = y * row
        if not top <= screen_y < bottom:
            require(ap[start:start+row] == bp[start:start+row], "Non-art row changed")
        else:
            require(ap[start:start+4*left] == bp[start:start+4*left], "Flag stripe changed")
            require(ap[start+4*right:start+row] == bp[start+4*right:start+row], "Outer right changed")
            if screen_y >= ly:
                require(ap[start+4*lx:start+4*right] == bp[start+4*lx:start+4*right], "Label changed")
        start = y * row
        require(ap[start:start + 4] == bp[start:start + 4], "Left border changed")
        require(ap[start + row - 4:start + row] == bp[start + row - 4:start + row], "Right border changed")


def verify(base, candidate):
    old, new = list_files(base), list_files(candidate)
    fr = "localizations/fr/interface/text/desc/desc_squad_ww1polish_v6.po"
    eco = "localizations/fr/interface/text/dlg_frontend.po"
    arc = ARCHIVE.as_posix()
    require(len(old) == len(new) == 431 and old.keys() == new.keys(), "File list differs")
    changed = {n for n in new if old[n] != new[n]}
    require(changed == {fr, arc} and eco not in new, "Unexpected package delta")
    require(old[fr] == "549d139bfec070903098661c1e7c449f7de69ded3eea812707e41eb48fb18701" and new[fr] == "aced341d90be721300832cadf911404eae707b1cf7abeacc56cc4cb12ebc8563", "French file hash mismatch")
    require(old[arc] == "5589c8cba697ee5049748d76918c5a1da71ea3520d3575b5c42841a9f13e2ae5" and new[arc] == "07f9683d7011debc090f8bc8ff088271d88ea2d8604bfec1a1d6b50512739770", "Archive hash mismatch")
    import re
    pattern = re.compile(r'^msgctxt "([^"\r\n]+)"(\r?\n)msgid "([^"\r\n]*)"(\r?\n)msgstr "([^"\r\n]*)"', re.M)
    aa, bb = (base / fr).read_bytes().decode("utf-8"), (candidate / fr).read_bytes().decode("utf-8")
    arows, brows = list(pattern.finditer(aa)), list(pattern.finditer(bb))
    require(len(arows) == len(brows) == 3186, "Unexpected FR context count")
    replacements = {}
    for a, b in zip(arows, brows):
        require(a.groups()[:4] == b.groups()[:4], "Context or source changed")
        if a.group(5) != b.group(5):
            require(a.group(1).startswith("desc/squad/") and a.group(1) not in replacements, "Unexpected target")
            require(re.findall(r"\d+", a.group(5)) == re.findall(r"\d+", b.group(5)), "Variant changed")
            replacements[a.group(1)] = a.group(0)
    require(len(replacements) == 202, "Expected 202 FR changes")
    require(pattern.sub(lambda m: replacements.get(m.group(1), m.group(0)), bb) == aa, "Non-target French bytes changed")
    ap, bp = base / ARCHIVE, candidate / ARCHIVE
    ac, ae = central_records(ap)
    bc, be = central_records(bp)
    require(len(ac) == len(bc) == 49988 and ac.keys() == bc.keys(), "ZIP entry names differ")
    changed_names = set()
    with zipfile.ZipFile(ap) as az, zipfile.ZipFile(bp) as bz, ap.open("rb") as ar, bp.open("rb") as br:
        ai, bi = az.infolist(), bz.infolist()
        am, bm = {i.filename:i for i in ai}, {i.filename:i for i in bi}
        aends, bends = local_ends(ai, ae), local_ends(bi, be)
        for name in ac:
            a, b = az.read(name), bz.read(name)
            is_changed = a != b
            require(normalized_central(ac[name], is_changed) == normalized_central(bc[name], is_changed), f"Central metadata changed: {name}")
            ra = raw_record(ar, am[name], aends[am[name].header_offset])
            rb = raw_record(br, bm[name], bends[bm[name].header_offset])
            if not is_changed:
                require(ra == rb, f"Unchanged local record differs: {name}")
            else:
                require(fixed_local_header(ra) == fixed_local_header(rb), f"Local fixed metadata changed: {name}")
                require(name.startswith(("interface/scene/portrait_squad/", "interface/scene/unit_icon/", "interface/scene/unit_icon_small/")) and name.endswith(".tga"), "Unexpected changed UI path")
                verify_tga(a, b, struct.unpack_from("<HH", a, 12))
                changed_names.add(name)
    require(len(changed_names) == 144, "Unexpected replacement count")
    print("PASS: 431 files, 429 unchanged from V35, two replaced; rejected partial economy catalogue absent.")
    print("PASS: 202 FR labels, 2,984 other legacy contexts byte-identical; 49,988 archive paths, 49,844 unchanged records and 144 TGA changes. Exact SHA, metadata, alpha and borders verified.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base",type=Path)
    parser.add_argument("candidate",type=Path)
    args=parser.parse_args()
    verify(args.base,args.candidate)