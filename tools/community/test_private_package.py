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
                    "DuelsReimagined/Media/Sounds/Packs/") and n.endswith(".ogg")]), 395)
                self.assertEqual(len([n for n in names if n.startswith(
                    "DuelsReimagined/Media/Sounds/Packs/") and n.endswith(".mp3")]), 17)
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
            extension = "mp3" if folder in ("Victory", "Defeat") else "ogg"
            expected.update(f"{folder}/{key}.{extension}" for key in entries)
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
        # The seventeen original result recordings were restored from
        # the user's source archive rather than retaining shortened OGGs.
        replaced = {path for path in original if path.startswith(("Victory/", "Defeat/"))}
        self.assertEqual(len(replaced), 17)
        for path, oid in original.items():
            if path in replaced:
                self.assertFalse((root / path).exists(), path)
                continue
            data = (root / path).read_bytes()
            self.assertEqual(hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest(),
                             oid, path)

    def test_result_recordings_remain_original(self):
        # Original uploads from vicdef.rar. Do not truncate or re-encode
        # these assets to fit a presentation timer; fade in the audio owner.
        original_blobs = {
            "Defeat/defeat1.mp3": "47fc1d72177b985577d18db032b052508e001ac4",
            "Defeat/defeat2.mp3": "c804e35682c2476f108e899385bc8650fc09f30d",
            "Defeat/defeat3.mp3": "cd086f74bdd1e1ea18bf4a9d91b399376b66a25b",
            "Defeat/defeat4.mp3": "8ff8f28c64f45422074f80894aebf82096bf5f99",
            "Defeat/defeat5.mp3": "462783e6fbeb588362290a0904ec3730e9d5c12b",
            "Defeat/defeat6.mp3": "d052d2f1e529d6dd8370c429864bef24191261cc",
            "Defeat/defeat7.mp3": "1faefd1a95405f6ecd296238671b3a31c8da4284",
            "Victory/victory1.mp3": "d05eed1adc0852030c24ef74d66a4b6d69336861",
            "Victory/victory2.mp3": "957f90e12aeccfb4d5d9ec4f4b8cd8fa25f2137d",
            "Victory/victory3.mp3": "fadfd20171d4f8630f64bf14c1f8531f11e11065",
            "Victory/victory4.mp3": "2ba06e5c903c80cf6b38ca441029b57cd72cbafa",
            "Victory/victory5.mp3": "db0dcc57d12cc53ff7525ed0f8a9fb76a4bd3a19",
            "Victory/victory6.mp3": "e267d76d8f1c76758f719e32d38ce60c153fcc88",
            "Victory/victory7.mp3": "5e78c8b7bf95d2c7418f733eafd9109d21fc9cb2",
            "Victory/victory8.mp3": "b5a300c647b3effee48f68cd076023618edab642",
            "Victory/victory9.mp3": "ecca050d71f4d51960b71e2faf73631cc621ba15",
            "Victory/victory10.mp3": "ff101229cae3a44679db1e59927af3d7fd85f7f6",
        }
        root = package.ROOT / "addon/DuelsReimagined/Media/Sounds/Packs"
        for name, oid in original_blobs.items():
            data = (root / name).read_bytes()
            self.assertEqual(hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest(), oid, name)
        self.assertEqual({p.relative_to(root).as_posix() for folder in ("Victory", "Defeat")
                          for p in (root / folder).glob("*.mp3")}, set(original_blobs))
        self.assertFalse(any(p for folder in ("Victory", "Defeat") for p in (root / folder).glob("*.ogg")))


if __name__ == "__main__":
    unittest.main()
