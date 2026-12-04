#!/usr/bin/env python3
"""Copy an upstream source tree with the Mosix rebrand applied.

    python3 rebrand.py SRC DST

Text files get the content substitutions below; every path gets
``map_path``. Binary files are copied as they are. The same transform is
applied to the old and the new upstream release, so a three-way merge only
sees real upstream changes.
"""
import os
import re
import shutil
import sys

# Ordered: the specific forms first.
SUBSTITUTIONS = [
    (r"com\.zarz\.mornye", "com.zuancrisp.mosix"),
    (r"com/zarz/mornye", "com/zuancrisp/mosix"),
    (r"com_zarz_mornye", "com_zuancrisp_mosix"),
    (r"mornyeapp/Mornye-Desktop", "ZuanCrisp/Mosix-Music-Player-Desktop"),
    (r"mornyeapp/Mornye-Extension", "ZuanCrisp/Mosix-Extension"),
    (r"mornyeapp/Mornye", "ZuanCrisp/Mosix-Music-Player"),
    (r"mornyeapp", "ZuanCrisp"),
    (r"MORNYE", "MOSIX"),
    (r"Mornye", "Mosix"),
    (r"mornye", "mosix"),
]
_COMPILED = [(re.compile(a), b) for a, b in SUBSTITUTIONS]


def map_path(path):
    """The Mosix name of an upstream path (always with forward slashes)."""
    p = path.replace(os.sep, "/")
    p = p.replace("com/zarz/mornye", "com/zuancrisp/mosix")
    p = re.sub(r"com/zarz(?=/|$)", "com/zuancrisp", p)
    p = p.replace("mornye", "mosix").replace("Mornye", "Mosix").replace("MORNYE", "MOSIX")
    p = p.replace("com.zarz.", "com.zuancrisp.").replace("com_zarz_", "com_zuancrisp_")
    return p


def is_text(data):
    if b"\0" in data[:8192]:
        return False
    try:
        data.decode("utf-8")
        return True
    except UnicodeDecodeError:
        return False


def transform_text(text):
    for rx, rep in _COMPILED:
        text = rx.sub(rep, text)
    return text


def rebrand_tree(src, dst):
    for d, dirs, files in os.walk(src):
        if ".git" in dirs:
            dirs.remove(".git")
        for name in files:
            sp = os.path.join(d, name)
            rel = os.path.relpath(sp, src)
            dp = os.path.join(dst, map_path(rel))
            os.makedirs(os.path.dirname(dp), exist_ok=True)
            if os.path.islink(sp):
                os.symlink(os.readlink(sp), dp)
                continue
            with open(sp, "rb") as fh:
                data = fh.read()
            if is_text(data):
                data = transform_text(data.decode("utf-8")).encode("utf-8")
            with open(dp, "wb") as fh:
                fh.write(data)
            shutil.copymode(sp, dp)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: rebrand.py SRC DST")
    rebrand_tree(sys.argv[1], sys.argv[2])
