"""Check the shared engine identity and exact profile aliases before packaging."""
import json
import subprocess
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class Packaging(unittest.TestCase):
    def test_manifest(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "manifest.json"
            subprocess.run([sys.executable, ROOT/"scripts/manifest.py", ROOT/"gizlet.toml", out], check=True)
            m = json.loads(out.read_text())
        self.assertEqual((m["schema"], m["kind"], m["runtime"]), (3, "runtime", 1))
        self.assertEqual(m["id"], "io.gizlet.runtime-java8")
        self.assertEqual(m["mount_names"], ["jre8.squashfs", "zulu8.squashfs", "zulu8.86.0.25-ca-jdk8.0.452-linux.squashfs"])
        self.assertNotIn("entry", m)

    def test_notice_and_pins(self):
        pin = json.loads((ROOT/"runtime/temurin.json").read_text())
        for part in ("binary", "source"):
            self.assertRegex(pin[part]["sha256"], "^[a-f0-9]{64}$")
            self.assertIn("/" + pin["tag"] + "/", pin[part]["url"])
        version = tomllib.loads((ROOT/"gizlet.toml").read_text())["version"]
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "notice.md"
            subprocess.run([sys.executable, ROOT/"scripts/notice.py", ROOT, version, out], check=True)
            text = out.read_text()
        self.assertIn(pin["source"]["url"], text)
        self.assertIn("runtime-java8-" + version + "-source.tar", text)


if __name__ == "__main__":
    unittest.main()
