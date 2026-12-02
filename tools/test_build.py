"""Small behavioral tests for conversion and failure propagation."""
from pathlib import Path
import sys
import tempfile
import unittest

from bin_to_hex import convert
from build import BUILD, run


class BuildTests(unittest.TestCase):
    def setUp(self):
        BUILD.mkdir(exist_ok=True)
        self.temp = tempfile.TemporaryDirectory(dir=BUILD)
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.source = self.base / "input.bin"
        self.dest = self.base / "output.hex"

    def test_little_endian(self):
        self.source.write_bytes(bytes.fromhex("1300000093005000"))
        self.assertEqual(convert(self.source, self.dest), 2)
        self.assertEqual(self.dest.read_text(), "00000013\n00500093\n")

    def test_partial_word_and_padding(self):
        self.source.write_bytes(bytes.fromhex("aabbccdd80"))
        convert(self.source, self.dest, 3)
        self.assertEqual(self.dest.read_text(), "ddccbbaa\n00000080\n00000013\n")

    def test_oversize_rejected(self):
        self.source.write_bytes(b"12345")
        with self.assertRaises(ValueError):
            convert(self.source, self.dest, 1)

    def test_empty_rejected(self):
        self.source.write_bytes(b"")
        with self.assertRaises(ValueError):
            convert(self.source, self.dest)

    def test_child_failure(self):
        with self.assertRaisesRegex(RuntimeError, "Exit 7"):
            run([sys.executable, "-c", "raise SystemExit(7)"], self.base / "failure.log")

    def test_timeout(self):
        with self.assertRaisesRegex(RuntimeError, "Timeout"):
            run([sys.executable, "-c", "import time; time.sleep(5)"], self.base / "timeout.log", timeout=0.1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
