#!/usr/bin/env python3
"""Build a private, reproducible installation ZIP from one committed revision."""
import argparse
import hashlib
import io
from pathlib import Path, PurePosixPath
import re
import subprocess
import tarfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
PREFIX = "addon/DuelsReimagined/"
FOLDER = "DuelsReimagined/"
NOTICES = {"LICENSE": "LICENSE.txt", "docs/ASSET_PROVENANCE.md": "ASSET_PROVENANCE.md"}
MEDIA = {".png", ".blp", ".tga", ".mp3", ".ogg", ".wav", ".ttf", ".otf"}


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def collect(ref):
    sha = git("rev-parse", "--verify", "--end-of-options", ref + "^{commit}").decode().strip()
    if not re.fullmatch(r"[0-9a-f]{40,64}", sha):
        raise ValueError("Invalid commit identifier")
    tracked = {}
    listing = git("ls-tree", "-r", "-z", sha, "--", PREFIX, *NOTICES)
    for row in listing.split(b"\0"):
        if not row:
            continue
        meta, raw = row.split(b"\t", 1)
        mode, kind, _ = meta.split()
        name = raw.decode("utf-8")
        if kind != b"blob" or mode not in (b"100644", b"100755"):
            raise ValueError("Non-regular tracked file: " + name)
        if name in NOTICES:
            dest = NOTICES[name]
        elif name.startswith(PREFIX):
            dest = name[len(PREFIX):]
            p = PurePosixPath(dest)
            if (not dest or "\\" in dest or any(
                    part in {"", ".", ".."} or part.startswith(".") or
                    part.lower() in {"test", "tests", "fixtures", "tools", "__pycache__"}
                    for part in dest.split("/"))):
                raise ValueError("Unexpected addon path: " + name)
            if re.search(r"selftests?|^test_|^check_|fixture", p.stem.lower()):
                raise ValueError("Development artifact: " + name)
            if not (dest in {"DuelsReimagined.toc", "Bindings.xml"} or
                    (p.parts[0] in {"Core", "UI", "Community"} and p.suffix.lower() == ".lua") or
                    (len(p.parts) == 2 and p.parts[0] == "Locales" and
                     re.fullmatch(r"(?:ltLT|deDE|frFR|ruRU|esES|esMX|itIT|ptBR|koKR|zhCN|zhTW)\.lua", p.name)) or
                    (p.parts[0] == "Media" and p.suffix.lower() in MEDIA)):
                raise ValueError("Unexpected addon file: " + name)
        else:
            raise ValueError("Unexpected tracked path: " + name)
        tracked[name] = FOLDER + dest
    if not set(NOTICES).issubset(tracked) or PREFIX + "DuelsReimagined.toc" not in tracked:
        raise ValueError("TOC or required attribution missing")
    if PREFIX + "Bindings.xml" not in tracked:
        raise ValueError("Native keybinding declaration missing")
    if len(set(v.casefold() for v in tracked.values())) != len(tracked):
        raise ValueError("Duplicate or case-conflicting archive paths")
    data = {}
    with tarfile.open(fileobj=io.BytesIO(git("-c", "core.autocrlf=false", "archive", "--format=tar", sha, "--", PREFIX, *NOTICES))) as src:
        for member in src:
            if member.isdir():
                continue
            if not member.isfile() or member.name not in tracked or member.name in data:
                raise ValueError("Unexpected archive member: " + member.name)
            data[member.name] = src.extractfile(member).read()
    if set(data) != set(tracked):
        raise ValueError("Archive omitted tracked files")
    files = {tracked[k]: v for k, v in data.items()}
    for name, content in files.items():
        validate_payload(name, content)
    toc = files[FOLDER + "DuelsReimagined.toc"].decode("utf-8-sig")
    listed = [line.strip().split(" [", 1)[0].replace("\\", "/")
              for line in toc.splitlines()
              if ".lua" in line and not line.lstrip().startswith("#")]
    actual = {name[len(FOLDER):] for name in files if name.endswith(".lua")}
    if len(listed) != len(set(listed)) or set(listed) != actual:
        raise ValueError("TOC and packaged Lua inventory differ")
    return sha, files


def validate_payload(name, content):
    # git archive returns committed bytes, not hydrated LFS objects. A
    # syntactically valid ZIP must not disguise a missing runtime asset.
    if not content:
        raise ValueError("Empty package member: " + name)
    if content.startswith(b"version https://git-lfs.github.com/spec/v1\n"):
        raise ValueError("Unhydrated Git LFS pointer: " + name)


def build(ref, output):
    sha, files = collect(ref)
    output = Path(output)
    if output.suffix.lower() != ".zip":
        raise ValueError("Output must be a ZIP")
    if output.exists():
        raise FileExistsError("Refusing to overwrite " + str(output))
    # Fixed timestamps and sorted names make identical inputs reproducible.
    with output.open("xb") as handle:
        try:
            with zipfile.ZipFile(handle, "w", compression=zipfile.ZIP_DEFLATED,
                                 compresslevel=9) as archive:
                for name, content in sorted(files.items()):
                    info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
                    info.create_system = 3
                    info.external_attr = 0o100644 << 16
                    archive.writestr(info, content, compress_type=zipfile.ZIP_DEFLATED,
                                     compresslevel=9)
            with zipfile.ZipFile(output) as archive:
                if set(archive.namelist()) != set(files) or archive.testzip() is not None:
                    raise ValueError("ZIP verification failed")
                for name, content in files.items():
                    if archive.read(name) != content:
                        raise ValueError("ZIP content mismatch: " + name)
        except BaseException:
            handle.close()
            output.unlink()
            raise
    return sha, hashlib.sha256(output.read_bytes()).hexdigest(), len(files)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", required=True, help="Committed revision to package")
    parser.add_argument("--output", required=True, type=Path, help="New private ZIP path")
    args = parser.parse_args()
    sha, digest, count = build(args.ref, args.output)
    print(f"PRIVATE INSTALLATION BUILD: {sha}\nFiles: {count}\nSHA256: {digest}")
    print("Not a public release; live verification and release approval still required.")


if __name__ == "__main__":
    main()
