"""Generate and validate the advertised full packaged-source identity."""
import hashlib
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"
IDENTITY = ROOT / "Core/BuildIdentity.lua"

def blob(data):
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()

def fingerprint(root=ROOT):
    files = sorted((p.relative_to(root).as_posix(), p) for p in root.rglob("*")
                   if p.is_file() and p.relative_to(root).as_posix() != "Core/BuildIdentity.lua")
    rows = "".join(f"{rel} {blob(p.read_bytes())}\n" for rel, p in files)
    return blob(rows.encode("utf-8"))

def render(value):
    return ('-- Generated offline from all packaged file blob identities, excluding this file.\n'
            '-- Advertised source identity, not runtime attestation.\n'
            'local _,ns=...\n'
            f'ns.BuildIdentity={{schema=1,sourceFingerprint="{value}"}}\n')

class BuildIdentityTests(unittest.TestCase):
    def test_build_identity_matches_package(self):
        self.assertEqual(render(fingerprint()), IDENTITY.read_text(encoding="utf-8"),
                         "Regenerate advertised build identity after approved package changes")

if __name__ == "__main__":
    if sys.argv[1:] == ["--write"]:
        IDENTITY.write_text(render(fingerprint()), encoding="utf-8")
    else:
        unittest.main()
