#!/usr/bin/env python3
"""Read-only portable verification of exact V34-to-V35 union.
No original art bundled. Standard Python 3 only.
Usage: python verify-v35-integrated.py BASE_PACKAGE CANDIDATE_PACKAGE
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
    for y in range(h):
        start = y * row
        require(ap[start:start + 4] == bp[start:start + 4], "Left border changed")
        require(ap[start + row - 4:start + row] == bp[start + row - 4:start + row], "Right border changed")


def verify(base, candidate, manifest_path):
    m = json.loads(manifest_path.read_text(encoding="utf-8"))
    fd = {r["path"]: r for r in m["file_delta"]}
    ed = {r["path"]: r for r in m["entry_delta"]}
    require(len(fd) == 113 and len(ed) == 1068, "Unexpected manifest count")
    old, new = list_files(base), list_files(candidate)
    require(len(old) == 327 and len(new) == 431 and old.keys() <= new.keys(), "Package file list differs")
    changed = {n for n in new if old.get(n) != new[n]}
    require(changed == set(fd), "Package delta mismatch")
    for n, r in fd.items():
        require(old.get(n) == r["beforeSHA"] and new[n] == r["afterSHA"], f"Package hash mismatch: {n}")
        if n != ARCHIVE.as_posix():
            require(n.startswith(tuple("localizations/" + k + "/" for k in ("de","es","it","pl","ru","ua","tr","ch"))), f"Unexpected nonlocale change: {n}")
    require(old[ARCHIVE.as_posix()] == m["base_archive_sha256"] and new[ARCHIVE.as_posix()] == m["candidate_archive_sha256"], "Unexpected archive SHA")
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
            is_changed = name in ed
            require(normalized_central(ac[name], is_changed) == normalized_central(bc[name], is_changed), f"Central metadata changed: {name}")
            ra = raw_record(ar, am[name], aends[am[name].header_offset])
            rb = raw_record(br, bm[name], bends[bm[name].header_offset])
            if not is_changed:
                require(ra == rb, f"Unchanged local record differs: {name}")
                require(hashlib.sha256(az.read(name)).digest() == hashlib.sha256(bz.read(name)).digest(), f"Decoded entry differs: {name}")
            else:
                require(fixed_local_header(ra) == fixed_local_header(rb), f"Local fixed metadata changed: {name}")
                a, b = az.read(name), bz.read(name)
                require(a != b and hashlib.sha256(a).hexdigest() == ed[name]["beforeSHA"] and hashlib.sha256(b).hexdigest() == ed[name]["afterSHA"], f"Changed entry hash mismatch: {name}")
                verify_tga(a, b, tuple(ed[name]["dimensions"]))
                require(name.startswith(("interface/scene/portrait_squad/", "interface/scene/unit_icon/", "interface/scene/unit_icon_small/")), "Unexpected changed UI path")
                changed_names.add(name)
    require(changed_names == set(ed), "Unexpected replacement set")
    print("PASS: 431 files, 318 unchanged from V34, 9 replaced, 104 added, no removal.")
    print("PASS: 49,988 entries, 48,920 unchanged, 1,068 TGA replacements. Fixed metadata, alpha, borders, CRC and SHA verified.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base",type=Path)
    parser.add_argument("candidate",type=Path)
    parser.add_argument("--manifest",type=Path,default=Path(__file__).with_name("V35-delta-hashes.json"))
    args=parser.parse_args()
    verify(args.base,args.candidate,args.manifest)
