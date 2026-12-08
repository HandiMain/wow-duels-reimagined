"""Offline package contract against the exact checked-out commit."""
import importlib.util
from pathlib import Path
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
            with self.assertRaises(FileExistsError):
                package.build(sha, a)
            self.assertEqual(a.read_bytes(), b.read_bytes())


if __name__ == "__main__":
    unittest.main()
