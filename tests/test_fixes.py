import unittest
from pathlib import Path

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
MOD = ROOT / "userdata/mods/ZomboidGamePatches/common"
LUA = MOD / "media/lua"
TESTS = ROOT / "tests/fixes"
DOCS = ROOT / "docs/fixes"
CONTEXTS = ("shared", "client", "server")


class FixTests(unittest.TestCase):
    def test_mod_metadata(self):
        metadata = dict(line.split("=", 1) for line in
                        (MOD / "mod.info").read_text(encoding="utf-8").splitlines())
        self.assertEqual(metadata["id"], "ZomboidGamePatches")
        self.assertEqual(metadata["name"], "Zomboid Game Patches")

    def test_every_fix_has_a_regression_and_documentation(self):
        fixes = sorted([
            *LUA.glob("*/ZomboidGamePatches/fixes/**/*.lua"),
            *LUA.glob("*/ZomboidGamePatches/mods/*/fixes/**/*.lua"),
        ])
        fix_names = {path.stem for path in fixes}
        test_names = {path.stem for path in TESTS.glob("*.lua")}
        self.assertEqual(len(fixes), len(fix_names), "Fix names must be unique across both Lua layouts.")
        self.assertEqual(fix_names, test_names)
        for fix in fixes:
            with self.subTest(fix=fix.stem):
                self.assertIn(fix.relative_to(LUA).parts[0], CONTEXTS)
                self.assertTrue((DOCS / f"{fix.stem}.md").is_file())

    def test_mod_lua_compiles(self):
        lua = LuaRuntime()
        for path in sorted(LUA.rglob("*.lua")):
            with self.subTest(file=path.relative_to(ROOT)):
                lua.compile(path.read_text(encoding="utf-8"), name=f"@{path}")

    def test_fix_regressions(self):
        module_paths = ";".join((LUA / context / "?.lua").as_posix() for context in CONTEXTS)
        for path in sorted(TESTS.glob("*.lua")):
            with self.subTest(fix=path.stem):
                lua = LuaRuntime()
                lua.globals().package.path = module_paths
                lua.execute(path.read_text(encoding="utf-8"), name=f"@{path}")
