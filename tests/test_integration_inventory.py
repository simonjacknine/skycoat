"""Regression cases for registration-level contract discovery."""
from pathlib import Path
import tempfile
import unittest

from run import contract_cases


class Inventory(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.contracts = self.root / "tests/contracts"
        self.contracts.mkdir(parents=True)
        for package in ("Skycoat", "Skycoat_Shared"):
            path = self.root / package
            path.mkdir()
            (path / f"{package}.toc").write_text("Adapter.lua\n")
            (path / "Adapter.lua").write_text("-- api.RegisterIntegration('Comment', {})\n")
        self.add("Skycoat_Shared", "First")
        self.fixture("Skycoat_Shared", "First")

    def add(self, package, name):
        with (self.root / package / "Adapter.lua").open("a") as source:
            source.write(f'api.RegisterIntegration(\n  "{name}", {{}})\n')

    def fixture(self, package, name):
        (self.contracts / f"{name}_fixture.lua").write_text(
            f'return {{package="{package}",integration="{name}",key="player"}}')

    def test_multiple_owners(self):
        self.assertEqual(len(list(contract_cases(self.root))), 3)
        self.add("Skycoat_Shared", "Second")
        with self.assertRaisesRegex(ValueError, "Second"):
            list(contract_cases(self.root))
        self.fixture("Skycoat_Shared", "Second")
        self.assertEqual(len(list(contract_cases(self.root))), 6)

    def test_embedded(self):
        self.add("Skycoat", "Embedded")
        with self.assertRaisesRegex(ValueError, "Embedded"):
            list(contract_cases(self.root))
        self.fixture("Skycoat", "Embedded")
        self.assertEqual(len(list(contract_cases(self.root))), 6)

    def test_missing_package(self):
        self.fixture("Skycoat_Gone", "Detached")
        with self.assertRaisesRegex(ValueError, "Detached"):
            list(contract_cases(self.root))

    def test_indirect_references(self):
        for call in ('api["RegisterIntegration"]("New", {})',
                     "local f=api[ [=[RegisterIntegration]=] ]",
                     "RegisterIntegration=A.registerIntegration('New', {})"):
            with self.subTest(call=call):
                (self.root / "Skycoat/Adapter.lua").write_text(call)
                with self.assertRaises(ValueError):
                    list(contract_cases(self.root))

    def test_dynamic_and_duplicate(self):
        source = self.root / "Skycoat/Adapter.lua"
        source.write_text("api.RegisterIntegration(name, {})")
        with self.assertRaisesRegex(ValueError, "literal"):
            list(contract_cases(self.root))
        source.write_text("api.RegisterIntegration('First', {})")
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            list(contract_cases(self.root))


if __name__ == "__main__":
    unittest.main()
