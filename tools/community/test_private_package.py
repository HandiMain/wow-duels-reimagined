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
                self.assertIn("DuelsReimagined/Core/SoundPacks.lua", names)
                self.assertEqual(len([n for n in names if n.startswith(
                    "DuelsReimagined/Media/Sounds/Packs/") and n.endswith(".ogg")]), 412)
            with self.assertRaises(FileExistsError):
                package.build(sha, a)
            self.assertEqual(a.read_bytes(), b.read_bytes())

    def test_empty_and_unhydrated_members_are_rejected(self):
        for content in (b"", b"version https://git-lfs.github.com/spec/v1\noid sha256:" + b"a" * 64 + b"\nsize 100\n"):
            with self.subTest(content=content[:20]):
                with self.assertRaises(ValueError):
                    package.validate_payload("DuelsReimagined/Media/example.tga", content)
        package.validate_payload("DuelsReimagined/Media/example.tga", b"fixture payload")

    def test_bundled_sound_inventory_matches_current_owners(self):
        addon = package.ROOT / "addon/DuelsReimagined"
        root = addon / "Media/Sounds/Packs"
        manifest = (addon / "Core/SoundPacks.lua").read_text(encoding="utf-8")
        manifest = "\n".join(line.split("--", 1)[0] for line in manifest.splitlines())
        groups, fight_results = manifest.split("ns.SoundPacks.fight=", 1)
        fight, results = fight_results.split("ns.SoundPacks.results=", 1)
        results, notifications = results.split("ns.SoundPacks.notifications=", 1)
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
        expected = set()
        expected.update(f"Countdown/{key}/{digit}.ogg" for key in keys(groups) for digit in (1, 2, 3))
        for folder, entries in (("Fight", keys(fight)), ("Defeat", keys(defeat)),
                                ("Victory", keys(victory)), ("Interface", cues)):
            expected.update(f"{folder}/{key}.ogg" for key in entries)
        # Notification entries are a separate family, not victory clips.
        for category in ("update", "promotion", "achievement", "record", "tournament", "warning"):
            self.assertRegex(notifications, r"\b" + category + r"=\{\}",
                             "New notification packs must join the inventory contract")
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
        self.assertEqual(len(actual), 412)
        toc = (addon / "DuelsReimagined.toc").read_text(encoding="utf-8")
        self.assertLess(toc.index("Core\\SoundPacks.lua"), toc.index("Core\\CountdownAudio.lua"))
        self.assertLess(toc.index("Core\\SoundPacks.lua"), toc.index("Core\\InterfaceAudio.lua"))
        self.assertNotIn("DuelsReimagined_SoundPacks", toc)
        self.assertFalse((addon.parent / "DuelsReimagined_SoundPacks").exists())
        self.assertFalse((addon.parent / "DuelsReimagined_CountdownSounds").exists())
        # No production owner is allowed to fall back to an old global or folder.
        for path in ("Core/CountdownAudio.lua", "Core/InterfaceAudio.lua", "UI/Options.lua"):
            text = (addon / path).read_text(encoding="utf-8")
            self.assertNotIn("DuelsReimagined_SoundPacks", text)
            self.assertNotIn("DuelsReimagined_CountdownSounds", text)
            self.assertNotIn("DuelsReimaginedSoundPacks", text)
            self.assertNotIn("DuelsReimaginedCountdownSoundPacks", text)
        # Compare each moved clip to its original committed Git object. This
        # validates the relocation, not an assertion of audio licensing.
        old = "975bb2bfc94398795d737803484515830912bdc5"
        listing = package.git("ls-tree", "-r", "-z", old, "--",
                              "addon/DuelsReimagined_SoundPacks/")
        original = {}
        for row in listing.split(b"\0"):
            if not row:
                continue
            meta, raw = row.split(b"\t", 1)
            _, _, oid = meta.split()
            path = raw.decode("utf-8").removeprefix("addon/DuelsReimagined_SoundPacks/")
            if path.endswith(".ogg"):
                original[path] = oid.decode()
        self.assertEqual(len(original), 412)
        for path, oid in original.items():
            data = (root / path).read_bytes()
            self.assertEqual(hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest(),
                             oid, path)


if __name__ == "__main__":
    unittest.main()
