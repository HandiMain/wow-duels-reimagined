"""Offline package contract against the exact checked-out commit."""
import hashlib
import importlib.util
from pathlib import Path
import re
import tempfile
import unittest
import zipfile

spec = importlib.util.spec_from_file_location("package_private",
    Path(__file__).with_name("package_private.py"))
package = importlib.util.module_from_spec(spec)
spec.loader.exec_module(package)


class PrivatePackageTests(unittest.TestCase):
    def test_committed_install_archive_is_reproducible(self):
        with tempfile.TemporaryDirectory() as tmp:
            a = Path(tmp) / "first.zip"
            b = Path(tmp) / "second.zip"
            sha, digest, count = package.build("HEAD", a)
            self.assertEqual((sha, digest, count), package.build(sha, b))
            self.assertEqual(a.read_bytes(), b.read_bytes())
            with zipfile.ZipFile(a) as z:
                self.assertIsNone(z.testzip())
                names = z.namelist()
                self.assertEqual(len(names), count)
                self.assertTrue(all(n.startswith("DuelsReimagined/") for n in names))
                self.assertIn("DuelsReimagined/DuelsReimagined.toc", names)
                self.assertIn("DuelsReimagined/Bindings.xml", names)
                self.assertIn("DuelsReimagined/Locales/ltLT.lua", names)
                for locale in ("ltLT", "deDE", "frFR", "ruRU", "esES", "esMX", "itIT", "ptBR", "koKR", "zhCN", "zhTW"):
                    path = "DuelsReimagined/Locales/" + locale + ".lua"
                    self.assertIn(path, names)
                    self.assertEqual(z.read(path), package.git("show", sha + ":addon/" + path))
                self.assertEqual(z.read("DuelsReimagined/Bindings.xml"),
                                 package.git("show", sha + ":addon/DuelsReimagined/Bindings.xml"))
                self.assertIn("DuelsReimagined/LICENSE.txt", names)
                self.assertIn("DuelsReimagined/ASSET_PROVENANCE.md", names)
                self.assertEqual(z.read("DuelsReimagined/LICENSE.txt"),
                                 package.git("show", sha + ":LICENSE"))
                self.assertEqual(z.read("DuelsReimagined/ASSET_PROVENANCE.md"),
                                 package.git("show", sha + ":docs/ASSET_PROVENANCE.md"))
                # Verify every member against the committed Git object, not
                # merely the packager's own collected representation.
                expected = {}
                listing = package.git("ls-tree", "-r", "-z", sha, "--",
                                      "addon/DuelsReimagined/", "LICENSE", "docs/ASSET_PROVENANCE.md")
                for row in listing.split(b"\0"):
                    if not row:
                        continue
                    meta, raw = row.split(b"\t", 1)
                    mode, kind, oid = meta.split()
                    source = raw.decode("utf-8")
                    self.assertEqual(kind, b"blob")
                    name = ("DuelsReimagined/" + package.NOTICES[source]
                            if source in package.NOTICES else source.removeprefix("addon/"))
                    self.assertNotIn(name, expected)
                    expected[name] = oid.decode()
                self.assertEqual(set(names), set(expected))
                for name, oid in expected.items():
                    data = z.read(name)
                    digest = hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()
                    self.assertEqual(digest, oid, name)
                self.assertFalse(any("DuelsReimagined_SoundPacks/" in n for n in names))
            with self.assertRaises(FileExistsError):
                package.build(sha, a)
            self.assertEqual(a.read_bytes(), b.read_bytes())

    def test_empty_and_unhydrated_members_are_rejected(self):
        for content in (b"", b"version https://git-lfs.github.com/spec/v1\noid sha256:" + b"a" * 64 + b"\nsize 100\n"):
            with self.subTest(content=content[:20]):
                with self.assertRaises(ValueError):
                    package.validate_payload("DuelsReimagined/Media/example.tga", content)
        package.validate_payload("DuelsReimagined/Media/example.tga", b"fixture payload")

    def test_optional_sound_inventory_matches_current_owners(self):
        root = package.ROOT / "addon/DuelsReimagined_SoundPacks"
        manifest = (root / "Packs.lua").read_text(encoding="utf-8")
        groups, fight_results = manifest.split("DuelsReimaginedSoundPacks.fight=", 1)
        fight, results = fight_results.split("DuelsReimaginedSoundPacks.results=", 1)
        defeat, victory = results.split("victory={", 1)
        interface = (package.ROOT / "addon/DuelsReimagined/Core/InterfaceAudio.lua").read_text(encoding="utf-8")
        def keys(source):
            entries = re.findall(r'\{key="([^"]+)",label=', source)
            self.assertTrue(entries)
            self.assertEqual(len(entries), len(set(entries)))
            return entries
        cue_body = re.search(r"local cues=\{([^}]+)\}", interface).group(1)
        cues = re.findall(r'\w+="([^"]+)"', cue_body)
        self.assertTrue(cues)
        expected = {"Packs.lua", "DuelsReimagined_SoundPacks.toc"}
        expected.update(f"Countdown/{key}/{digit}.ogg" for key in keys(groups) for digit in (1, 2, 3))
        for folder, entries in (("Fight", keys(fight)), ("Defeat", keys(defeat)),
                                ("Victory", keys(victory)), ("Interface", cues)):
            expected.update(f"{folder}/{key}.ogg" for key in entries)
        actual = set()
        for item in root.rglob("*"):
            self.assertFalse(item.is_symlink())
            if item.is_file():
                relative = item.relative_to(root).as_posix()
                actual.add(relative)
                if item.suffix == ".ogg":
                    with item.open("rb") as stream:
                        self.assertEqual(stream.read(4), b"OggS", relative)
        self.assertEqual(actual, expected)
        toc = (root / "DuelsReimagined_SoundPacks.toc").read_text(encoding="utf-8")
        self.assertIn("## Dependencies: DuelsReimagined", toc)
        self.assertEqual([x.strip() for x in toc.splitlines()
                          if x.strip() and not x.lstrip().startswith("#")], ["Packs.lua"])


if __name__ == "__main__":
    unittest.main()
