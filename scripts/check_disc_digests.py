#!/usr/bin/env python3
"""Check FF8 disc dumps against the digest lists in a game.toml.

Usage:
    python check_disc_digests.py <game.toml> <dir-or-file> [...]

Hashes every .bin/.cue/.chd it finds and reports, per disc, whether the MD5,
SHA-1, CRC32 and size appear in the toml's known_* lists. Read-only: it never
writes to the images.
"""

import hashlib
import re
import sys
import zlib
from pathlib import Path

DISC_RE = re.compile(r"disc\s*([1-4])", re.IGNORECASE)


def load_known(toml_path):
    text = Path(toml_path).read_text(encoding="utf-8", errors="replace")
    return {
        "md5": set(re.findall(r'"([0-9a-f]{32})"', text)),
        "sha1": set(re.findall(r'"([0-9a-f]{40})"', text)),
        "crc32": set(re.findall(r'"([0-9a-f]{8})"', text)),
        "sizes": {int(s) for s in re.findall(r"\b(\d{8,})\b", text)},
    }


def hash_file(path):
    md5 = hashlib.md5()
    sha1 = hashlib.sha1()
    crc = 0
    size = 0
    with open(path, "rb") as fh:
        while True:
            chunk = fh.read(1 << 20)
            if not chunk:
                break
            size += len(chunk)
            md5.update(chunk)
            sha1.update(chunk)
            crc = zlib.crc32(chunk, crc)
    return {
        "size": size,
        "md5": md5.hexdigest(),
        "sha1": sha1.hexdigest(),
        "crc32": "%08x" % (crc & 0xFFFFFFFF),
    }


def disc_number(path):
    m = DISC_RE.search(path.name)
    return m.group(1) if m else "?"


def main(argv):
    if len(argv) < 3:
        print(__doc__)
        return 2
    known = load_known(argv[1])
    print("known_md5   : %d" % len(known["md5"]))
    print("known_sha1  : %d" % len(known["sha1"]))
    print("known_crc32 : %d" % len(known["crc32"]))
    print("known_sizes : %d" % len(known["sizes"]))
    print()

    targets = []
    for arg in argv[2:]:
        p = Path(arg)
        if p.is_dir():
            targets.extend(sorted(p.glob("*.bin")))
            targets.extend(sorted(p.glob("*.cue")))
            targets.extend(sorted(p.glob("*.chd")))
        elif p.is_file():
            targets.append(p)
    if not targets:
        print("no .bin/.cue/.chd found in the given paths")
        return 1

    any_match = False
    for path in targets:
        info = hash_file(path)
        hits = []
        if info["md5"] in known["md5"]:
            hits.append("md5")
        if info["sha1"] in known["sha1"]:
            hits.append("sha1")
        if info["crc32"] in known["crc32"]:
            hits.append("crc32")
        size_ok = info["size"] in known["sizes"]
        if hits:
            any_match = True
        print("%s" % path.name)
        print("  disc   : %s" % disc_number(path))
        print("  size   : %d  %s" % (info["size"], "in known_sizes" if size_ok else "NOT in known_sizes"))
        print("  md5    : %s  %s" % (info["md5"], "MATCH" if "md5" in hits else "-"))
        print("  sha1   : %s  %s" % (info["sha1"], "MATCH" if "sha1" in hits else "-"))
        print("  crc32  : %s  %s" % (info["crc32"], "MATCH" if "crc32" in hits else "-"))
        print("  verdict: %s" % ("ACCEPTED by this toml" if hits else "not listed in this toml"))
        print()

    print("RESULT: %s" % ("at least one image matches" if any_match else "no image matches this toml"))
    return 0 if any_match else 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
